{ pkgs, lib }:
{
  name,
  exe,
  args ? [ ],
  rw ? [ ],
  ro ? [ ],
  env ? { },
  packages ? [ ],
}:
pkgs.writeShellApplication {
  inherit name;
  # runtimeInputs prepend to PATH, and bwrap passes PATH on, so packages reach the agent.
  runtimeInputs =
    with pkgs;
    [
      bubblewrap
      git
      coreutils
    ]
    ++ packages;
  text = ''
    case "''${1:-}" in
      --version | -v | --help | -h) exec ${exe} "$@" ;;
    esac

    home=$(realpath "$HOME")
    proj=$(realpath "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")
    if [ "$proj" = "$home" ] || [ "$proj" = / ]; then
      echo "${name}: refusing to make $proj writable; cd into a project directory" >&2
      exit 1
    fi
    case "$home/" in
      "$proj"/*)
        echo "${name}: $proj contains your home; refusing" >&2
        exit 1
        ;;
    esac
    ${lib.concatMapStrings (p: ''mkdir -p "$home/${p}"'' + "\n") rw}
    extra=()
    if [ -n "''${AGENT_RO:-}" ]; then
      IFS=: read -ra ro_paths <<<"$AGENT_RO"
      for p in "''${ro_paths[@]}"; do
        [ -n "$p" ] || continue
        p="''${p/#\~/$home}"
        if ! rp=$(realpath -e "$p" 2>/dev/null); then
          echo "${name}: AGENT_RO path does not exist: $p" >&2
          exit 1
        fi
        deny=""
        [ "$rp" = "$home" ] || [ "$rp" = / ] && deny=1
        for d in .ssh .gnupg .config/sops .local/share/opencode .password-store; do
          case "$home/$d/" in "$rp"/*) deny=1 ;; esac
          case "$rp/" in "$home/$d"/*) deny=1 ;; esac
        done
        if [ -n "$deny" ]; then
          echo "${name}: refusing AGENT_RO path $rp (is or contains credentials, or is your whole home)" >&2
          exit 1
        fi
        extra+=(--ro-bind "$rp" "$rp")
      done
    fi
    exec bwrap \
      --unshare-all --share-net --die-with-parent \
      --ro-bind /nix /nix \
      --ro-bind /etc /etc \
      --ro-bind-try /usr /usr \
      --ro-bind-try /bin /bin \
      --proc /proc --dev /dev --tmpfs /tmp --tmpfs /run \
      --ro-bind-try /run/current-system /run/current-system \
      --tmpfs "$home" \
      ${lib.concatMapStrings (p: ''--bind "$home/${p}" "$home/${p}" '') rw} \
      ${
        lib.concatMapStrings (p: ''--ro-bind-try "$home/${p}" "$home/${p}" '') (
          ro
          ++ [
            ".gitconfig"
            ".config/git"
            "AGENTS.md"
            "agents"
          ]
        )
      } \
      "''${extra[@]}" \
      --bind "$proj" "$proj" \
      --chdir "$PWD" \
      --setenv HOME "$home" \
      ${lib.concatStrings (lib.mapAttrsToList (k: v: ''--setenv ${k} "${v}" '') env)} \
      --unsetenv SSH_AUTH_SOCK \
      --unsetenv DBUS_SESSION_BUS_ADDRESS \
      --unsetenv WAYLAND_DISPLAY \
      -- ${exe} ${lib.escapeShellArgs args} "$@"
  '';
}
