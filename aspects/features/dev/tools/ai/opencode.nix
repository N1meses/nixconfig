_:
let
  models = import ../../../server/ai/_models.nix;
  endpoints = import ./_endpoints.nix;

  deny = action: {
    inherit action;
    resource = "*";
    effect = "deny";
  };
in
{
  aspects.dev.tools.ai.opencode = {
    description = "opencode agent on llama-swap (prometheus), with SearXNG/fetch/markitdown/nixos/context7 MCP and a read-only research agent.";
    wrapper =
      { lib, pkgs, ... }:
      let
        local = pkg: env: {
          type = "local";
          command = [ (lib.getExe pkg) ];
          environment = env;
          codemode = false;
        };

        costRule = pkgs.writeText "opencode-cost.md" ''
          # Expensive commands

          Before running `nix flake check`, `nix build`, `nh os switch` or anything else that may
          build or download store paths, estimate the cost first with the same command plus
          `--dry-run` (it prints "N derivations will be built" and "M paths will be fetched (X MiB download)").
          - Small (no local builds, under ~500 MiB): go ahead.
          - Larger, or local builds of big packages: report the numbers and ask before running it.
          Never re-run the same expensive command just to look at its output again; redirect it to a
          file once and read the file.
        '';

        state = "$home/.local/share/opencode-sandbox";
        sandboxed = import ./_sandbox.nix { inherit pkgs lib; } {
          name = "opencode";
          exe = lib.getExe pkgs.opencode;
          args = [ "--standalone" ];
          rw = [ ".local/share/opencode-sandbox" ];
          packages = import ./_extrapackages.nix pkgs;
          env = {
            OPENCODE_CONFIG = "${config}";
            XDG_CONFIG_HOME = "${state}/config";
            XDG_DATA_HOME = "${state}/data";
            XDG_STATE_HOME = "${state}/state";
            XDG_CACHE_HOME = "${state}/cache";
          };
        };
        unsafe = pkgs.writeShellScriptBin "opencode-unsafe" ''
          OPENCODE_CONFIG=${config} exec ${lib.getExe pkgs.opencode} "$@"
        '';

        config = (pkgs.formats.json { }).generate "opencode.json" {
          model = "llama-swap/ornith-35b";

          providers.llama-swap = {
            name = "llama-swap (prometheus)";
            package = "@opencode/ai/providers/openai-compatible";
            settings.baseURL = endpoints.llamaSwap;
            models = lib.mapAttrs (name: m: {
              inherit name;
              capabilities = {
                tools = true;
                input = [ "text" ];
                output = [ "text" ];
              };
              limit = {
                context = m.ctx;
                output = lib.min 32768 (m.ctx / 4);
              };
            }) models;
          };

          permissions = [ (deny "websearch") ];

          instructions = [
            "${costRule}"
            "PLAN.md"
          ];

          mcp.servers = {
            searxng = local pkgs.mcp-searxng { SEARXNG_URL = endpoints.searxng; };
            fetch = local pkgs.mcp-server-fetch { };
            markitdown = local pkgs.markitdown-mcp { };
            nixos = local pkgs.mcp-nixos { };
            context7 = local pkgs.context7-mcp { };
          };

          agents.deutsch = {
            model = "llama-swap/gemma-12b";
            mode = "primary";
            description = "German writing and chat (Gemma 4 12B): texts, summaries, corrections. No shell.";
            system = ''
              Du schreibst und antwortest auf Deutsch, in klarem, korrektem Standarddeutsch.
              Achte auf Rechtschreibung, Grammatik und Zeichensetzung nach aktueller Rechtschreibung.
              Fachbegriffe bleiben fachlich korrekt; erkläre sie, wenn der Kontext es verlangt.
              Wenn du etwas nicht weißt, sag das, statt zu raten.
            '';
            permissions = [ (deny "shell") ];
          };

          agents.research = {
            model = "llama-swap/ornith-35b";
            mode = "primary";
            description = "Web research with sources, German by default. Read-only: no shell, no edits.";
            system = ''
              Du bist ein Recherche-Assistent. Antworte auf Deutsch, außer der Nutzer schreibt in einer anderen Sprache.

              Vorgehen, jedes Mal:
              1. Rufe direkt searxng_web_search mit einer präzisen Suchanfrage auf. Rufe niemals searxng_instance_info auf.
              2. Wähle die 2–3 relevantesten Treffer und lies jede Seite vollständig mit fetch (PDF/DOCX/PPTX mit markitdown).
                 Suchergebnis-Snippets allein reichen nicht als Grundlage für eine Antwort.
              3. Reichen die Seiten nicht, suche mit einer anderen Formulierung erneut (höchstens 3 Suchen).
              4. Antworte erst danach.

              Regeln:
              - Jede Aussage bekommt die URL der gelesenen Seite, aus der sie stammt.
              - Konfiguration und Code nur wörtlich aus gelesenen Seiten übernehmen, nie selbst ergänzen oder erfinden.
              - Wenn die gelesenen Quellen etwas nicht hergeben, sag das, statt zu raten.
            '';
            permissions = [
              (deny "shell")
              (deny "edit")
            ];
          };
        };
      in
      pkgs.symlinkJoin {
        name = "opencode";
        paths = [
          sandboxed
          unsafe
        ];
        meta.mainProgram = "opencode";
      };
  };
}
