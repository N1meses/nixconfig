_: {
  aspects.server.ai.llamaSwap = {
    description = "llama.cpp on CUDA behind llama-swap, models pinned in _models.nix, reachable over tailscale.";
    nixos =
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        models = import ./_models.nix;
        llama-server = lib.getExe' pkgs.pkgsCuda.llama-cpp "llama-server";

        fetchModel =
          m:
          pkgs.fetchurl {
            name = m.file;
            url = "https://huggingface.co/${m.repo}/resolve/${m.rev}/${m.file}";
            inherit (m) sha256;
          };

        mkModel = _: m: {
          cmd = lib.concatStringsSep " " (
            [
              llama-server
              "--port \${PORT}"
              "-m ${fetchModel m}"
              "-c ${toString m.ctx}"
              "-fa on -ctk ${m.cacheType or "q8_0"} -ctv ${m.cacheType or "q8_0"}"
              "--cache-ram 16384"
              "--no-webui"
            ]
            ++ (m.extraArgs or [ ])
          );
          ttl = 600;
        };
      in
      {
        services.llama-swap = {
          enable = true;
          listenAddress = "0.0.0.0";
          port = 8080;
          settings = {
            healthCheckTimeout = 300;
            logToStdout = "proxy,upstream";
            models = lib.mapAttrs mkModel models;
          };
        };

        systemd.services.llama-swap-unload = {
          description = "Unload llama-swap models before sleep";
          wantedBy = [ "sleep.target" ];
          before = [
            "sleep.target"
            "nvidia-suspend.service"
            "nvidia-hibernate.service"
          ];
          after = [ "llama-swap.service" ];
          path = [
            pkgs.curl
            pkgs.procps
          ];
          serviceConfig.Type = "oneshot";
          script = ''
            curl -s -m 20 -X POST http://127.0.0.1:${toString config.services.llama-swap.port}/api/models/unload || true
            # wait for the llama-server process to exit so its VRAM is actually free
            for _ in $(seq 1 30); do pgrep -x llama-server >/dev/null || exit 0; sleep 0.5; done
          '';
        };

        nix.settings = {
          substituters = [ "https://cache.nixos-cuda.org" ];
          trusted-public-keys = [ "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=" ];
        };
      };
  };
}
