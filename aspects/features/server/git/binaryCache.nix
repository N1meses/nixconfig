{ config, ... }: {
  aspects.server.git.binaryCache = {
    description = "harmonia binary cache with harmonia-gc, published on the tailnet.";
    includes = with config.aspectLib.aspectNames; [ core.sops ];
    nixos =
      { config, ... }:
      {
        services.harmonia = {
          cache = {
            enable = true;
            signKeyPaths = [ config.sops.secrets."atlas-cache-key".path ];
            settings = {
              priority = 30;
            };
          };

          gc = {
            enable = true;
            automatic = true;
            deleteOlderThan = "7d";
            keepRecent = "30d";
          };
        };

        nix.gc.automatic = false;

        sops.secrets."atlas-cache-key" = { };

        networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 5000 ];
      };
  };
}
