#!/usr/bin/env bash
set -euo pipefail

if [[ -t 1 ]]; then
    BOLD=$'\e[1m' DIM=$'\e[2m' RED=$'\e[31m' GRN=$'\e[32m' YLW=$'\e[33m' CYN=$'\e[36m' RST=$'\e[0m'
else
    BOLD="" DIM="" RED="" GRN="" YLW="" CYN="" RST=""
fi
STEP_N=0 STEP_T=0
step() {
    local n=""
    if (( STEP_T )); then STEP_N=$((STEP_N + 1)); n="[$STEP_N/$STEP_T] "; fi
    printf '\n%s==> %s%s%s\n' "$BOLD$CYN" "$n" "$*" "$RST"
}
info() { printf '  %s•%s %s\n' "$DIM" "$RST" "$*"; }
good() { printf '  %s✓%s %s\n' "$GRN" "$RST" "$*"; }
warn() { printf '  %s!%s %s\n' "$YLW" "$RST" "$*" >&2; }
die() { printf '%serror:%s %s\n' "$RED" "$RST" "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "run as a regular user; the installer calls sudo itself"

# Empty when piped from curl; bootstrap() then clones the repo.
DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]:-.}")" && pwd)"
[[ -n "${BASH_SOURCE[0]:-}" && -f "$DOTFILES/.config/quickshell/shell.qml" ]] || DOTFILES=""
REPO_URL="${RPDOTS_REPO:-https://github.com/roman-petruzela/RPDots.git}"
STATE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/niri-rice"

PKGS=(
    niri
    xwayland-satellite
    quickshell
    qt6-multimedia
    kitty
    fuzzel
    swaylock-effects
    swayidle
    kanshi

    awww
    mpvpaper
    mpv
    matugen
    imagemagick
    librsvg
    ffmpeg
    python
    python-gobject
    bluez
    bluez-utils

    jq
    socat
    wl-clipboard
    cliphist
    grim
    libnotify
    zenity
    playerctl
    brightnessctl
    ddcutil
    wireplumber
    pipewire-audio
    sound-theme-freedesktop
    libpulse
    networkmanager
    rsync
    git

    zsh
    oh-my-zsh-git
    zsh-theme-powerlevel10k
    zsh-autosuggestions
    zsh-syntax-highlighting
    fzf
    eza
    zoxide
    cava
    yazi

    ttf-jetbrains-mono-nerd
    ttf-nunito
    bibata-cursor-theme-bin
    papirus-icon-theme
    qt6ct

    thunar
    thunar-archive-plugin
    thunar-volman
    xfce4-settings
    gvfs
    udisks2
    tumbler
    ffmpegthumbnailer
    poppler-glib
    libgsf
)

EXTRAS=(
    tesseract
    tesseract-data-ces
    tesseract-data-eng
    gamemode
    qt5ct
    gvfs-smb
    gvfs-afc
    atuin
    fnm
    neovim
    slurp
    btop
    fastfetch
    wlsunset
    iw
    smartmontools
)

NOT_DEPLOYED=(.gitignore .stow-local-ignore README.md install.sh CLAUDE.md .gitconfig
    .githooks .github .qmllint.ini .local/bin/theme-modules/.shellcheckrc tests LICENSE)

need_sudo() {
    [[ -n "${SUDO_KEEPALIVE:-}" ]] && return 0
    info "Root access is needed; enter your password once, it is kept for the whole run"
    sudo -v || die "sudo authentication failed"
    while kill -0 $$ 2>/dev/null; do sudo -n -v 2>/dev/null || true; sleep 50; done &
    SUDO_KEEPALIVE=$!
    trap 'kill "$SUDO_KEEPALIVE" 2>/dev/null' EXIT
}

ASSUME_YES=0
ask() {
    local def="${2:-n}" hint="y/N" reply
    [[ $def == y ]] && hint="Y/n"
    if [[ $ASSUME_YES == 1 ]]; then printf '  %s?%s %s [%s] y\n' "$BOLD" "$RST" "$1" "$hint"; return 0; fi
    read -r -p "  ${BOLD}?${RST} $1 [$hint] " reply || reply=""
    case "$reply" in
        [yYaA]*) return 0 ;;
        "") [[ $def == y ]] ;;
        *) return 1 ;;
    esac
}

