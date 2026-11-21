{ config, ... }:
{
  aspects.server.ai.searxng = {
    description = "SearXNG meta-search on the tailnet, with the JSON API that LLM search tools use.";
    includes = with config.aspectLib.aspectNames; [ core.sops ];
    nixos =
      { config, ... }:
      {
        services.searx = {
          enable = true;
          environmentFile = config.sops.secrets."searx-env".path;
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

        sops.secrets."searx-env" = { };

        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 8888 ];
      };
  };
}
