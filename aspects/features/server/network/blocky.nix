{ config, lib, ... }:
let
  fleet = config.nixosConfigurations;

  lanAccessModule =
    { config, hostName, ... }:
    let
      devices = config.features.server.network.devices;
      recordsOf =
        name: host:
        let
          vhosts = host.config.features.server.lanAccess.hosts or [ ];
          address =
            devices.${name}.address
              or (throw "blocky: host '${name}' serves lanAccess vhosts but has no entry in features.server.network.devices");
        in
        lib.genAttrs vhosts (_: address);
    in
    {
      features.server.blocky.localRecords = lib.mkMerge (
        lib.mapAttrsToList recordsOf (lib.filterAttrs (name: _: name != hostName) fleet)
      );
    };
in
{
  aspects.server.network.blocky = {
    description = "blocky DNS: blocklists, split-horizon for lanAccess vhosts, device names, Prometheus metrics.";
    nixos = {
      imports = [
        (import ./_blocky.nix { inherit lib; })
        lanAccessModule
      ];
    };
  };
}
