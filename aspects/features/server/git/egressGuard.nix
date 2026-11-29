{ pkgs, ... }:
let
  web = port: {
    wantedBy = [ "multi-user.target" ];
    serviceConfig.ExecStart = "${pkgs.python3}/bin/python3 -m http.server ${toString port}";
  };

  egressGuardTest = pkgs.testers.runNixOSTest {
    name = "egress-guard";

    nodes.server =
      { nodes, ... }:
      {
        imports = [ ./_egressGuard.nix ];
        virtualisation.vlans = [ 1 ];
        users.users.guarded = {
          isSystemUser = true;
          group = "guarded";
        };
        users.groups.guarded = { };
        features.server.egressGuard.guarded.allowTcp = [
          {
            address = nodes.server.networking.primaryIPAddress;
            port = 443;
          }
        ];
        networking.firewall.allowedTCPPorts = [
          443
          2223
        ];
        environment.systemPackages = [
          pkgs.curl
          pkgs.dnsutils
        ];
        systemd.services.self-443 = web 443;
        systemd.services.self-444 = web 444;
        systemd.services.loopback = {
          wantedBy = [ "multi-user.target" ];
          serviceConfig.ExecStart = "${pkgs.python3}/bin/python3 -m http.server 8000 --bind 127.0.0.1";
        };
        systemd.services.guarded-listener = {
          wantedBy = [ "multi-user.target" ];
          serviceConfig = {
            User = "guarded";
            ExecStart = "${pkgs.python3}/bin/python3 -m http.server 2223";
          };
        };
      };

    nodes.other = {
      virtualisation.vlans = [ 1 ];
      networking.interfaces.eth1.ipv4.addresses = [
        {
          address = "1.2.3.4";
          prefixLength = 32;
        }
      ];
      networking.firewall.enable = false;
      systemd.services.web = web 80;
      services.dnsmasq = {
        enable = true;
        resolveLocalQueries = false;
        settings.address = [ "/probe.test/1.2.3.4" ];
      };
    };

    testScript = ''
      start_all()
      server.wait_for_unit("firewall.service")
      for unit in ["self-443", "self-444", "loopback", "guarded-listener"]:
          server.wait_for_unit(f"{unit}.service")
      other.wait_for_unit("web.service")
      other.wait_for_unit("dnsmasq.service")
      other.wait_for_open_port(80)
      server.succeed("ip route add 1.2.3.4/32 dev eth1")

      def v4(machine):
          out = machine.succeed("ip -4 -o addr show eth1").split()
          addrs = [out[i + 1].split("/")[0] for i, w in enumerate(out) if w == "inet"]
          return next(a for a in addrs if a.startswith("192.168."))

      me = v4(server)
      peer = v4(other)
      server.log(server.succeed("getent ahosts other"))
      as_guarded = "setpriv --reuid guarded --regid guarded --clear-groups "
      get = "curl -sf --max-time 3 -o /dev/null "

      with subtest("the allowed private address and port are reachable"):
          server.succeed(as_guarded + get + f"http://{me}:443/")

      with subtest("other private destinations are rejected"):
          server.fail(as_guarded + get + f"http://{me}:444/")
          server.fail(as_guarded + get + f"http://{peer}/")
          server.fail(as_guarded + get + "http://127.0.0.1:8000/")

      with subtest("public destinations and DNS stay reachable"):
          server.succeed(as_guarded + get + "http://1.2.3.4/")
          server.succeed(as_guarded + f"dig +short +time=3 @{peer} probe.test | grep -x 1.2.3.4")

      with subtest("other users are not guarded"):
          server.succeed(get + f"http://{peer}/")
          server.succeed(get + "http://127.0.0.1:8000/")

      with subtest("replies to inbound connections pass"):
          other.succeed(get + f"http://{me}:2223/")

      with subtest("stopping the firewall removes the guard"):
          server.succeed("systemctl stop firewall.service")
          server.succeed(as_guarded + get + f"http://{peer}/")
          server.succeed("systemctl start firewall.service")
          server.fail(as_guarded + get + f"http://{peer}/")
    '';
  };
in
{
  checks.egress-guard = egressGuardTest;
}