in_session() {
    [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v niri >/dev/null && niri msg version >/dev/null 2>&1
}

WANT_EXTRAS=0 SYS_ZSH=0 SYS_POLKIT=0 SYS_NETWAIT=0 SYS_POWER=0 SYS_NVFP=0 SYS_LIGHTDM=0 SYS_GREETER=0
RULE_MARK="$STATE_DIR/polkit-rule"

banner() {
    printf '%s' "$BOLD$CYN"
    cat <<'EOF'

      .------------------------.
     /                          \
    |                    ##      |
    |                            |
    |    ##            ,#'       |
    |          #,___,#'          |
     \                          /
      '------------------------'
              R P D o t s
EOF
    printf '%s%s       niri + quickshell%s\n' "$RST" "$DIM" "$RST"
}

netwait_applies() {
    systemctl is-enabled NetworkManager &>/dev/null \
        && systemctl is-enabled systemd-networkd-wait-online &>/dev/null
}

nvfp_applies() { pacman -Qi nvidia-utils &>/dev/null && command -v flatpak >/dev/null; }

# Sets the SYS_* and WANT_EXTRAS choices for full, minimal or custom.
choose() {
    case "$1" in
        full)
            WANT_EXTRAS=1 SYS_ZSH=1 SYS_POLKIT=1 SYS_POWER=1 SYS_GREETER=1
            if netwait_applies; then SYS_NETWAIT=1; fi
            if nvfp_applies; then SYS_NVFP=1; fi
            ;;
        minimal) SYS_ZSH=1 ;;
        custom)
            step "Custom"
            if ask "Extra apps (btop, neovim, fastfetch, night light, OCR, Claude usage...)?" y; then WANT_EXTRAS=1; fi
            if ask "Make zsh your login shell?" y; then SYS_ZSH=1; fi
            if ask "Ask for the password once per system update, not once per package?" y; then SYS_POLKIT=1; fi
            if ask "Power profiles (CPU, GPU and animations, switched on AC plug)?" y; then SYS_POWER=1; fi
            if ask "RPRice login screen? It replaces your display manager with greetd"; then SYS_GREETER=1; fi
            if netwait_applies && ask "Disable systemd-networkd-wait-online? (can delay boot by 2 minutes)" y; then SYS_NETWAIT=1; fi
            if nvfp_applies && ask "Keep Flatpak NVIDIA extensions in sync with the driver?" y; then SYS_NVFP=1; fi
            if (( ! SYS_GREETER )) && pacman -Qi lightdm &>/dev/null \
                && ask "Apply the theme to the LightDM greeter?" y; then SYS_LIGHTDM=1; fi
            ;;
    esac
    return 0
}

choose_version() {
    local c
    printf '\n  %s1%s) Full      %severything: extra apps, login screen, power profiles%s\n' "$BOLD" "$RST" "$DIM" "$RST"
    printf '  %s2%s) Minimal   %sonly what the desktop needs%s\n' "$BOLD" "$RST" "$DIM" "$RST"
    printf '  %s3%s) Custom    %sdecide each part%s\n' "$BOLD" "$RST" "$DIM" "$RST"
    printf '  %sq%s) Quit\n\n' "$BOLD" "$RST"
    while true; do
        read -r -p "  Choose [1]: " c || exit 1
        case "${c:-1}" in
            1) VERSION=full; return ;;
            2) VERSION=minimal; return ;;
            3) VERSION=custom; return ;;
            q|Q) exit 0 ;;
            *) warn "Invalid choice" ;;
        esac
    done
}

