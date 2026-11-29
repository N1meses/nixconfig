{
  config,
  lib,
  ...
}:
let
  cfg = config.features.server.monitoring.alerts;
  t = cfg.timing;
  vmAddress = "127.0.0.1:8428";
  alertmanagerPort = config.services.prometheus.alertmanager.port;

  notIn = list: lib.concatStringsSep "|" list;
  exempt = ''instance!~"${notIn cfg.exemptHosts}"'';

  rule = alert: expr: summary: {
    inherit alert expr;
    "for" = t.pendingFor;
    annotations.summary = summary;
  };

  rules = [
    (rule "HostDown" ''up{job="node", ${exempt}} == 0'' "{{ $labels.instance }} is unreachable")
    (rule "ExporterDown" ''up{job!~"node|ping|victoriametrics", ${exempt}} == 0''
      "{{ $labels.job }} on {{ $labels.instance }} is not answering"
    )
    (rule "PingFailed" ''probe_success{job="ping"} == 0'' "{{ $labels.instance }} does not answer ping")
    (rule "DiskSpaceLow" ''
      node_filesystem_avail_bytes{fstype!~"tmpfs|ramfs|squashfs|overlay|efivarfs"}
        / node_filesystem_size_bytes < 0.10
      and node_filesystem_readonly == 0
    '' "{{ $labels.mountpoint }} on {{ $labels.instance }} has less than 10% free")
    (rule "MemoryLow" "node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes < 0.05"
      "{{ $labels.instance }} has less than 5% memory available"
    )
    (rule "UnitFailed" ''systemd_unit_state{state="failed", name!~"${notIn cfg.ignoredUnits}"} == 1''
      "{{ $labels.name }} failed on {{ $labels.instance }}"
    )
    (rule "BlockingDisabled" "blocky_blocking_enabled == 0"
      "blocky on {{ $labels.instance }} is not blocking"
    )
    (rule "DhcpPoolNearlyFull" ''
      sum by (instance) (kea_dhcp4_addresses_assigned_total)
        / sum by (instance) (kea_dhcp4_addresses_total) > 0.9
    '' "the DHCP pool on {{ $labels.instance }} is over 90% assigned")
  ];
in
{
  options.features.server.monitoring.alerts = {
    to = lib.mkOption {
      type = lib.types.str;
      description = "Recipient of alert mails.";
    };
    from = lib.mkOption {
      type = lib.types.str;
      description = "Sender of alert mails.";
    };
    smarthost = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1:25";
      description = "SMTP server alert mails are handed to.";
    };
    exemptHosts = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Hosts that may go down without alerting (suspending workstations).";
    };
    ignoredUnits = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "systemd units the UnitFailed alert skips, because they already mail on failure.";
    };
    timing = {
      pendingFor = lib.mkOption {
        type = lib.types.str;
        default = "5m";
        description = "How long a condition must hold before its alert fires.";
      };
      evaluationInterval = lib.mkOption {
        type = lib.types.str;
        default = "1m";
        description = "vmalert rule evaluation interval.";
      };
      groupWait = lib.mkOption {
        type = lib.types.str;
        default = "1m";
        description = "Delay before the first mail of a new alert group.";
      };
      groupInterval = lib.mkOption {
        type = lib.types.str;
        default = "10m";
        description = "Minimum gap between mails about changes in one group.";
      };
      repeatInterval = lib.mkOption {
        type = lib.types.str;
        default = "24h";
        description = "Reminder interval for alerts that keep firing.";
      };
    };
  };

  config = {
    services.vmalert.instances."" = {
      enable = true;
      settings = {
        "datasource.url" = "http://${vmAddress}";
        "remoteWrite.url" = "http://${vmAddress}";
        "remoteRead.url" = "http://${vmAddress}";
        "notifier.url" = [ "http://127.0.0.1:${toString alertmanagerPort}" ];
        "evaluationInterval" = t.evaluationInterval;
        "httpListenAddr" = "127.0.0.1:8880";
      };
      rules.groups = [
        {
          name = "nixconfig";
          inherit rules;
        }
      ];
    };

    services.prometheus.alertmanager = {
      enable = true;
      listenAddress = "127.0.0.1";
      extraFlags = [ "--cluster.listen-address=" ];
      configuration = {
        route = {
          receiver = "mail";
          group_by = [ "alertname" ];
          group_wait = t.groupWait;
          group_interval = t.groupInterval;
          repeat_interval = t.repeatInterval;
        };
        inhibit_rules = [
          {
            source_matchers = [ "alertname = HostDown" ];
            target_matchers = [ "alertname != HostDown" ];
            equal = [ "instance" ];
          }
        ];
        receivers = [
          {
            name = "mail";
            email_configs = [
              {
                inherit (cfg) to from smarthost;
                hello = config.networking.hostName;
                require_tls = false;
                send_resolved = true;
              }
            ];
          }
        ];
      };
    };
  };
}
