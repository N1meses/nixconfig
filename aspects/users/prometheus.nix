{ config, lib, ... }:
{
  users.prometheus = {
    description = "user for prometheus";
    extraGroups = [
      "gamemode"
      "libvirtd"
      "kvm"
    ];
    keys = map builtins.readFile (lib.filesystem.listFilesRecursive ../features/core/super/keys);
    includes = with config.aspectLib.aspectNames; [
      bundle.cliEnv
      shell.zsh
      bundle.desktop
      server.files.sync.client
      desktop.compositors.niri
      desktop.compositors.umbriel
      dev.languages.nix
      dev.editors.emacs
      dev.editors.zed
      desktop.apps.term.kitty
      desktop.apps.browser.glide
      dev.languages.c
      dev.languages.python
      dev.languages.rust
      dev.languages.markdown
      dev.tools.build
      dev.tools.direnv
      dev.tools.ai.opencode
      dev.tools.ai.pi
    ];
    home = { pkgs, ... }: {
      packages = with pkgs; [
        btop
        croc
        trash-cli
        grim
        nom
        nvd
        nix-tree
        adw-gtk3
        nwg-look
        gnome-themes-extra
        file-roller
        claude-code
        ckb-next
        element-desktop
        jellyfin-mpv-shim
        vesktop
      ];
    };
  };
}
