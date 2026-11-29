{ config, ... }: {
  aspects.server.backup.restic = {
    description = "Nightly restic backups with retention pruning.";
    includes = with config.aspectLib.aspectNames; [ core.sops ];
    nixos =
      {
        config,
        hostName,
        lib,
        ...
      }:
      {
        sops.secrets.restic-password = { };

        services.restic.backups.system = {
          initialize = true;
          passwordFile = config.sops.secrets.restic-password.path;
          repository = lib.mkDefault "/backup/${hostName}";
          timerConfig = {
            OnCalendar = "daily";
            Persistent = true;
            RandomizedDelaySec = "1h";
          };
          pruneOpts = [
            "--keep-daily 7"
            "--keep-weekly 4"
            "--keep-monthly 6"
          ];
        };
      };
  };
}
