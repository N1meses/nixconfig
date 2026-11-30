{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.features.server.monitoring;
  datasourceUid = "victoriametrics";
  vmAddress = "127.0.0.1:8428";

  nodeExporterFull = pkgs.fetchurl {
    name = "node-exporter-full.json";
    url = "https://grafana.com/api/dashboards/1860/revisions/46/download";
    hash = "sha256-5Y3cXcU11MkB+U2pZIvD49Wue2946Y4YW86LKJlhzqM=";
  };

  # blocky >= 0.37 ships a Grafana v2 dashboard; blocky_url is a ConstantVariable, not a placeholder.
  blockyDashboard = pkgs.runCommand "blocky.json" { nativeBuildInputs = [ pkgs.jq ]; } ''
    jq --arg url ${lib.escapeShellArg cfg.blockyUrl} '
      (.spec.variables[] | select(.spec.name == "blocky_url") | .spec)
        |= (.query = $url | .current = { text: $url, value: $url })
    ' ${pkgs.blocky.src}/docs/blocky-grafana.json > $out
    jq -e --arg url ${lib.escapeShellArg cfg.blockyUrl} \
      'any(.spec.variables[]; .spec.name == "blocky_url" and .spec.query == $url)' $out > /dev/null
  '';

  dashboards = pkgs.linkFarm "grafana-dashboards" {
    "node-exporter-full.json" = nodeExporterFull;
    "blocky.json" = blockyDashboard;
  };

  jobNames = lib.unique (lib.concatMap (h: lib.attrNames h.ports) (lib.attrValues cfg.hosts));
  hostJob = job: {
    job_name = job;
    static_configs = lib.mapAttrsToList (name: h: {
      targets = [ "${h.address}:${toString h.ports.${job}}" ];
      labels.instance = name;
    }) (lib.filterAttrs (_: h: h.ports ? ${job}) cfg.hosts);
  };

  blackboxAddress = "127.0.0.1:${toString config.services.prometheus.exporters.blackbox.port}";
  pingJob = {
    job_name = "ping";
    metrics_path = "/probe";
    params.module = [ "icmp" ];
    static_configs = [ { targets = cfg.pingTargets; } ];
    relabel_configs = [
      {
        source_labels = [ "__address__" ];
        target_label = "__param_target";
      }
      {
        source_labels = [ "__param_target" ];
        target_label = "instance";
      }
      {
        target_label = "__address__";
        replacement = blackboxAddress;
      }
    ];
  };
in
{
  options.features.server.monitoring = {
    interface = lib.mkOption {
      type = lib.types.str;
      default = "tailscale0";
      description = "Interface on which Grafana is reachable.";
    };
    retention = lib.mkOption {
      type = lib.types.str;
      default = "90d";
      description = "VictoriaMetrics retention period.";
    };
    scrapeInterval = lib.mkOption {
      type = lib.types.str;
      default = "30s";
      description = "Default scrape interval.";
    };
    scrapeConfigs = lib.mkOption {
      type = lib.types.listOf lib.types.attrs;
      default = [ ];
      description = "Prometheus scrape configs added to the VictoriaMetrics self-scrape.";
    };
    hosts = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            address = lib.mkOption {
              type = lib.types.str;
              description = "Address the exporters are scraped at.";
            };
            ports = lib.mkOption {
              type = lib.types.attrsOf lib.types.port;
              description = "Scrape job name to exporter port.";
            };
          };
        }
      );
      default = { };
      description = "Hosts to scrape; each job becomes one scrape config, labelled instance=<host>.";
    };
    pingTargets = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Addresses probed by ICMP through a local blackbox exporter.";
    };
    blockyUrl = lib.mkOption {
      type = lib.types.str;
      default = "http://athena:4000";
      description = "blocky API URL used by the blocky dashboard's control links.";
    };
    grafana = {
      port = lib.mkOption {
        type = lib.types.port;
        default = 3001;
        description = "Grafana HTTP port.";
      };
      adminPasswordFile = lib.mkOption {
        type = lib.types.str;
        description = "File holding the Grafana admin password.";
      };
      secretKeyFile = lib.mkOption {
        type = lib.types.str;
        description = "File holding the Grafana secret_key.";
      };
    };
  };

  config = {
    services.victoriametrics = {
      enable = true;
      listenAddress = vmAddress;
      retentionPeriod = cfg.retention;
      prometheusConfig = {
        global.scrape_interval = cfg.scrapeInterval;
        scrape_configs = [
          {
            job_name = "victoriametrics";
            static_configs = [ { targets = [ vmAddress ]; } ];
          }
        ]
        ++ map hostJob jobNames
        ++ lib.optional (cfg.pingTargets != [ ]) pingJob
        ++ cfg.scrapeConfigs;
      };
    };

    services.prometheus.exporters.blackbox = lib.mkIf (cfg.pingTargets != [ ]) {
      enable = true;
      listenAddress = "127.0.0.1";
      configFile = pkgs.writeText "blackbox.yml" (
        builtins.toJSON {
          modules.icmp = {
            prober = "icmp";
            timeout = "5s";
            icmp.preferred_ip_protocol = "ip4";
          };
        }
      );
    };

    services.grafana = {
      enable = true;
      declarativePlugins = [ pkgs.grafanaPlugins.prometheus ];
      settings = {
        server = {
          http_addr = "0.0.0.0";
          http_port = cfg.grafana.port;
        };
        security = {
          admin_user = "admin";
          admin_password = "$__file{${cfg.grafana.adminPasswordFile}}";
          secret_key = "$__file{${cfg.grafana.secretKeyFile}}";
        };
        analytics = {
          reporting_enabled = false;
          check_for_updates = false;
          check_for_plugin_updates = false;
        };
      };
      provision = {
        enable = true;
        datasources.settings.datasources = [
          {
            name = "VictoriaMetrics";
            type = "prometheus";
            uid = datasourceUid;
            access = "proxy";
            url = "http://${vmAddress}";
            isDefault = true;
          }
        ];
        dashboards.settings.providers = [
          {
            name = "nixconfig";
            options.path = dashboards;
          }
        ];
      };
    };

    networking.firewall.interfaces.${cfg.interface}.allowedTCPPorts = [ cfg.grafana.port ];
  };
}
