_:
let
  models = import ../../../server/ai/_models.nix;
  endpoints = import ./_endpoints.nix;
in
{
  aspects.dev.tools.ai.pi = {
    description = "pi coding agent (~1.6k-token prompt vs opencode's ~15k) on llama-swap, confined by bubblewrap to the current project.";

    wrapper =
      { lib, pkgs, ... }:
      import ./_sandbox.nix { inherit pkgs lib; } {
        name = "pi";
        exe = "${pkgs.pi-coding-agent}/bin/pi";
        rw = [ ".pi" ];
        ro = [ ".pi/agent/extensions" ];
        packages = import ./_extrapackages.nix pkgs;
        env.PI_CLIPBOARD_OSC52 = "1";
      };

    home =
      { lib, pkgs, ... }:
      let
        perModel = lib.mapAttrs' (
          name: m:
          lib.nameValuePair "llama-swap/${name}" {
            reserveTokens = lib.min 16384 (m.ctx / 8);
            keepRecentTokens = lib.min 20000 (m.ctx / 4);
          }
        ) models;
      in
      {
        files.".pi/agent/models.json".text = builtins.toJSON {
          providers.llama-swap = {
            baseUrl = endpoints.llamaSwap;
            api = "openai-completions";
            apiKey = "none";
            models = lib.mapAttrsToList (name: m: {
              id = name;
              contextWindow = m.ctx;
              maxTokens = lib.min 16384 (m.ctx / 4);
            }) models;
          };
        };

        files.".pi/agent/settings.json" = {
          type = "copy";
          text = builtins.toJSON {
            defaultProvider = "llama-swap";
            defaultModel = "qwen-pi-27b";
            compaction.modelOverrides = perModel;
          };
        };

        # PLAN.md (written by the agent per AGENTS.md) is pinned at the head of every request,
        # so compaction can't drop it; head position keeps llama-server's prompt-cache prefix stable
        files.".pi/agent/extensions/plan-anchor.ts".text = ''
          import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
          import { existsSync, readFileSync } from "node:fs";
          import { join } from "node:path";

          export default function (pi: ExtensionAPI) {
            pi.on("context", async (event, ctx) => {
              const file = join(ctx.cwd, "PLAN.md");
              if (!existsSync(file)) return undefined;
              const plan = readFileSync(file, "utf8").slice(0, 6000);
              const pinned = {
                role: "user" as const,
                content: [{ type: "text" as const, text:
                  "[Pinned plan from PLAN.md, maintained by you. Not a new request: keep to it, update it as steps finish.]\n" + plan }],
                timestamp: 0,
              };
              return { messages: [pinned, ...event.messages] };
            });
          }
        '';

        files.".pi/agent/extensions/permission-gate.ts".source =
          "${pkgs.pi-coding-agent.src}/packages/coding-agent/examples/extensions/permission-gate.ts";
      };
  };
}
