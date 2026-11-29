_: {
  aspects.server.ai.searxng = {
    description = "SearXNG meta-search on the tailnet, with the JSON API that LLM search tools use.";
    nixos =
      { pkgs, ... }:
      let
        secretFile = "/var/lib/searx-secret/env";
      in
      {
        services.searx = {
          enable = true;
          environmentFile = secretFile;
          settings = {
            server = {
              bind_address = "0.0.0.0";
              port = 8888;
              secret_key = "$SEARX_SECRET_KEY";
              limiter = false;
              public_instance = false;
            };
            search.formats = [
              "html"
              "json"
            ];
          };
        };

        systemd.services.searx-secret = {
          description = "Generate SearXNG's secret key once";
          requiredBy = [ "searx-init.service" ];
          before = [ "searx-init.service" ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            StateDirectory = "searx-secret";
            StateDirectoryMode = "0700";
            UMask = "0077";
          };
          script = ''
            if [ ! -s ${secretFile} ]; then
              echo "SEARX_SECRET_KEY=$(${pkgs.openssl}/bin/openssl rand -hex 32)" > ${secretFile}
            fi
          '';
        };

        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 8888 ];
      };
  };
}
