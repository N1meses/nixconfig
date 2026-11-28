{ lib, pkgs, ... }:
let
  devicesModule = import ./_devices.nix { inherit lib; };
  blockyModule = import ./_blocky.nix { inherit lib; };

  routerModule =
    { config, lib, ... }:
    let
      cfg = config.features.server.router;
      fw = config.networking.firewall;

      reservations = lib.mapAttrsToList (_: d: {
        hw-address = d.mac;
        ip-address = d.address;
      }) (lib.filterAttrs (_: d: d.assignment == "dhcp") config.features.server.network.devices);

      stripPrefix = cidr: builtins.head (lib.splitString "/" cidr);
      lanGateway = stripPrefix (builtins.head cfg.lan.addresses);

      globalOpenings =
        fw.allowedTCPPorts ++ fw.allowedTCPPortRanges ++ fw.allowedUDPPorts ++ fw.allowedUDPPortRanges;
    in
    {
      imports = [ devicesModule ];

      options.features.server.router = {
        dns = {
          redirect = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Redirect LAN DNS queries for outside resolvers to the router itself, so blocklists apply to hardcoded DNS too.";
          };
          encryptedResolvers = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [
              "1.1.1.1"
              "1.0.0.1"
              "8.8.8.8"
              "8.8.4.4"
              "9.9.9.9"
              "149.112.112.112"
            ];
            description = "Known DoH/DoT resolvers. New LAN connections to them on 443/853 are logged with prefix ENCRYPTED-DNS.";
          };
        };

        wan = {
          interface = lib.mkOption {
            type = lib.types.str;
            description = "Interface facing the upstream modem.";
          };
          address = lib.mkOption {
            type = lib.types.str;
            example = "192.168.100.2/24";
            description = "Static WAN address in CIDR notation.";
          };
          gateway = lib.mkOption {
            type = lib.types.str;
            description = "Upstream gateway on the WAN side.";
          };
          dns = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ cfg.wan.gateway ];
            defaultText = lib.literalExpression "[ config.features.server.router.wan.gateway ]";
            description = "Resolvers the router itself uses.";
          };
        };

        lan = {
          interface = lib.mkOption {
            type = lib.types.str;
            description = "Interface facing the switch.";
          };
          addresses = lib.mkOption {
            type = lib.types.nonEmptyListOf lib.types.str;
            example = [ "192.168.68.1/22" ];
            description = "LAN addresses in CIDR notation. The first one is the clients' gateway.";
          };
          subnet = lib.mkOption {
            type = lib.types.str;
            example = "192.168.68.0/22";
            description = "LAN subnet served by DHCP.";
          };
        };

        dhcp = {
          pool = lib.mkOption {
            type = lib.types.str;
            example = "192.168.68.100 - 192.168.68.250";
            description = "Kea address pool.";
          };
          dns = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ lanGateway ];
            defaultText = lib.literalExpression "the first LAN address";
            description = "Resolvers handed out to DHCP clients.";
          };
        };
      };

      config = {
        assertions = [
          {
            assertion = globalOpenings == [ ];
            message = ''
              router: networking.firewall.allowed*Ports apply to every interface, the WAN included.
              Open ports on networking.firewall.interfaces.<if> instead.
              Global openings found: ${builtins.toJSON globalOpenings}
            '';
          }
        ];

        networking.networkmanager.enable = false;
        networking.useNetworkd = true;
        networking.useDHCP = false;
        networking.nameservers = cfg.wan.dns;
        services.resolved.enable = false;

        systemd.network = {
          enable = true;
          networks."10-wan" = {
            matchConfig.Name = cfg.wan.interface;
            address = [ cfg.wan.address ];
            gateway = [ cfg.wan.gateway ];
            networkConfig.IPv6AcceptRA = true;
            linkConfig.RequiredForOnline = "routable";
          };
          networks."20-lan" = {
            matchConfig.Name = cfg.lan.interface;
            address = cfg.lan.addresses;
            networkConfig = {
              ConfigureWithoutCarrier = true;
              IPv6AcceptRA = false;
            };
            linkConfig.RequiredForOnline = "no";
          };
        };

        networking.nftables.enable = true;
        networking.firewall = {
          enable = true;
          filterForward = true;
          extraForwardRules = lib.mkIf (cfg.dns.encryptedResolvers != [ ]) (
            lib.mkBefore ''
              iifname "${cfg.lan.interface}" ip daddr { ${lib.concatStringsSep ", " cfg.dns.encryptedResolvers} } tcp dport { 443, 853 } log prefix "ENCRYPTED-DNS: " level info
            ''
          );
          pingLimit = lib.mkDefault "10/second burst 20 packets";
          interfaces.${cfg.lan.interface} = {
            allowedUDPPorts = [ 67 ];
            allowedTCPPorts = lib.optionals config.services.openssh.enable config.services.openssh.ports;
          };
          interfaces.${cfg.wan.interface}.allowedUDPPorts = lib.optionals config.services.tailscale.enable [
            config.services.tailscale.port
          ];
        };
        services.openssh.openFirewall = lib.mkDefault false;

        networking.nftables.tables.router-dns = lib.mkIf cfg.dns.redirect {
          family = "ip";
          content = ''
            chain prerouting {
              type nat hook prerouting priority dstnat; policy accept;
              iifname "${cfg.lan.interface}" meta l4proto { tcp, udp } th dport 53 fib daddr type != local redirect
            }
          '';
        };

        networking.nat = {
          enable = true;
          externalInterface = cfg.wan.interface;
          internalInterfaces = [ cfg.lan.interface ];
        };

        systemd.services.kea-dhcp4-server = {
          after = [ "sys-subsystem-net-devices-${cfg.lan.interface}.device" ];
          requires = [ "sys-subsystem-net-devices-${cfg.lan.interface}.device" ];
        };

        services.kea.dhcp4 = {
          enable = true;
          settings = {
            valid-lifetime = 86400;
            renew-timer = 43200;
            rebind-timer = 75600;
            lease-database = {
              type = "memfile";
              persist = true;
              name = "/var/lib/kea/dhcp4.leases";
            };
            interfaces-config = {
              dhcp-socket-type = "raw";
              interfaces = [ cfg.lan.interface ];
              service-sockets-require-all = true;
              service-sockets-max-retries = 30;
              service-sockets-retry-wait-time = 2000;
            };
            subnet4 = [
              {
                id = 1;
                subnet = cfg.lan.subnet;
                pools = [ { pool = cfg.dhcp.pool; } ];
                inherit reservations;
                option-data = [
                  {
                    name = "routers";
                    data = lanGateway;
                  }
                  {
                    name = "domain-name-servers";
                    data = lib.concatStringsSep ", " cfg.dhcp.dns;
                  }
                ];
              }
            ];
          };
        };
      };
    };

  testRouterSettings = {
    wan = {
      interface = "eth1";
      address = "192.168.100.2/24";
      gateway = "192.168.100.1";
    };
    lan = {
      interface = "eth2";
      addresses = [
        "192.168.68.1/22"
        "192.168.68.53/22"
      ];
      subnet = "192.168.68.0/22";
    };
    dhcp = {
      pool = "192.168.68.100 - 192.168.68.110";
      dns = [ "192.168.68.53" ];
    };
  };

  routerTest = pkgs.testers.runNixOSTest {
    name = "router";

    nodes.wan = {
      virtualisation.vlans = [ 1 ];
      networking.useDHCP = false;
      networking.interfaces.eth1.ipv4.addresses = [
        {
          address = "192.168.100.1";
          prefixLength = 24;
        }
      ];
      networking.firewall.enable = false;
      environment.systemPackages = [ pkgs.netcat ];
      systemd.services.web = {
        wantedBy = [ "multi-user.target" ];
        serviceConfig.ExecStart = "${pkgs.python3}/bin/python3 -m http.server 80";
      };
      systemd.services.doh = {
        wantedBy = [ "multi-user.target" ];
        serviceConfig.ExecStart = "${pkgs.python3}/bin/python3 -m http.server 443";
      };
      services.dnsmasq = {
        enable = true;
        resolveLocalQueries = false;
        settings = {
          listen-address = "192.168.100.1";
          bind-interfaces = true;
          no-resolv = true;
          address = [
            "/forgejo.nimeses.com/203.0.113.5"
            "/example.org/203.0.113.7"
            "/blocked.test/203.0.113.9"
            "/www.nimeses.com/203.0.113.11"
          ];
        };
      };
    };

    nodes.router = {
      imports = [
        routerModule
        blockyModule
      ];
      features.server.blocky = {
        interfaces = [ "eth2" ];
        upstreams = [ "192.168.100.1" ];
        denylists = [
          ''
            blocked.test
          ''
        ];
        localRecords."forgejo.nimeses.com" = "192.168.68.50";
      };
      features.server.network.devices = {
        nas.address = "192.168.68.20";
        reserved = {
          address = "192.168.68.30";
          mac = "52:54:00:12:02:01";
          assignment = "dhcp";
        };
      };
      virtualisation.interfaces.eth1 = {
        vlan = 1;
        assignIP = false;
      };
      virtualisation.interfaces.eth2 = {
        vlan = 2;
        assignIP = false;
      };
      features.server.router = testRouterSettings // {
        dns.encryptedResolvers = [ "192.168.100.1" ];
      };
      services.openssh.enable = true;
      networking.firewall.interfaces.eth2.allowedTCPPorts = [ 8053 ];
      systemd.services.lan-only = {
        wantedBy = [ "multi-user.target" ];
        serviceConfig.ExecStart = "${pkgs.python3}/bin/python3 -m http.server 8053";
      };
    };

    nodes.client = {
      virtualisation.interfaces.eth1 = {
        vlan = 2;
        assignIP = false;
      };
      networking.useNetworkd = true;
      networking.useDHCP = false;
      systemd.network.networks."10-lan" = {
        matchConfig.Name = "eth1";
        networkConfig.DHCP = "ipv4";
      };
      networking.firewall.enable = false;
      environment.systemPackages = [ pkgs.dig ];
      systemd.services.web = {
        wantedBy = [ "multi-user.target" ];
        serviceConfig.ExecStart = "${pkgs.python3}/bin/python3 -m http.server 80";
      };
    };

    testScript = ''
      start_all()
      router.wait_for_unit("kea-dhcp4-server.service")
      router.wait_for_unit("nftables.service")
      router.wait_for_unit("blocky.service")
      wan.wait_for_unit("web.service")
      wan.wait_for_unit("dnsmasq.service")
      client.wait_for_unit("web.service")

      def resolve(name, server="192.168.68.53"):
          return client.succeed(f"dig +short +time=3 +tries=1 @{server} {name} A").strip()

      with subtest("client gets its reserved lease with gateway and DNS"):
          client.wait_until_succeeds("ip -4 addr show eth1 | grep -q 'inet 192.168.68.30/22'", timeout=60)
          client.succeed("ip -4 route show default | grep -q 'via 192.168.68.1 '")
          client.wait_until_succeeds("networkctl status eth1 | grep -q '192.168.68.53'", timeout=60)

      with subtest("client reaches the WAN side through NAT"):
          client.wait_until_succeeds("curl -sf --max-time 5 http://192.168.100.1/", timeout=60)
          wan.succeed("journalctl -u web.service | grep -q '192.168.100.2'")

      with subtest("LAN-only port answers on the LAN"):
          router.wait_for_unit("lan-only.service")
          client.wait_until_succeeds("curl -sf --max-time 5 http://192.168.68.53:8053/", timeout=60)

      with subtest("nothing on the router is reachable from the WAN"):
          wan.succeed("ping -c 1 -W 2 192.168.100.2")
          wan.fail("curl -sf --max-time 5 http://192.168.100.2:8053/")
          wan.fail("nc -z -w 5 192.168.100.2 22")

      with subtest("DHCP keeps working after the LAN link flaps"):
          count = "journalctl -u kea-dhcp4-server.service -o cat | grep -c DHCP4_LEASE_ALLOC"
          before = int(router.succeed(count).strip())
          router.succeed("ip link set eth2 down")
          router.sleep(3)
          router.succeed("ip link set eth2 up")
          client.succeed("networkctl down eth1 && ip -4 addr flush dev eth1 && networkctl up eth1")
          client.wait_until_succeeds("ip -4 addr show eth1 | grep -q 'inet 192.168.68.30/22'", timeout=60)
          router.wait_until_succeeds(f"test $({count}) -gt {before}", timeout=60)

      with subtest("blocky: split-horizon, device names, upstream, blocking"):
          client.wait_until_succeeds("dig +short +time=2 +tries=1 @192.168.68.53 example.org A | grep -q .", timeout=60)
          assert resolve("forgejo.nimeses.com") == "192.168.68.50", "split-horizon name not answered locally"
          assert resolve("git.forgejo.nimeses.com") == "192.168.68.50", "split-horizon subdomain not answered locally"
          assert resolve("www.nimeses.com") == "203.0.113.11", "unmapped name in the domain did not go upstream"
          assert resolve("nas.home") == "192.168.68.20", "device name missing"
          assert resolve("example.org") == "203.0.113.7", "upstream forwarding broken"
          client.wait_until_succeeds("dig +time=2 +tries=1 @192.168.68.53 blocked.test A | grep -q 'status: NXDOMAIN'", timeout=60)

      with subtest("DNS to an outside resolver is answered by the router"):
          assert resolve("forgejo.nimeses.com", server="192.168.100.1") == "192.168.68.50", "hijack missing: outside resolver answered"

      with subtest("connections to known DoH/DoT resolvers are logged"):
          client.succeed("curl -s --max-time 5 http://192.168.100.1:443/ >/dev/null")
          router.wait_until_succeeds("journalctl -k | grep -q 'ENCRYPTED-DNS: '", timeout=30)

      with subtest("WAN cannot reach the LAN even with a route"):
          wan.succeed("ip route add 192.168.68.0/22 via 192.168.100.2")
          client_ip = client.succeed("ip -4 -o addr show eth1 | awk '{print $4}' | cut -d/ -f1").strip()
          client.succeed(f"curl -sf --max-time 5 http://{client_ip}/")
          wan.fail(f"curl -sf --max-time 5 http://{client_ip}/")
    '';
  };

  trapEval = pkgs.nixos {
    imports = [ routerModule ];
    features.server.router = testRouterSettings;
    networking.firewall.allowedTCPPorts = [ 22 ];
    boot.loader.grub.enable = false;
    fileSystems."/" = {
      device = "nodev";
      fsType = "tmpfs";
    };
    system.stateVersion = "25.05";
  };
  trapFired = lib.any (a: !a.assertion) trapEval.config.assertions;
in
{
  aspects.server.network.router = {
    description = "Home router: networkd WAN/LAN, nftables firewall with forward filtering, NAT, kea DHCP.";
    nixos = routerModule;
  };

  checks.router = routerTest;
  checks.router-wan-trap = pkgs.runCommand "router-wan-trap" { } (
    if trapFired then
      "touch $out"
    else
      ''
        echo "a globally opened port did not trip the router's WAN-trap assertion"
        exit 1
      ''
  );
}
