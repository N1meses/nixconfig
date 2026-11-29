<!-- GENERATED FILE - DO NOT EDIT.
     Source of truth is `aspects`.
     Regenerate with:  nix build --file . packages.docs && cp result/*.md aspects/
     `checks.docs` fails if this file drifts from the config. -->

# Module Library

136 aspects.

An aspect declares any subset of the layer slots `nixos`, `finix`, `home`, plus an
optional `includes` list. A host names it once; the builder routes it to whichever
slots it defines. An aspect with no slots at all is an aggregator - it exists only
to pull in the names it includes.

| Aspect | Layers | Description | Includes |
|--------|--------|-------------|----------|
| `bundle.apps` | *aggregator* | Everyday graphical apps: file manager, browser, GTK theming, nh and fastfetch. | `desktop.apps.yazi` `desktop.apps.browser.glide` `desktop.apps.gtk` `desktop.apps.nh` `desktop.apps.fastfetch` |
| `bundle.base` | *aggregator* | Baseline every host gets: nix settings, locale, user accounts and tailscale. | `core.core` `core.local` `core.users` `server.network.tailscale` |
| `bundle.cliEnv` | *aggregator* | Interactive shell environment: shell, file manager, editor, CLI tools and git. | `core.core` `bundle.shell` `desktop.apps.yazi` `dev.tools.cli` `dev.tools.git` |
| `bundle.desktop` | *aggregator* | Graphical desktop bundle: session services, apps and the noctalia shell. | `bundle.services` `bundle.apps` `desktop.apps.yaziFilechooser` `desktop.noctalia` |
| `bundle.services` | *aggregator* | Desktop plumbing every graphical session needs: graphics, fonts, portals, audio, bluetooth and user services. | `desktop.services.graphics` `desktop.services.fonts` `desktop.services.portals` `desktop.services.audio` `desktop.services.bluetooth` `desktop.services.userServices` |
| `bundle.shell` | *aggregator* | Shell stack: zsh, fzf/zoxide tooling, the starship prompt and ssh client config. | `shell.shellTools` `shell.starship` `shell.ssh` |
| `core.core` | nixos+finix | Core system settings: nix daemon config, boot defaults and the baseline package set. | - |
| `core.finitV5` | finix | Pins finit to v5 with a matching libconfuse build. | - |
| `core.local` | nixos+finix | Locale, timezone, console keymap and i18n settings. | - |
| `core.overlays` | *aggregator* | Fleet-wide nixpkgs overlays (pinned CachyOS kernel). | - |
| `core.persistence` | finix | Declarative /persist bind-mount handling for impermanent finix roots. | - |
| `core.sops` | nixos | sops-nix secret decryption, keyed on an age keyfile at /root/.config/sops/age/keys.txt. | - |
| `core.users` | nixos+finix | Materialises user nodes into real accounts on whichever layer the host builds in. | - |
| `desktop.apps.browser.brave` | home | The Brave browser. | `desktop.compositors.compositors` |
| `desktop.apps.browser.glide` | home | The Glide browser: Firefox-based, keyboard-driven, configured from a single glide.ts. | `desktop.compositors.compositors` |
| `desktop.apps.fastfetch` | home | fastfetch system summary, configured for this fleet. | - |
| `desktop.apps.fuzzel` | home | The fuzzel application launcher, themed. | `desktop.compositors.compositors` |
| `desktop.apps.gtk` | home | GTK theme, cursor and icon settings. | - |
| `desktop.apps.nh` | nixos+finix | nh, the nix helper CLI for rebuilds and garbage collection. | - |
| `desktop.apps.term.foot` | home | The foot terminal emulator. | `desktop.compositors.compositors` |
| `desktop.apps.term.ghostty` | home | The ghostty terminal emulator. | `desktop.compositors.compositors` |
| `desktop.apps.term.kitty` | home | The kitty terminal emulator. | `desktop.compositors.compositors` |
| `desktop.apps.yazi` | home | The yazi terminal file manager. | - |
| `desktop.apps.yaziFilechooser` | home | yazi wired up as the xdg-desktop-portal file chooser, via termfilechooser. | `desktop.apps.yazi` `desktop.compositors.compositors` `desktop.services.portals` |
| `desktop.compositors.compositors` | home | Shared option surface every compositor implements: keybinds, monitors, autostart, terminal and launcher. | - |
| `desktop.compositors.halley` | finix+home | The halley Wayland compositor. | `desktop.compositors.compositors` `desktop.services.portals` |
| `desktop.compositors.hyprland` | nixos+home | The Hyprland Wayland compositor. | `desktop.compositors.compositors` `desktop.services.portals` |
| `desktop.compositors.mango` | nixos+home | The mango Wayland compositor. | `desktop.compositors.compositors` `desktop.services.portals` |
| `desktop.compositors.niri` | nixos+finix+home | The niri scrolling Wayland compositor, with keybinds and portal wiring. | `desktop.compositors.compositors` `desktop.services.portals` |
| `desktop.compositors.umbriel` | nixos+finix+home | The umbriel scrolling Wayland compositor (wlroots + SceneFX), with keybinds and portal wiring. | `desktop.compositors.compositors` `desktop.services.portals` |
| `desktop.noctalia` | home | The noctalia desktop shell (bar, launcher, control centre). | `desktop.compositors.compositors` |
| `desktop.noctaliaSettings` | home | Declarative noctalia settings, generated per host. | - |
| `desktop.services.audio` | nixos+finix | PipeWire audio with ALSA and 32-bit support. | - |
| `desktop.services.bluetooth` | nixos+finix | Bluetooth stack, powered on at boot. | - |
| `desktop.services.fonts` | nixos+finix | System font packages and fontconfig. | - |
| `desktop.services.graphics` | nixos+finix | GPU drivers and the X server fallback. | - |
| `desktop.services.greetd` | nixos+finix | greetd display manager with the tuigreet frontend. | - |
| `desktop.services.ly` | nixos+finix | ly display manager. | - |
| `desktop.services.mako` | home | mako notification daemon, themed. | `desktop.compositors.compositors` |
| `desktop.services.music` | home | MPD music daemon, in the user session, playing through PipeWire. | `desktop.compositors.compositors` |
| `desktop.services.portals` | nixos+finix+home | xdg-desktop-portal backends and per-compositor backend routing. | - |
| `desktop.services.userServices` | home | Per-user session services: automounting and notifications. | - |
| `desktop.tools.screenshot` | home | Screenshot and screen-recording tools. | - |
| `desktop.tools.wallpaper` | home | Wallpaper daemon and the wallpaper source directory. | `desktop.compositors.compositors` |
| `dev.editors.emacs` | home | GNU Emacs with packages and init baked into one wrapped package. | - |
| `dev.editors.gram` | home | gram editor a llm free zed fork | - |
| `dev.editors.helix` | home | The Helix editor, with theme and language-server registry. | - |
| `dev.editors.zed` | home | The Zed editor, set as $VISUAL, themed with nox-default. | - |
| `dev.languages.bash` | home | Bash toolchain and Helix language-server wiring. | - |
| `dev.languages.c` | home | C/C++ toolchain and clangd wiring. | - |
| `dev.languages.css` | home | CSS toolchain and language-server wiring. | - |
| `dev.languages.go` | home | Go toolchain and gopls wiring. | - |
| `dev.languages.html` | home | HTML toolchain and language-server wiring. | - |
| `dev.languages.java` | home | Java toolchain and jdtls wiring. | - |
| `dev.languages.javascript` | home | JavaScript/TypeScript toolchain and language-server wiring. | - |
| `dev.languages.json` | home | JSON toolchain and language-server wiring. | - |
| `dev.languages.lua` | home | Lua toolchain and lua-language-server wiring. | - |
| `dev.languages.markdown` | home | Markdown toolchain and marksman wiring. | - |
| `dev.languages.nix` | home | Nix toolchain, nixd language server and nixfmt formatting. | - |
| `dev.languages.puml` | home | PlantUML tooling. | - |
| `dev.languages.python` | home | Python toolchain and pyright wiring. | - |
| `dev.languages.rust` | home | Rust toolchain and rust-analyzer wiring. | - |
| `dev.languages.yaml` | home | YAML toolchain and language-server wiring. | - |
| `dev.languages.zig` | home | Zig toolchain and zls wiring. | - |
| `dev.tools.ai.opencode` | *aggregator* | opencode agent on llama-swap (prometheus), with SearXNG/fetch/markitdown/nixos/context7 MCP and a read-only research agent. | - |
| `dev.tools.ai.pi` | home | pi coding agent (~1.6k-token prompt vs opencode's ~15k) on llama-swap, confined by bubblewrap to the current project. | - |
| `dev.tools.build` | home | Build tooling (compilers, make, and friends). | - |
| `dev.tools.cli` | home | General CLI utilities. | - |
| `dev.tools.database` | home | Database client tooling. | - |
| `dev.tools.direnv` | home | direnv with zsh integration. | - |
| `dev.tools.git` | home | git with delta paging and the shared commit identity. | - |
| `dev.tools.network` | home | Network diagnostic tooling. | - |
| `dev.tools.nixIndex` | nixos | nix-index and command-not-found lookup. | - |
| `dev.tools.security` | home | Security and secret-handling tooling. | - |
| `finix.coreutils.busybox` | finix | Test Matrix: Selects busybox as the system coreutils provider. | - |
| `finix.coreutils.gnu` | finix | Test Matrix: Selects GNU coreutils as the system coreutils provider. | - |
| `finix.coreutils.uutils` | finix | Test Matrix: Selects Rust uutils as the system coreutils provider. | - |
| `finix.deviceManagers.gardendevd` | finix | Test Matrix: Selects gardendevd as the device manager. | - |
| `finix.deviceManagers.mdevd` | finix | Test Matrix: Selects mdevd as the device manager. | - |
| `finix.deviceManagers.udev` | finix | Test Matrix: Selects udev as the device manager. | - |
| `finix.doas` | finix | doas privilege escalation for the wheel group. | - |
| `finix.docker` | finix | Docker daemon with syslog wiring. | - |
| `finix.network.dhcpcd` | finix | Test Matrix: Selects dhcpcd as the network stack. | - |
| `finix.network.iwd` | finix | Test Matrix: Selects iwd as the network stack. | - |
| `finix.network.networkmanager` | finix | Test Matrix: Selects NetworkManager as the network stack. | - |
| `finix.seat.elogind` | finix | Test Matrix: Selects elogind as the seat/session manager. | - |
| `finix.seat.seatd` | finix | Test Matrix: Selects seatd as the seat/session manager. | - |
| `finix.seat.sessiond` | finix | - | - |
| `finix.session` | finix | finix session wiring: dbus, XDG icon caches, runlevel and PATH linking. | - |
| `finix.watt` | finix | - | - |
| `finix.zfs` | finix | ZFS filesystem support in initrd and the running system. | - |
| `profile.gaming` | nixos | Gaming stack: Steam, gamemode and the kernel/sysctl tuning they want. | - |
| `profile.laptop` | nixos+finix | Laptop power management, lid handling and backlight control. | `finix.watt` |
| `profile.mkVM` | nixos+finix | Turns a host into a bootable QEMU VM for testing. | - |
| `profile.osint` | home | Self-audit OSINT toolkit: what a stranger can turn up about you from a name, handle or address. | - |
| `profile.performance` | nixos | Performance tuning: zram, sysctls and nix daemon scheduling. | - |
| `profile.rescue` | nixos | Recovery toolkit: filesystem support and repair utilities for a broken boot. | - |
| `profile.virtualisation` | nixos+finix | Virtualisation host support: libvirtd + virt-manager on nixos; incus plus per-user session libvirt (qemu:///session, no daemon) on finix. | - |
| `server.ai.llamaSwap` | nixos | llama.cpp on CUDA behind llama-swap, models pinned in _models.nix, reachable over tailscale. | - |
| `server.ai.searxng` | nixos | SearXNG meta-search on the tailnet, with the JSON API that LLM search tools use. | - |
| `server.backup.restic` | nixos | Nightly restic backups with retention pruning. | `core.sops` |
| `server.base.core` | nixos | Server baseline: fail2ban, trimmed documentation and headless defaults. | - |
| `server.base.lanAccess` | nixos | Direct LAN HTTPS to nginx vhosts via a wildcard ACME cert (DNS-01, Cloudflare); pair with split-horizon DNS. | `server.base.nginx` `core.sops` |
| `server.base.nginx` | nixos | nginx reverse proxy with ACME-backed TLS. | - |
| `server.base.sshd` | nixos+finix | OpenSSH server, key-only and restricted to declared users. | - |
| `server.chat.matrix` | nixos | Matrix homeserver. | `server.base.nginx` `server.backup.restic` `core.sops` |
| `server.chat.sable` | nixos | Sable web client. | `server.base.nginx` |
| `server.files.collabora` | nixos | Collabora Online, the WOPI document server OpenCloud edits through. | `server.base.nginx` |
| `server.files.croc` | nixos | croc file-transfer relay on the tailnet. | - |
| `server.files.openCloud` | nixos | openCloud aspect with collabora integration | `server.base.nginx` `server.backup.restic` `server.mail.relay` `core.sops` |
| `server.files.sync.client` | home | Continuous two-way Unison sync of the working set with the atlas hub. | `desktop.compositors.compositors` `shell.ssh` |
| `server.files.sync.host` | nixos | Unison sync hub: a forced-command `sync` user owning the shared working set. | `server.base.sshd` `server.backup.restic` |
| `server.git.binaryCache` | nixos | harmonia binary cache with harmonia-gc, published on the tailnet. | `core.sops` |
| `server.git.forgejo` | nixos | Forgejo git forge with LFS and Actions. | `server.base.nginx` `server.backup.restic` `server.mail.relay` |
| `server.git.forgejoRunner` | nixos | Forgejo Actions runner registered against atlas. | `core.sops` |
| `server.git.knot` | nixos | Tangled knot (atproto git hosting). | `server.base.nginx` `server.backup.restic` `core.sops` |
| `server.git.spindle` | nixos | Tangled spindle (CI runner, microVM engine). | `server.base.nginx` `server.backup.restic` `server.git.knot` `core.sops` |
| `server.identity.pds` | nixos | Tranquil atproto PDS with authentik SSO. | `server.base.nginx` `server.backup.restic` `server.mail.relay` `core.sops` |
| `server.identity.sso` | nixos | Authentik identity provider. | `server.base.nginx` `server.backup.restic` `server.mail.relay` `core.sops` |
| `server.identity.vaultwarden` | nixos | Vaultwarden password manager. | `server.base.nginx` `server.backup.restic` `server.mail.relay` `core.sops` |
| `server.mail.alerts` | nixos | Mail alerts through the relay: ZFS events, SMART failures and failed units. | `server.mail.relay` |
| `server.mail.relay` | nixos | Send-only postfix on loopback, relaying to an authenticated smarthost. | `core.sops` |
| `server.media.bookorbit` | nixos | BookOrbit library and reader (ebooks, comics, audiobooks) with Kobo/KOReader sync. | `server.base.nginx` `server.backup.restic` `core.sops` |
| `server.media.jellyfin` | nixos | Jellyfin media server, proxied and backed up. | `server.base.nginx` `server.backup.restic` |
| `server.media.nixarr` | nixos | The *arr media automation stack. | `server.backup.restic` `core.sops` |
| `server.monitoring.core` | nixos | VictoriaMetrics + Grafana (tailscale-only) with provisioned dashboards, vmalert + Alertmanager mailing through the relay. | `core.sops` `server.mail.alerts` |
| `server.monitoring.exporters` | nixos | Prometheus exporters (node, systemd, opt-in smartctl, kea when DHCP runs), reachable over tailscale. | - |
| `server.network.blocky` | nixos | blocky DNS: blocklists, split-horizon for lanAccess vhosts, device names, Prometheus metrics. | - |
| `server.network.cloudflared` | nixos | Cloudflare tunnel exposing declared nginx vhosts publicly. | `server.base.nginx` `core.sops` |
| `server.network.router` | nixos | Home router: networkd WAN/LAN, nftables firewall with forward filtering, NAT, kea DHCP. | - |
| `server.network.tailscale` | nixos+finix | Tailscale mesh VPN, trusted in the firewall. | - |
| `shell.nushell` | nixos+finix+home | Nushell as the interactive shell behind a bash login (or alongside zsh), with inshellah completions. | - |
| `shell.shellTools` | home | fzf and zoxide, integrated into zsh. | - |
| `shell.ssh` | home | ssh client config and per-host match blocks. | - |
| `shell.starship` | home | The starship prompt, themed. | - |
| `shell.zsh` | nixos+finix+home | zsh as the login shell, with completions, fzf-tab and atuin history. | - |
