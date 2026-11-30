{
  config,
  lib,
  pkgs,
  ...
}:
let
  coreModule = ./_core.nix;
  fleet = config.nixosConfigurations;
  tailnet = import ./_tailnet.nix;

  fleetModule =
    { config, hostName, ... }:
    let
      configOf = name: host: if name == hostName then config else host.config;
      portsOf = name: host: (configOf name host).features.server.monitoring.exporters.ports or { };
      mailedUnitsOf = name: host: (configOf name host).features.server.mail.alerts.units or [ ];
      scraped = lib.filterAttrs (name: host: portsOf name host != { }) fleet;
    in
    {
      features.server.monitoring.hosts = lib.mapAttrs (name: host: {
        address =
          tailnet.${name}
            or (throw "monitoring: host '${name}' runs exporters but has no tailnet address in _tailnet.nix");
        ports = portsOf name host;
      }) scraped;

      features.server.monitoring.alerts = {
        inherit (config.features.server.mail.alerts) to;
        inherit (config.features.server.mail) from;
        ignoredUnits = lib.unique (
          map (u: "${u}.service") (lib.concatLists (lib.mapAttrsToList mailedUnitsOf fleet))
        );
      };
    };

  testPassword = "test-admin-pw";

  monitoringTest = pkgs.testers.runNixOSTest {
    name = "monitoring";

    nodes.server = {
      imports = [ coreModule ];
      virtualisation.vlans = [
        1
        2
      ];
      virtualisation.memorySize = 2048;
      environment.systemPackages = [
        pkgs.curl
        pkgs.jq
      ];
      features.server.monitoring = {
        interface = "eth1";
        scrapeInterval = "2s";
        grafana = {
          adminPasswordFile = "${pkgs.writeText "admin-pw" testPassword}";
          secretKeyFile = "${pkgs.writeText "secret-key" "test-secret-key"}";
        };
      };
    };

    nodes.tailnet = {
      virtualisation.vlans = [ 1 ];
      environment.systemPackages = [ pkgs.curl ];
    };

    nodes.lan = {
      virtualisation.vlans = [ 2 ];
      environment.systemPackages = [ pkgs.curl ];
    };

    testScript = ''
      import json

      start_all()
      server.wait_for_unit("victoriametrics.service")
      server.wait_for_unit("grafana.service")
      server.wait_for_open_port(3001)

      api = "curl -sf -u admin:${testPassword} http://127.0.0.1:3001"

      def addr(iface):
          out = server.succeed(f"ip -4 -o addr show {iface}").split()
          return out[out.index("inet") + 1].split("/")[0]

      with subtest("victoriametrics scrapes itself"):
          server.wait_until_succeeds(
              "curl -sf -G --data-urlencode 'query=up{job=\"victoriametrics\"}' http://127.0.0.1:8428/api/v1/query"
              " | jq -e '.data.result[0].value[1] == \"1\"'",
              timeout=60,
          )

      with subtest("victoriametrics listens on loopback only"):
          listeners = server.succeed("ss -Hltn 'sport = :8428'")
          assert "127.0.0.1:8428" in listeners, listeners
          server.fail(f"curl -sf --max-time 3 http://{addr('eth1')}:8428/health")

      with subtest("admin password comes from the file"):
          server.succeed(f"{api}/api/health")
          server.succeed(f"{api}/api/user | jq -e '.login == \"admin\"'")
          server.fail("curl -sf -u admin:admin http://127.0.0.1:3001/api/user")

      with subtest("datasource is provisioned and reaches victoriametrics"):
          server.succeed(f"{api}/api/datasources/uid/victoriametrics | jq -e '.isDefault'")
          health = server.succeed(
              "curl -s -u admin:${testPassword} http://127.0.0.1:3001/api/datasources/uid/victoriametrics/health"
          )
          assert json.loads(health).get("status") == "OK", health

      with subtest("dashboards are provisioned with the blocky URL filled in"):
          server.wait_until_succeeds(f"{api}/api/dashboards/uid/rYdddlPWk", timeout=30)
          blocky = json.loads(server.succeed(
              f"{api}/apis/dashboard.grafana.app/v2/namespaces/default/dashboards/blocky-dns"
          ))
          variables = {v["spec"]["name"]: v["spec"] for v in blocky["spec"]["variables"]}
          url = variables["blocky_url"]["query"]
          assert url == "http://athena:4000", url

      with subtest("grafana is reachable only on the configured interface"):
          tailnet.wait_until_succeeds("curl -sf --max-time 3 http://server:3001/api/health", timeout=30)
          lan_ip = addr("eth2")
          lan.succeed(f"ping -c1 -W3 {lan_ip}")
          lan.fail(f"curl -sf --max-time 3 http://{lan_ip}:3001/api/health")
    '';
  };
in
{
  aspects.server.monitoring.core = {
    description = "VictoriaMetrics + Grafana (tailscale-only) with provisioned dashboards, vmalert + Alertmanager mailing through the relay.";
    includes = with config.aspectLib.aspectNames; [
      core.sops
      server.mail.alerts
    ];
    nixos =
      { config, ... }:
      {
        imports = [
          coreModule
          ./_alerts.nix
          fleetModule
        ];
        sops.secrets."grafana-admin-password".owner = "grafana";
        sops.secrets."grafana-secret-key".owner = "grafana";
        features.server.monitoring.grafana = {
          adminPasswordFile = config.sops.secrets."grafana-admin-password".path;
          secretKeyFile = config.sops.secrets."grafana-secret-key".path;
        };
      };
  };

  checks.monitoring = monitoringTest;
}
