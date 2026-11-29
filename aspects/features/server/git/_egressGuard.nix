{ config, lib, ... }:
let
  guards = config.features.server.egressGuard;

  blockedV4 = [
    "0.0.0.0/8"
    "10.0.0.0/8"
    "100.64.0.0/10"
    "127.0.0.0/8"
    "169.254.0.0/16"
    "172.16.0.0/12"
    "192.0.0.0/24"
    "192.0.2.0/24"
    "192.168.0.0/16"
    "198.18.0.0/15"
    "198.51.100.0/24"
    "203.0.113.0/24"
    "224.0.0.0/4"
    "240.0.0.0/4"
  ];
  blockedV6 = [
    "::/128"
    "::1/128"
    "::ffff:0:0/96"
    "64:ff9b::/96"
    "2002::/16"
    "fc00::/7"
    "fe80::/10"
    "ff00::/8"
  ];

  chainOf = user: "egress-guard-${user}";
  jump = user: "OUTPUT -m owner --uid-owner ${user} -m conntrack --ctstate NEW -j ${chainOf user}";

  start =
    user: guard:
    let
      chain = chainOf user;
    in
    ''
      ip46tables -N ${chain} 2>/dev/null || true
      ip46tables -F ${chain}
      ip46tables -D ${jump user} 2>/dev/null || true
      ip46tables -A ${jump user}
      ip46tables -A ${chain} -p udp --dport 53 -j RETURN
      ip46tables -A ${chain} -p tcp --dport 53 -j RETURN
      ${lib.concatMapStrings (a: ''
        iptables -w -A ${chain} -d ${a.address} -p tcp --dport ${toString a.port} -j RETURN
      '') guard.allowTcp}
      ${lib.concatMapStrings (r: ''
        iptables -w -A ${chain} -d ${r} -j REJECT
      '') blockedV4}
      ${lib.concatMapStrings (r: ''
        ip6tables -w -A ${chain} -d ${r} -j REJECT
      '') blockedV6}
    '';

  stop = user: _: ''
    ip46tables -D ${jump user} 2>/dev/null || true
    ip46tables -F ${chainOf user} 2>/dev/null || true
    ip46tables -X ${chainOf user} 2>/dev/null || true
  '';
in
{
  options.features.server.egressGuard = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule {
        options.allowTcp = lib.mkOption {
          type = lib.types.listOf (
            lib.types.submodule {
              options = {
                address = lib.mkOption {
                  type = lib.types.str;
                  description = "IPv4 address the user may reach although it is private.";
                };
                port = lib.mkOption {
                  type = lib.types.port;
                  description = "TCP port on that address.";
                };
              };
            }
          );
          default = [ ];
          description = "Exceptions to the block of private, loopback and reserved destinations.";
        };
      }
    );
    default = { };
    description = ''
      Per system user: reject new outbound connections to private, loopback, link-local,
      CGNAT and reserved addresses, except DNS and the listed exceptions. Replies to inbound
      connections are not affected.
    '';
  };

  config = lib.mkIf (guards != { }) {
    assertions = [
      {
        assertion = !config.networking.nftables.enable;
        message = "features.server.egressGuard is written for the iptables firewall backend.";
      }
    ];
    networking.firewall.extraCommands = lib.concatStrings (lib.mapAttrsToList start guards);
    networking.firewall.extraStopCommands = lib.concatStrings (lib.mapAttrsToList stop guards);
  };
}
