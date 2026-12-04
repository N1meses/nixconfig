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

        # Ahead of nixpkgs: v1.1.1 adds Qwen4-35B-A3B and MiniCPM5 MoE. Values from nixpkgs#597429.
        # Falls back to the pinned package once it reaches 1.1.1.
        llama-cpp =
          let
            pinned = pkgs.pkgsCuda.llama-cpp;
          in
          if lib.versionAtLeast pinned.version "1.1.1" then
            pinned
          else
            pinned.overrideAttrs (finalAttrs: _: {
              version = "1.1.1";
              src = pkgs.fetchFromGitHub {
                owner = "ggml-org";
                repo = "llama.cpp";
                tag = "v${finalAttrs.version}";
                hash = "sha256-TbaztJwADE4M3BsdAQ/tz44UuzHWDRU6uWZWInzjgLw=";
              };
              npmDepsHash = "sha256-ogXf1Ay3TnCLbkMcXVHdZhxL3PzJdlMT+RyXpcy/Qrw=";
            });
        llama-server = lib.getExe' llama-cpp "llama-server";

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
            # A separate draft model comes from the same repo and rev as the main one.
            ++ lib.optional (m ? draft) "-md ${fetchModel (m // m.draft)}"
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