show_plan() {
    local yn=(no yes)
    step "Summary"
    info "Packages:        desktop, extra apps: ${yn[WANT_EXTRAS]}"
    info "Configs:         copied to $HOME (replaced files are backed up)"
    info "zsh as shell:    ${yn[SYS_ZSH]}"
    info "Password once:   ${yn[SYS_POLKIT]}"
    info "Power profiles:  ${yn[SYS_POWER]}"
    info "Login screen:    ${yn[SYS_GREETER]}"
    (( SYS_GREETER )) && info "  greetd replaces your display manager; revert: sudo ~/.local/share/rp-greeter/install.sh --revert"
    (( SYS_NETWAIT )) && info "Disable networkd-wait-online: yes"
    (( SYS_NVFP )) && info "Flatpak NVIDIA sync: yes"
    (( SYS_LIGHTDM )) && info "LightDM theme:   yes"
    echo
    return 0
}

install_packages() {
    step "Installing packages"
    local list=("${PKGS[@]}")
    [[ $WANT_EXTRAS == 1 ]] && list+=("${EXTRAS[@]}")
    sudo pacman -Sy
    local pkg repo=() aur=()
    for pkg in "${list[@]}"; do
        pacman -Qi "$pkg" &>/dev/null && continue
        if pacman -Si "$pkg" &>/dev/null; then repo+=("$pkg"); else aur+=("$pkg"); fi
    done

    if [[ ${#repo[@]} -gt 0 ]]; then
        info "Repositories (with full system upgrade): ${repo[*]}"
        sudo pacman -Su --needed --noconfirm "${repo[@]}"
    fi
    if [[ ${#aur[@]} -gt 0 ]]; then
        paru_works || install_paru
        if paru_works; then
            info "AUR: ${aur[*]}"
            paru -S --needed --noconfirm --skipreview "${aur[@]}" \
                || warn "some AUR packages failed to install: ${aur[*]}"
        else
            warn "paru unavailable, skipping AUR packages: ${aur[*]}"
        fi
    fi
    [[ ${#repo[@]} -eq 0 && ${#aur[@]} -eq 0 ]] && info "All packages already installed"
    install_rp_audio
    if [[ $WANT_EXTRAS == 1 ]]; then install_tokenusage; fi
    if [[ $SYS_ZSH == 1 ]]; then set_shell; fi
    return 0
}

install_tokenusage() {
    pacman -Qq tokenusage &>/dev/null && return 0
    info "Building tokenusage"
    local tmp; tmp="$(mktemp -d)"
    git clone -q --depth 1 https://github.com/roman-petruzela/tokenusage.git "$tmp/tokenusage" \
        && (cd "$tmp/tokenusage/packaging/aur" && makepkg -si --noconfirm) \
        && systemctl --user enable tokenusage-refresh.timer 2>/dev/null \
        || warn "tokenusage installation failed"
    rm -rf "$tmp"
}

install_rp_audio() {
    pacman -Qq rp-audio-git &>/dev/null && return 0
    info "Building rp-audio"
    local tmp; tmp="$(mktemp -d)"
    git clone -q --depth 1 https://github.com/roman-petruzela/rp-audio.git "$tmp/rp-audio" \
        && (cd "$tmp/rp-audio" && makepkg -si --noconfirm) \
        && systemctl --user enable rp-audio.service 2>/dev/null \
        || warn "rp-audio installation failed"
    rm -rf "$tmp"
}

set_shell() {
    local me; me="$(id -un)"
    [[ "$(getent passwd "$me" | cut -d: -f7)" == */zsh ]] || sudo chsh -s /usr/bin/zsh "$me"
}

paru_works() { paru --version &>/dev/null; }

install_paru() {
    info "Installing paru"
    sudo pacman -S --needed --noconfirm base-devel git
    local tmp pkg; tmp="$(mktemp -d)"
    for pkg in paru-bin paru; do
        if [[ $pkg == paru ]]; then
            info "paru-bin doesn't run against this pacman, building paru from source"
            sudo pacman -Rns --noconfirm paru-bin paru-bin-debug &>/dev/null || true
        fi
        git clone -q --depth 1 "https://aur.archlinux.org/$pkg.git" "$tmp/$pkg" \
            && (cd "$tmp/$pkg" && makepkg -si --noconfirm) && paru_works && break
    done
    rm -rf "$tmp"
    paru_works || warn "paru installation failed"
}

repo_files() {
    local skip f
    {
        if git -C "$DOTFILES" rev-parse --is-inside-work-tree &>/dev/null; then
            git -C "$DOTFILES" ls-files --cached --others --exclude-standard
        else
            (cd "$DOTFILES" && find . -type f -not -path './.git/*' | sed 's|^\./||')
        fi
    } | while IFS= read -r f; do
        for skip in "${NOT_DEPLOYED[@]}"; do [[ "$f" == "$skip" || "$f" == "$skip"/* ]] && continue 2; done
        [[ -f "$DOTFILES/$f" ]] && printf '%s\n' "$f"
    done
}

remember_dotfiles() {
    mkdir -p "$HOME/.config/niri-rice" "$STATE_DIR"
    printf '%s\n' "$DOTFILES" >"$HOME/.config/niri-rice/dotfiles-path"
    git -C "$DOTFILES" rev-parse HEAD >"$STATE_DIR/deployed-commit" 2>/dev/null || true
}

# Remove deployed files the repo no longer ships (waybar, eww, renamed scripts...).
# A file is only removed when it is byte-identical to some version git history has seen,
# so anything the user edited stays.
prune_obsolete() {
    local dry="${1:-0}" backup="${2:-}" f c h skip pruned=0
    git -C "$DOTFILES" rev-parse --is-inside-work-tree &>/dev/null || return 0
    local current; current="$(mktemp)"
    repo_files | sort >"$current"
    while IFS= read -r f; do
        [[ -z "$f" || ! -f "$HOME/$f" || -L "$HOME/$f" ]] && continue
        grep -qxF -- "$f" "$current" && continue
        for skip in "${NOT_DEPLOYED[@]}"; do [[ "$f" == "$skip" || "$f" == "$skip"/* ]] && continue 2; done
        h="$(git hash-object "$HOME/$f")"; c=""
        while IFS= read -r c; do
            [[ "$(git -C "$DOTFILES" rev-parse -q --verify "$c:$f" 2>/dev/null)" == "$h" ]] && break
            c=""
        done < <(git -C "$DOTFILES" log --no-renames --format=%H -- "$f")
        [[ -n "$c" ]] || continue
        pruned=$((pruned + 1))
        if [[ "$dry" == 1 ]]; then echo "  obsolete $f"; continue; fi
        [[ "$f" == .config/systemd/user/* ]] && { systemctl --user disable --now "${f##*/}" >/dev/null 2>&1 || true; }
        [[ "$f" == *waybar* ]] && { systemctl --user disable --now waybar.service >/dev/null 2>&1 || true; pkill -x waybar 2>/dev/null || true; }
        mkdir -p "$backup/$(dirname "$f")"
        mv "$HOME/$f" "$backup/$f"
        echo "  removed  $f"
    done < <(git -C "$DOTFILES" log --no-renames --diff-filter=D --name-only --format= | sort -u)
    rm -f "$current"
    [[ "$dry" == 1 || $pruned -eq 0 ]] || info "$pruned obsolete files moved to $backup"
    return 0
}

copy_configs() {
    local dry="${1:-0}" f src dst backup="" changed=0 new=0
    [[ "$dry" == 1 ]] || backup="$STATE_DIR/deploy-backup/$(date +%Y%m%d-%H%M%S)"
    if [[ "$dry" == 1 ]]; then step "Comparing repo with $HOME"; else step "Deploying configs to $HOME"; fi

    while IFS= read -r f; do
        src="$DOTFILES/$f"
        dst="$HOME/$f"
        if [[ -L "$dst" ]]; then
            [[ "$(readlink -f "$dst")" == "$(readlink -f "$src")" ]] && continue
        elif [[ -f "$dst" ]]; then
            cmp -s "$src" "$dst" && continue
            changed=$((changed + 1))
            [[ "$dry" == 1 ]] && echo "  changed  $f"
        else
            new=$((new + 1))
            [[ "$dry" == 1 ]] && echo "  new      $f"
        fi
        [[ "$dry" == 1 ]] && continue

        if [[ -e "$dst" || -L "$dst" ]]; then
            mkdir -p "$backup/$(dirname "$f")"
            cp -P "$dst" "$backup/$f"
            rm -f "$dst"
        fi
        mkdir -p "$(dirname "$dst")"
        cp -p "$src" "$dst"
    done < <(repo_files)

    info "$new new, $changed updated"
    [[ "$dry" != 1 && $changed -gt 0 ]] && info "Replaced files backed up to $backup"
    prune_obsolete "$dry" "${backup:-$STATE_DIR/deploy-backup/$(date +%Y%m%d-%H%M%S)}"
    if [[ "$dry" != 1 && $changed -eq 0 && -n "$backup" ]]; then rmdir -p "$backup" 2>/dev/null || true; fi
    if [[ "$dry" != 1 ]] && command -v niri >/dev/null; then
        niri validate -c "$HOME/.config/niri/config.kdl" >/dev/null 2>&1 \
            || warn "niri config validation failed"
    fi
}

refresh_system() {
    local name src dst
    for name in rp-power rp-lightdm-sync; do
        src="$HOME/.local/share/$name/$name-apply"
        dst="/usr/local/bin/$name-apply"
        [[ -f "$dst" && -f "$src" ]] || continue
        cmp -s "$src" "$dst" && continue
        info "Updating $dst"
        sudo install -Dm755 "$src" "$dst" || warn "failed to update $dst"
    done
    if [[ -d /usr/share/rp-greeter ]] && command -v rp-lightdm-sync-apply >/dev/null; then
        sudo -n rp-lightdm-sync-apply || warn "login screen sync failed"
    fi
    return 0
}

enable_units() {
    local f units=()
    for f in "$HOME"/.config/systemd/user/niri-rice-*; do
        [[ -f "$f" ]] && grep -q '^\[Install\]' "$f" && units+=("${f##*/}")
    done
    command -v cliphist >/dev/null && units+=(cliphist.service)
    systemctl --user daemon-reload 2>/dev/null || return 0
    systemctl --user disable niri-rice-theme.service >/dev/null 2>&1 || true
    systemctl --user enable "${units[@]}" >/dev/null 2>&1 || warn "failed to enable user units"
    in_session && systemctl --user start cliphist.service >/dev/null 2>&1
    return 0
}

post_deploy() {
    step "Configuring session"
    enable_units
    refresh_system

    command -v ya >/dev/null && ya pkg install >/dev/null 2>&1 || true

    if ! in_session; then
        info "The theme is generated on the first login to niri"
        return 0
    fi

    if [[ ! -f "$HOME/.config/quickshell/Colors.js" ]]; then
        info "Generating theme"
        "$HOME/.local/bin/apply-wallpaper-theme.sh" >/dev/null 2>&1 || warn "theme generation failed"
    fi

    systemctl --user try-restart niri-rice-quickshell.service rp-audio.service \
        2>/dev/null || true
}

install_polkit_rule() {
    local src="$DOTFILES/.local/share/rp-sys/49-rp-pacman.rules" sum
    sum="$(sha256sum "$src" | cut -d' ' -f1)"
    [[ "$(cat "$RULE_MARK" 2>/dev/null)" == "$sum" ]] && return 0
    need_sudo
    if sudo install -Dm644 "$src" /etc/polkit-1/rules.d/49-rp-pacman.rules; then
        mkdir -p "$STATE_DIR"; echo "$sum" >"$RULE_MARK"
        good "polkit rule installed: one password per update"
    else
        warn "polkit rule installation failed"
    fi
}

run_system() {
    local share="$HOME/.local/share"
    if [[ $SYS_POLKIT == 1 ]]; then
        install_polkit_rule
    else
        mkdir -p "$STATE_DIR"; echo skip >"$RULE_MARK"
    fi
    if [[ $SYS_NETWAIT == 1 ]]; then sudo systemctl disable systemd-networkd-wait-online.service; fi
    if [[ $SYS_POWER == 1 ]]; then
        sudo "$share/rp-power/install.sh" || warn "rp-power installation failed"
    fi
    if [[ $SYS_NVFP == 1 ]]; then
        sudo "$share/rp-nvidia-flatpak/install.sh" || warn "Flatpak NVIDIA sync installation failed"
    fi
    if [[ $SYS_LIGHTDM == 1 ]]; then
        sudo "$share/rp-lightdm-sync/install.sh" && sudo rp-lightdm-sync-apply \
            || warn "LightDM theming failed"
    fi
    if [[ $SYS_GREETER == 1 ]]; then
        sudo "$share/rp-greeter/install.sh" || warn "login screen installation failed, the current display manager stays"
    fi
    return 0
}

finish() {
    step "Done"
    in_session || info "Log in with niri-session or through a display manager; the theme is generated on first login"
    return 0
}

run_install() {
    banner
    local version="${1:-}"
    if [[ -z "$version" ]]; then choose_version; version=$VERSION; fi
    choose "$version"
    show_plan
    ask "Start the installation?" y || exit 0
    STEP_T=4
    need_sudo
    install_packages
    copy_configs; remember_dotfiles
    post_deploy
    step "Applying system integration"; run_system
    STEP_T=0
    finish
}

bootstrap() {
    command -v pacman >/dev/null || die "RPDots needs Arch Linux or a derivative (pacman not found)"
    local dir tty=0
    if { : </dev/tty; } 2>/dev/null; then tty=1; fi
    [[ $tty == 1 || " $* " == *" --yes "* ]] || die "no terminal to ask in; add: full --yes"
    dir="$(cat "$HOME/.config/niri-rice/dotfiles-path" 2>/dev/null || true)"
    [[ -n "$dir" && -f "$dir/.config/quickshell/shell.qml" ]] || dir="$HOME/dotfiles"
    if ! command -v git >/dev/null; then
        step "Installing git"
        sudo pacman -Sy --needed --noconfirm git </dev/null
    fi
    if [[ ! -e "$dir" ]]; then
        step "Downloading RPDots to $dir"
        # Full history (update and prune need it) without the README screenshots.
        git clone -q --filter=blob:none --no-checkout "$REPO_URL" "$dir"
        git -C "$dir" sparse-checkout set --no-cone '/*' '!/.github/assets/'
        git -C "$dir" checkout -q
    fi
    [[ -f "$dir/.config/quickshell/shell.qml" ]] \
        || die "$dir exists and is not RPDots; move it away and run again"
    if [[ $tty == 1 ]]; then exec "$dir/install.sh" "$@" </dev/tty; fi
    exec "$dir/install.sh" "$@"
}

pull_repo() {
    git -C "$DOTFILES" rev-parse --is-inside-work-tree &>/dev/null || { info "Not a git checkout, skipping pull"; return 0; }
    git -C "$DOTFILES" rev-parse --abbrev-ref '@{upstream}' &>/dev/null || { info "No upstream branch, skipping pull"; return 0; }
    step "Pulling $(git -C "$DOTFILES" rev-parse --abbrev-ref '@{upstream}')"
    [[ -t 0 ]] || export GIT_TERMINAL_PROMPT=0
    if ! git -C "$DOTFILES" pull --rebase --autostash --quiet; then
        die "git pull failed; resolve it in $DOTFILES and run ./install.sh update again"
        exit 1
    fi
}

UPDATED=()
merge_configs() {
    local base="$1" f src dst old tmp backup new=0 updated=0 merged=0 kept=0
    local -a conflicts=()
    backup="$STATE_DIR/deploy-backup/$(date +%Y%m%d-%H%M%S)"
    tmp="$(mktemp -d)"
    step "Updating configs in $HOME (base ${base:0:7})"

    while IFS= read -r f; do
        src="$DOTFILES/$f"
        dst="$HOME/$f"
        if [[ ! -e "$dst" && ! -L "$dst" ]]; then
            mkdir -p "$(dirname "$dst")"
            cp -p "$src" "$dst"
            UPDATED+=("$f"); new=$((new + 1))
            continue
        fi
        cmp -s "$src" "$dst" && continue
        old="$tmp/base"
        if ! git -C "$DOTFILES" show "$base:$f" >"$old" 2>/dev/null; then
            cp -p "$src" "$dst.new"; conflicts+=("$f"); continue
        fi
        cmp -s "$old" "$src" && { kept=$((kept + 1)); continue; }
        mkdir -p "$backup/$(dirname "$f")"
        cp -P "$dst" "$backup/$f"
        if cmp -s "$old" "$dst"; then
            cp -p "$src" "$dst"
            UPDATED+=("$f"); updated=$((updated + 1))
        elif cp "$dst" "$tmp/merged" && git merge-file -q "$tmp/merged" "$old" "$src" 2>/dev/null; then
            cat "$tmp/merged" >"$dst"
            UPDATED+=("$f"); merged=$((merged + 1))
        else
            cp -p "$src" "$dst.new"; conflicts+=("$f")
        fi
    done < <(repo_files)

    prune_obsolete 0 "$backup"

    rm -rf "$tmp"
    info "$new new, $updated updated, $merged merged with your changes, $kept kept as you changed them"
    [[ -d "$backup" ]] && info "Previous versions backed up to $backup"
    if [[ ${#conflicts[@]} -gt 0 ]]; then
        info "Your changes conflict with the update; the new version is next to yours as .new:"
        printf '      ~/%s.new\n' "${conflicts[@]}"
    fi
    return 0
}

update_packages() {
    local pkg missing=()
    for pkg in "${PKGS[@]}"; do
        pacman -T "$pkg" &>/dev/null || missing+=("$pkg")
    done
    [[ ${#missing[@]} -eq 0 ]] && return 0
    step "Installing new dependencies: ${missing[*]}"
    "$HOME/.local/bin/rp-sys" install "${missing[@]}" || warn "package installation failed"
}

update_units() {
    local f unit restart=()
    enable_units
    for unit in $(systemctl --user list-units --type=service --state=running --no-legend --plain 'niri-rice-*' | awk '{print $1}'); do
        [[ "$unit" == niri-rice-quickshell.service ]] && continue
        for f in "${UPDATED[@]}"; do
            if [[ "$f" == ".config/systemd/user/$unit" ]] \
                || systemctl --user cat "$unit" 2>/dev/null | grep "^ExecStart=.*${f##*/}" >/dev/null; then
                restart+=("$unit"); break
            fi
        done
    done
    if [[ ${#restart[@]} -gt 0 ]]; then
        systemctl --user try-restart "${restart[@]}" && info "Restarted ${restart[*]}"
    fi
    return 0
}

run_update() {
    local base
    base="$(cat "$STATE_DIR/deployed-commit" 2>/dev/null \
        || git -C "$DOTFILES" rev-parse -q --verify ORIG_HEAD 2>/dev/null || git -C "$DOTFILES" rev-parse HEAD)"
    if [[ "${1:-}" != --pulled ]]; then
        pull_repo
        exec "$DOTFILES/install.sh" update --pulled "$base"
    fi
    base="${2:-$base}"
    git -C "$DOTFILES" cat-file -e "$base^{commit}" 2>/dev/null || base="$(git -C "$DOTFILES" rev-parse HEAD)"
    merge_configs "$base"
    remember_dotfiles
    update_packages
    update_units
    refresh_system
    [[ "$(cat "$RULE_MARK" 2>/dev/null)" == skip ]] || install_polkit_rule
    if command -v niri >/dev/null && ! niri validate -c "$HOME/.config/niri/config.kdl" >/dev/null 2>&1; then
        warn "niri config validation failed"
    fi
    step "RPDots is up to date ($(git -C "$DOTFILES" log -1 --format='%h %s' 2>/dev/null))"
}

main() {
    [[ -n "$DOTFILES" ]] || bootstrap "$@"
    case "${1:-}" in
        update) shift; run_update "$@" ;;
        diff) copy_configs 1 ;;
        full|minimal|"")
            [[ "${2:-}" == --yes ]] && ASSUME_YES=1
            run_install "${1:-}" ;;
        *) echo "usage: ./install.sh [full|minimal] [--yes]" >&2; exit 2 ;;
    esac
}

main "$@"; exit
