{ pkgs, ... }:
let
  exportersModule = ./_exporters.nix;

  exportersTest = pkgs.testers.runNixOSTest {
    name = "monitoring-exporters";

    nodes.monitor =
      { nodes, ... }:
      {
        imports = [ ./_core.nix ];
        virtualisation.vlans = [ 1 ];
        virtualisation.memorySize = 2048;
        environment.systemPackages = [
          pkgs.curl
          pkgs.jq
        ];
        features.server.monitoring = {
          interface = "eth1";
          scrapeInterval = "2s";
          hosts.target = {
            address = "target";
            inherit (nodes.target.features.server.monitoring.exporters) ports;
          };
          pingTargets = [
            "target"
            "192.168.1.250"
          ];
          grafana = {
            adminPasswordFile = "${pkgs.writeText "admin-pw" "pw"}";
            secretKeyFile = "${pkgs.writeText "secret-key" "key"}";
          };
        };
      };

    nodes.target = {
      imports = [ exportersModule ];
      virtualisation.vlans = [
        1
        2
      ];
      features.server.monitoring.exporters = {
        interface = "eth1";
        smartctl.enable = true;
      };
      services.kea.dhcp4 = {
        enable = true;
        settings = {
          interfaces-config.interfaces = [ "eth2" ];
          lease-database = {
            type = "memfile";
            persist = false;
          };
          subnet4 = [
            {
              id = 1;
              subnet = "192.168.2.0/24";
              pools = [ { pool = "192.168.2.100 - 192.168.2.200"; } ];
            }
          ];
        };
      };
    };

    nodes.lan = {
      virtualisation.vlans = [ 2 ];
      environment.systemPackages = [ pkgs.curl ];
    };

    testScript = ''
      import json
      import shlex

      start_all()
      monitor.wait_for_unit("victoriametrics.service")
      target.wait_for_unit("prometheus-kea-exporter.service")

      def query(q):
          out = monitor.succeed(
              f"curl -sf -G --data-urlencode {shlex.quote('query=' + q)} http://127.0.0.1:8428/api/v1/query"
          )
          return json.loads(out)["data"]["result"]

      def wait_value(q, want):
          def check(_):
              r = query(q)
              return len(r) == 1 and r[0]["value"][1] == want
          retry(check, timeout_seconds=90)

      with subtest("every published exporter is scraped and labelled with the host name"):
          for job in ["node", "systemd", "smartctl", "kea"]:
              wait_value(f'up{{job="{job}",instance="target"}}', "1")

      with subtest("kea exporter reads the kea control socket"):
          wait_value('count({__name__=~"kea_dhcp4_.*",instance="target"}) > bool 0', "1")

      with subtest("kea starts cleanly next to the exporter"):
          for _ in range(3):
              target.succeed("systemctl restart prometheus-kea-exporter.service kea-dhcp4-server.service")
          target.wait_for_unit("kea-dhcp4-server.service")
          target.fail("journalctl -u kea-dhcp4-server.service -o cat | grep -q DHCP4_CONFIG_LOAD_FAIL")

      with subtest("ping probes report reachable and unreachable targets"):
          wait_value('probe_success{job="ping",instance="target"}', "1")
          wait_value('probe_success{job="ping",instance="192.168.1.250"}', "0")

      with subtest("exporters are reachable only on the configured interface"):
          out = target.succeed("ip -4 -o addr show eth2").split()
          lan_ip = out[out.index("inet") + 1].split("/")[0]
          lan.succeed(f"ping -c1 -W3 {lan_ip}")
          for port in [9100, 9558, 9633, 9547]:
              lan.fail(f"curl -sf --max-time 3 http://{lan_ip}:{port}/metrics")
    '';
  };
in
{
  aspects.server.monitoring.exporters = {
    description = "Prometheus exporters (node, systemd, opt-in smartctl, kea when DHCP runs), reachable over tailscale.";
    nixos.imports = [ exportersModule ];
  };

  checks.monitoring-exporters = exportersTest;
}
