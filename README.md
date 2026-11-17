# RPDots

Dotfiles for a [niri](https://github.com/YaLTeR/niri) desktop on Arch Linux and CachyOS. Colours are generated from the wallpaper with matugen; the bar, dashboard, launcher, settings, notifications, lock and login screens are built in [quickshell](https://quickshell.outfoxxed.me/).

## Components

| | |
|---|---|
| Compositor | niri |
| Shell | quickshell |
| Terminal | kitty |
| Notifications | quickshell (popups and a notification centre in the dashboard) |
| Lock screen | quickshell (swaylock-effects as a fallback) |
| Login screen | greetd with a quickshell greeter (optional) |
| Wallpaper | awww, mpvpaper for video |
| Theming | matugen |
| File managers | Thunar, yazi |
| Shell | zsh, oh-my-zsh, powerlevel10k |

## Installation

```bash
git clone https://github.com/roman-petruzela/RPDots ~/dotfiles
cd ~/dotfiles
./install.sh
```

Run the installer as a regular user. Choose *Install everything*: it asks all its questions up front, then runs unattended with a single sudo prompt. It performs a full system upgrade, installs the packages (AUR via paru, installed if missing), deploys the configuration to `$HOME` and backs up any file it replaces to `~/.cache/niri-rice/deploy-backup/`.

`./install.sh update` pulls the repo and merges new configs without touching your edits.

Log in with `niri-session` or through a display manager. The theme is generated on first login from the first image in `~/Pictures`, or from a default gradient.

### Optional system components

Offered by the installer (each can be declined):

- **Password once per update**: polkit rule so `pkexec pacman` (Settings → Updates) asks once per run, not once per package. The authorization lasts 5 minutes, so a long AUR build can trigger one more prompt.
- **Power profiles** (`rp-power`): CPU, GPU and animation profiles, switched automatically on AC plug/unplug.
- **Login screen** (`rp-greeter`): replaces the current display manager with greetd. Revert with `~/.local/share/rp-greeter/install.sh --revert`.
- **LightDM theme** (`rp-lightdm-sync`): offered when LightDM is installed.

## Key bindings

| | |
|---|---|
| `Mod+T` | Terminal |
| `Mod+D` | Launcher |
| `Mod+S` | Settings |
| `Mod+Shift+D` | Dashboard |
| `Mod+Shift+W` | Wallpaper and theme |
| `Mod+Shift+E` | Session menu |
| `Mod+Ctrl+V` | Clipboard history |
| `Mod+E` | File manager |
| `Mod+Q` | Close window |
| `Mod+Shift+Q` | Force quit the focused app |
| `Alt+Tab` | Window switcher |
| `Mod+Tab` | Workspace switcher |
| `Mod+O` | Overview |
| `Mod+Shift+O` | Audio output |
| `Mod+Shift+S` | Screenshot |
| `Super+Alt+L` | Lock |

## Structure

```
.config/
  niri/            compositor configuration
  quickshell/      bar, dashboard, launcher, settings, popups
  matugen/         colour templates
  systemd/user/    background services
.local/bin/        rp-* command-line backends and theming scripts
.local/share/      GTK theme and optional system components
install.sh
```

The Settings window is a front end for the `rp-*` tools in `.local/bin/`, which write the generated configuration (`settings.kdl`, `displays.kdl` and others). `rp-audio` is also available as a [standalone project](https://github.com/roman-petruzela/rp-audio).
