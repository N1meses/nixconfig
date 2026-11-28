{ lib }:
let
  devicesModule = import ./_devices.nix { inherit lib; };
in
{ config, ... }:
let
  cfg = config.features.server.blocky;
  net = config.features.server.network;

  deviceRecords = lib.mapAttrs' (
    name: d: lib.nameValuePair "${name}.${net.localDomain}" d.address
  ) net.devices;
in
{
  imports = [ devicesModule ];

  options.features.server.blocky = {
    interfaces = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      example = [ "enp2s0" ];
      description = "Interfaces DNS (port 53) is served on. tailscale0 is trusted and needs no entry.";
    };
    upstreams = lib.mkOption {
      type = lib.types.nonEmptyListOf lib.types.str;
      example = [ "https://1.1.1.1/dns-query" ];
      description = "Upstream resolvers, in blocky's notation.";
    };
    denylists = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Blocklists: URLs, file paths or inline lists.";
    };
    localRecords = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        "forgejo.nimeses.com" = "192.168.68.50";
      };
      description = "Split-horizon names answered locally. Subdomains are included.";
    };
    metricsPort = lib.mkOption {
      type = lib.types.port;
      default = 4000;
      description = "HTTP port for Prometheus metrics and the API, opened on tailscale0 only.";
    };
  };

  config = {
    services.blocky = {
      enable = true;
      settings = {
        ports = {
          dns = 53;
          http = cfg.metricsPort;
        };
        upstreams.groups.default = cfg.upstreams;
        customDNS = {
          filterUnmappedTypes = true;
          mapping = cfg.localRecords // deviceRecords;
        };
        blocking = {
          denylists.ads = cfg.denylists;
          clientGroupsBlock.default = [ "ads" ];
          blockType = "nxDomain";
          loading.strategy = "fast";
        };
        prometheus.enable = true;
        queryLog.type = "none";
      };
    };

    networking.firewall.interfaces = lib.mkMerge [
      (lib.genAttrs cfg.interfaces (_: {
        allowedUDPPorts = [ 53 ];
        allowedTCPPorts = [ 53 ];
      }))
      { tailscale0.allowedTCPPorts = [ cfg.metricsPort ]; }
    ];
  };
}
