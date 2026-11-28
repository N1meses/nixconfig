{ lib }:
{
  key = "nixconfig/server/network/devices";

  options.features.server.network = {
    localDomain = lib.mkOption {
      type = lib.types.str;
      default = "home";
      description = "Suffix for device names in local DNS: <name>.<localDomain>.";
    };

    devices = lib.mkOption {
      default = { };
      description = "Devices on the LAN. Feeds DHCP reservations and local DNS names.";
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            address = lib.mkOption {
              type = lib.types.str;
              description = "IPv4 address, without prefix length.";
            };
            mac = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "MAC address. Required for a DHCP reservation.";
            };
            assignment = lib.mkOption {
              type = lib.types.enum [
                "static"
                "dhcp"
              ];
              default = "static";
              description = "static: configured on the device itself. dhcp: reserved in the router's DHCP server.";
            };
          };
        }
      );
    };
  };
}
