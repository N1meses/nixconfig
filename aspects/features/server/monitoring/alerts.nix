{ pkgs, ... }:
let
  failing = {
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${pkgs.coreutils}/bin/false";
    };
  };

  alertsTest = pkgs.testers.runNixOSTest {
    name = "monitoring-alerts";

    nodes.monitor =
      { nodes, ... }:
      {
        imports = [
          ./_core.nix
          ./_alerts.nix
        ];
        virtualisation.vlans = [ 1 ];
        virtualisation.memorySize = 2048;
        environment.systemPackages = [
          pkgs.curl
          pkgs.jq
        ];
        systemd.services.mailpit = {
          wantedBy = [ "multi-user.target" ];
          serviceConfig.ExecStart = "${pkgs.mailpit}/bin/mailpit --smtp 127.0.0.1:1025 --listen 127.0.0.1:8025";
        };
        features.server.monitoring = {
          interface = "eth1";
          scrapeInterval = "2s";
          hosts = {
            watched = {
              address = "target";
              inherit (nodes.target.features.server.monitoring.exporters) ports;
            };
            sleeper = {
              address = "192.168.1.250";
              ports.node = 9100;
            };
          };
          alerts = {
            to = "ops@example.test";
            from = "monitor@example.test";
            smarthost = "127.0.0.1:1025";
            exemptHosts = [ "sleeper" ];
            ignoredUnits = [ "ignored.service" ];
            timing = {
              pendingFor = "4s";
              evaluationInterval = "2s";
              groupWait = "2s";
              groupInterval = "4s";
              repeatInterval = "1h";
            };
          };
          grafana = {
            adminPasswordFile = "${pkgs.writeText "admin-pw" "pw"}";
            secretKeyFile = "${pkgs.writeText "secret-key" "key"}";
          };
        };
      };

    nodes.target = {
      imports = [ ./_exporters.nix ];
      virtualisation.vlans = [ 1 ];
      features.server.monitoring.exporters.interface = "eth1";
      systemd.services.broken = failing;
      systemd.services.ignored = failing;
    };

    testScript = ''
      import json

      start_all()
      for unit in ["victoriametrics", "vmalert", "alertmanager", "mailpit"]:
          monitor.wait_for_unit(f"{unit}.service")
      target.wait_for_unit("prometheus-node-exporter.service")
      target.wait_for_unit("prometheus-systemd-exporter.service")

      def mails():
          listing = json.loads(monitor.succeed("curl -sf http://127.0.0.1:8025/api/v1/messages"))
          out = []
          for m in listing["messages"]:
              full = json.loads(monitor.succeed(f"curl -sf http://127.0.0.1:8025/api/v1/message/{m['ID']}"))
              out.append((m["Subject"], (full.get("Text") or "") + (full.get("HTML") or "")))
          return out

      def wait_mail(*words):
          found = []
          def check(_):
              found[:] = [m for m in mails() if all(w in m[0] for w in words)]
              return bool(found)
          retry(check, timeout_seconds=120)
          return found[0]

      with subtest("a failed unit mails, a unit that mails itself does not"):
          target.fail("systemctl start broken.service")
          target.fail("systemctl start ignored.service")
          subject, body = wait_mail("FIRING", "UnitFailed")
          assert "broken.service" in body, body
          assert "ignored.service" not in body, body

      with subtest("a down host mails, an exempt host does not"):
          target.succeed("systemctl stop prometheus-node-exporter.service")
          subject, body = wait_mail("FIRING", "HostDown")
          assert "watched" in body, body
          assert "sleeper" not in body, body

      with subtest("recovery mails a resolved notice"):
          target.succeed("systemctl start prometheus-node-exporter.service")
          wait_mail("RESOLVED", "HostDown")

      with subtest("vmalert and alertmanager listen on loopback only"):
          listeners = monitor.succeed("ss -Hltn")
          assert "127.0.0.1:8880" in listeners, listeners
          assert "127.0.0.1:9093" in listeners, listeners
          assert ":9094" not in listeners, listeners
    '';
  };
in
{
  checks.monitoring-alerts = alertsTest;
}
