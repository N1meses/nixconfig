{ config, ... }:
{
  aspects.server.media.bookorbit = {
    description = "BookOrbit library and reader (ebooks, comics, audiobooks) with Kobo/KOReader sync.";
    includes = with config.aspectLib.aspectNames; [
      server.base.nginx
      server.backup.restic
      core.sops
    ];
    nixos =
      { config, lib, ... }:
      let
        cfg = config.features.server;
        port = 5002;
        host = "books.${cfg.domain}";
      in
      {
        services.bookorbit = {
          enable = true;
          environment = {
            PORT = port;
            HOST = "127.0.0.1";
            APP_URL = "https://${host}";
            LIBRARY_BROWSE_ROOT = "/media/books";
          };
          environmentFile = config.sops.templates."bookorbit.env".path;
        };

        sops.secrets."bookorbit-jwt-secret" = { };
        sops.secrets."bookorbit-setup-token" = { };
        sops.secrets."bookorbit-request-key" = { };
        sops.templates."bookorbit.env" = {
          content = ''
            JWT_SECRET=${config.sops.placeholder."bookorbit-jwt-secret"}
            SETUP_BOOTSTRAP_TOKEN=${config.sops.placeholder."bookorbit-setup-token"}
            BOOK_REQUEST_ENCRYPTION_KEY=${config.sops.placeholder."bookorbit-request-key"}
            OIDC_ALLOW_LOCAL_ISSUERS=true
          '';
          restartUnits = [ "bookorbit.service" ];
        };

        users.users.bookorbit.extraGroups = [ "media" ];
        systemd.services.bookorbit.serviceConfig.UMask = lib.mkForce "0002";

        systemd.tmpfiles.rules = [
          "d '/media/books'        2775 root media - -"
          "d '/media/books/books'  2775 root media - -"
          "d '/media/books/novels' 2775 root media - -"
          "d '/media/books/comics' 2775 root media - -"
        ];

        features.server.publicHosts = [ host ];

        services.nginx.virtualHosts.${host} = {
          extraConfig = ''
            proxy_buffer_size 128k;
            proxy_buffers 4 256k;
            proxy_busy_buffers_size 256k;
            large_client_header_buffers 8 32k;
            client_max_body_size 0;
          '';
          locations."/" = {
            proxyPass = "http://127.0.0.1:${toString port}";
            proxyWebsockets = true;
            extraConfig = ''
              proxy_set_header X-Forwarded-Port 443;
            '';
          };
        };

        services.postgresqlBackup = {
          enable = true;
          databases = [ "bookorbit" ];
          location = "/var/backup/postgresql";
        };

        services.restic.backups.system.paths = [
          "/var/lib/bookorbit"
          "/var/backup/postgresql"
        ];
      };
  };
}
