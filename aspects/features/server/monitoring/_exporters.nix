{ config, lib, ... }:
let
  cfg = config.features.server.monitoring.exporters;
  exporters = config.services.prometheus.exporters;
  keaSocket = "/run/kea/dhcp4.sock";
  kea = config.services.kea.dhcp4.enable;
in
{
  options.features.server.monitoring.exporters = {
    interface = lib.mkOption {
      type = lib.types.str;
      default = "tailscale0";
      description = "Interface on which the exporters are reachable.";
    };
    smartctl.enable = lib.mkEnableOption "the smartctl exporter";
    ports = lib.mkOption {
      type = lib.types.attrsOf lib.types.port;
      readOnly = true;
      description = "Scrape job name to port, for every exporter enabled on this host.";
    };
  };

  config = {
    services.prometheus.exporters = {
      node.enable = true;
      systemd.enable = true;
      smartctl.enable = cfg.smartctl.enable;
      kea = lib.mkIf kea {
        enable = true;
        targets = [ keaSocket ];
      };
    };

    systemd.services.prometheus-kea-exporter.serviceConfig.RuntimeDirectoryMode = lib.mkIf kea "0750";

    services.kea.dhcp4.settings.control-socket = lib.mkIf kea {
      socket-type = "unix";
      socket-name = keaSocket;
    };

    features.server.monitoring.exporters.ports = {
      node = exporters.node.port;
      systemd = exporters.systemd.port;
    }
    // lib.optionalAttrs cfg.smartctl.enable { smartctl = exporters.smartctl.port; }
    // lib.optionalAttrs kea { kea = exporters.kea.port; }
    // lib.optionalAttrs config.services.blocky.enable {
      blocky = config.services.blocky.settings.ports.http;
    };

    networking.firewall.interfaces.${cfg.interface}.allowedTCPPorts = lib.attrValues cfg.ports;
  };
}
