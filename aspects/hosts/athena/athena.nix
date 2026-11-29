{ config, ... }: {
  hosts.athena = {
    hostId = "2e95e7c9";
    domain = "athena.tail4109e2.ts.net";
    description = "Tailnet server: DNS, password vault, monitoring and file drop.";
    fleet.home.ssh.matchBlocks.athena = {
      hostname = "100.75.163.80";
      user = "athena";
    };
    classes = [ "nixos" ];
    machineModules = [
      ./_hardware.nix
      ../_uefi-systemd-boot.nix
    ];
    system = "x86_64-linux";
    stateVersion = "25.05";
    extraGroups = [ "plugdev" ];
    includes = with config.aspectLib.aspectNames; [
      bundle.base
      dev.tools.git
      server.base.core
      server.base.sshd
      desktop.apps.nh
      server.monitoring.exporters
      server.identity.vaultwarden
      server.network.blocky
      server.network.router
      users.athena
    ];

    nixos =
      {
        pkgs,
        ...
      }:
      {
        features.server = {
          allowedUsers = [ "athena" ];
          mail = {
            from = "noreply@notify.nimeses.com";
            relay.username = "106c5581-d276-40c6-ba37-1451f7510db2";
          };
        };

        features.server.blocky = {
          interfaces = [ "enp2s0" ];
          upstreams = [ "https://1.1.1.1/dns-query" ];
          denylists = [ "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts" ];
        };

        features.server.router = {
          wan = {
            interface = "enp1s0";
            address = "192.168.100.2/24";
            gateway = "192.168.100.1";
          };
          lan = {
            interface = "enp2s0";
            addresses = [
              "192.168.68.1/22"
              "192.168.68.53/22"
            ];
            subnet = "192.168.68.0/22";
          };
          dhcp = {
            pool = "192.168.68.100 - 192.168.68.250";
            dns = [ "192.168.68.53" ];
          };
        };

        features.server.network.devices = {
          athena.address = "192.168.68.53";
          switch = {
            address = "192.168.68.2";
            mac = "d4:d6:df:1c:f9:99";
            assignment = "dhcp";
          };
          atlas.address = "192.168.68.50";
          prometheus = {
            address = "192.168.68.60";
            mac = "bc:fc:e7:08:6c:29";
            assignment = "dhcp";
          };
        };

        services.tailscale = {
          useRoutingFeatures = "server";
          extraSetFlags = [ "--advertise-routes=192.168.68.0/22" ];
        };
        networking.firewall.extraForwardRules = ''
          iifname "tailscale0" oifname "enp2s0" accept
        '';

        boot.kernelPackages = pkgs.linuxPackages_6_18;

        environment.systemPackages = with pkgs; [
          ntfs3g
          git
          wget
          nix
          wol
          wakeonlan
          sops
        ];
      };

    home = { ... }: {
      rum.programs.helix.settings.editor.clipboard-provider = "termcode";
    };
  };

}
