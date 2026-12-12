{ inputs, ... }:
{
  aspects.dev.languages.nix = {
    description = "Nix toolchain, nib language server and nixfmt formatting.";
    home =
      {
        pkgs,
        lib,
        osConfig,
        ...
      }:
      let
        nib = pkgs.callPackage "${inputs.nib}/nix/package.nix" { };
        onFinix = osConfig != null && osConfig ? finit;
      in
      {
        packages = [
          nib
          pkgs.nixfmt
        ];
        xdg.config.files."nib/nib.toml" = lib.mkIf onFinix {
          text = ''
            [eval]
            configuration = "finixConfigurations.${osConfig.networking.hostName}"
          '';
        };
        rum.programs.helix.languages = {
          language-server.nib = {
            command = "${nib}/bin/nib";
            args = [ "lsp" ];
          };
          language = [
            {
              name = "nix";
              auto-format = true;
              language-servers = [ "nib" ];
              formatter.command = "${pkgs.nixfmt}/bin/nixfmt";
            }
          ];
        };
      };
  };
}
