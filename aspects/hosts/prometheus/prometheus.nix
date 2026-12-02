{ config, ... }:
let
  mkNoctaliaNiri = config.aspectLib.mkNoctaliaNiri;
  mkNoctaliaUmbriel = config.aspectLib.mkNoctaliaUmbriel;
in
{
  hosts.prometheus = {
    description = "NixOS desktop workstation and gaming";
    fleet.home =
      { pkgs, ... }:
      let
        ip = "100.93.27.90";
      in
      {
        ssh.matchBlocks.prometheus = {
          hostname = ip;
          user = "prometheus";
        };
        ssh.matchBlocks.wake-prometheus = {
          hostname = "100.75.163.80";
          user = "athena";
          RemoteCommand = "wol -h 192.168.71.255 bc:fc:e7:08:6c:29";
          RequestTTY = "no";
        };
        packages = [
          (pkgs.writeShellApplication {
            name = "prometheus-up";
            runtimeInputs = [ pkgs.netcat-openbsd ];
            text = ''
              up() { nc -z -w 2 ${ip} 22; }
              if ! up; then
                ssh wake-prometheus
                printf 'waking prometheus'
                for _ in $(seq 60); do
                  up && break
                  printf .
                  sleep 3
                done
                echo
                up || { echo "prometheus did not come up within 3 min" >&2; exit 1; }
              fi
              exec ssh prometheus "$@"
            '';
          })
          (pkgs.writeShellApplication {
            name = "prometheus-down";
            text = ''
              ssh prometheus systemctl suspend
              ssh -O exit prometheus 2>/dev/null || true
            '';
          })
        ];
      };
    classes = [ "nixos" ];
    machineModules = [
      ./_hardware.nix
      ../_uefi-systemd-boot.nix
    ];
    system = "x86_64-linux";
    stateVersion = "25.05";
    includes = with config.aspectLib.aspectNames; [
      bundle.base
      dev.tools.git
      desktop.services.ly
      dev.tools.nixIndex
      profile.gaming
      profile.performance
      profile.virtualisation
      server.ai.llamaSwap
      server.ai.searxng
      server.base.sshd
      server.monitoring.exporters
      users.prometheus
    ];

    nixos =
      { config, pkgs, ... }:
      let
        nvidia-smi = "${config.hardware.nvidia.package.bin}/bin/nvidia-smi";
        powerLimit = w: "${nvidia-smi} -pl ${toString w}";
        quiet = 250;
        full = 360;
      in
      {
        systemd.services.nvidia-power-limit = {
          description = "Quiet GPU power limit (gamemode raises it while a game runs)";
          wantedBy = [ "multi-user.target" ];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = powerLimit quiet;
          };
        };
        powerManagement.resumeCommands = powerLimit quiet;

        programs.gamemode.settings.custom = {
          start = [ "/run/wrappers/bin/sudo -n ${powerLimit full}" ];
          end = [ "/run/wrappers/bin/sudo -n ${powerLimit quiet}" ];
        };
        security.sudo.extraRules = [
          {
            users = [ "prometheus" ];
            commands =
              map
                (w: {
                  command = powerLimit w;
                  options = [ "NOPASSWD" ];
                })
                [
                  quiet
                  full
                ];
          }
        ];

        features.server.allowedUsers = [ "prometheus" ];
        services.openssh.startWhenNeeded = true;

        systemd.sleep.settings.Sleep.SuspendState = "mem";

        security.polkit.extraConfig = ''
          polkit.addRule(function (action, subject) {
            if (action.id == "org.freedesktop.login1.suspend" && subject.user == "prometheus")
              return polkit.Result.YES;
          });
        '';

        networking = {
          interfaces.eno1.wakeOnLan.enable = true;
          firewall.enable = true;
          networkmanager.dispatcherScripts = [
            {
              source = pkgs.writeText "wol-enable" ''
                #!/bin/sh
                if [ "$1" = "eno1" ]; then
                  ${pkgs.ethtool}/bin/ethtool -s eno1 wol g
                fi
              '';
              type = "basic";
            }
          ];
        };

        hardware.enableRedistributableFirmware = true;

        boot.kernelPackages = pkgs.linuxPackages_latest;

        environment = {
          variables.QT_QPA_PLATFORMTHEME = "qt6ct";
          systemPackages = with pkgs; [
            wol
            ethtool
            ntfs3g
            git
            wget
          ];
        };
      };

    home = { pkgs, ... }: {
      noctalia.settings.bar.default.position = "top";

      features = {
        compositors = {
          monitors."LG Electronics LG TV SSCR2 0x01010101" = {
            resolution = {
              width = 3840;
              height = 2160;
            };
            refreshRate = 119.880;
            scale = 1.4;
            transform = "0";
            vrr.enable = false;
            position = {
              x = 0;
              y = 0;
            };
          };

          cursor.size = 26;

          niri.extraBinds = {
            "XF86AudioRaiseVolume" = {
              spawn = mkNoctaliaNiri "volume-up";
            };
            "XF86AudioLowerVolume" = {
              spawn = mkNoctaliaNiri "volume-down";
            };
            "XF86AudioMute" = {
              spawn = mkNoctaliaNiri "volume-mute";
            };

            "F7" = {
              spawn = mkNoctaliaNiri "media toggle";
            };
            "F8" = {
              spawn = mkNoctaliaNiri "media next";
            };
            "F6" = {
              spawn = mkNoctaliaNiri "media previous";
            };

            "Mod+Shift+q" = {
              spawn = mkNoctaliaNiri "session lock";
            };
            "Mod+n" = {
              spawn = mkNoctaliaNiri "panel-toggle launcher";
            };
            "Mod+b" = {
              spawn = mkNoctaliaNiri "bar-toggle";
            };
            "F12" = {
              spawn = mkNoctaliaNiri "screenshot-fullscreen";
            };
            "Mod+F12" = {
              spawn = mkNoctaliaNiri "screenshot-region";
            };
          };

          umbriel.extraBinds = {
            "XF86AudioRaiseVolume" = mkNoctaliaUmbriel "volume-up";
            "XF86AudioLowerVolume" = mkNoctaliaUmbriel "volume-down";
            "XF86AudioMute" = mkNoctaliaUmbriel "volume-mute";

            "F7" = mkNoctaliaUmbriel "media toggle";
            "F8" = mkNoctaliaUmbriel "media next";
            "F6" = mkNoctaliaUmbriel "media previous";

            "Mod+Shift+q" = mkNoctaliaUmbriel "session lock";
            "Mod+n" = mkNoctaliaUmbriel "panel-toggle launcher";
            "Mod+b" = mkNoctaliaUmbriel "bar-toggle";
            "F12" = mkNoctaliaUmbriel "screenshot-fullscreen";
            "Mod+F12" = mkNoctaliaUmbriel "screenshot-region";
          };
        };
      };

      environment.sessionVariables = {
        GDK_SCALE = "1";
        GDK_DPI_SCALE = "1";
        QT_SCALE_FACTOR = "1";
        QT_AUTO_SCREEN_SCALE_FACTOR = "0";
        __GLX_VENDOR_LIBRARY_NAME = "nvidia";
        LIBVA_DRIVER_NAME = "nvidia";
      };

      rum.programs.mpv = {
        enable = true;
        scripts = [ pkgs.mpvScripts.mpris ];
        config = {
          vo = "gpu-next";
          gpu-api = "vulkan";
          hwdec = "auto-copy";
        };
      };
    };
  };

}
