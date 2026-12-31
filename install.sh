#!/usr/bin/env bash
# Hyprland + Quickshell dotfiles installer for Arch Linux.
# Usage: ./install.sh [--yes] [--no-reboot] [--dry-run]
#   --yes          unattended: pass --noconfirm to pacman/yay, add Chaotic-AUR, remove replaced packages, reboot if nothing failed
#   --no-reboot    never reboot at the end
#   --dry-run      show what would be done, without changing anything

set -Eeuo pipefail

# =========================================================
# Globals
# =========================================================
ASSUME_YES=0 NO_REBOOT=0 DRY_RUN=0
USE_CHAOTIC=0 HAS_BACKLIGHT=0 NEED_RELOGIN=0
CONFIRM=() FAILED=()
SUDO_PID=""
STAMP="$(date +%Y%m%d-%H%M%S)"
LOG="$HOME/hypr-install-$STAMP.log"
BACKUP_DIR="$HOME/.dotfiles-backup/$STAMP"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGE_FILE="$SCRIPT_DIR/packages"

# =========================================================
# Helpers
# =========================================================
log()  { printf '\n==> %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

cleanup() { if [[ -n "$SUDO_PID" ]]; then kill "$SUDO_PID" 2>/dev/null || true; fi; }

show_cmd() { printf '[dry-run]'; printf ' %q' "$@"; printf '\n'; }

# run: every command that changes something goes through run or quiet
run()   { if (( DRY_RUN )); then show_cmd "$@"; else "$@"; fi; }
quiet() { if (( DRY_RUN )); then show_cmd "$@"; else "$@" >/dev/null 2>&1; fi; }

# ask <question> <default y|n> <answer with --yes>: succeeds if the answer is yes
ask() {
    local question=$1 default=$2 auto=$3 ans hint="[y/N]"
    if [[ $default == y ]]; then hint="[Y/n]"; fi
    if (( DRY_RUN )); then
        echo "[dry-run] would ask: $question (assuming $default)"
        ans=$default
    elif (( ASSUME_YES )); then
        ans=$auto
    else
        read -r -p "$question $hint " ans || ans=n
        ans=${ans:-$default}
    fi
    [[ $ans =~ ^[Yy] ]]
}

# read_list <section>: the package names under [section] in the packages file, one per line
read_list() {
    awk -v want="[$1]" '
        { sub(/#.*/, "") }
        $1 ~ /^\[.*\]$/ { on = ($1 == want); next }
        on { for (i = 1; i <= NF; i++) print $i }
    ' "$PACKAGE_FILE"
}

is_installed() { pacman -Qq "$1" >/dev/null 2>&1; }

# enable_now [--user] <unit>...: enable + start every listed unit that exists, in ONE systemctl call
enable_now() {
    local scope=() as_root=(sudo) units=() u
    if [[ ${1:-} == --user ]]; then scope=(--user); as_root=(); shift; fi
    for u in "$@"; do
        if (( DRY_RUN )) || systemctl "${scope[@]}" cat "$u" >/dev/null 2>&1; then units+=("$u")
        else echo "unit not found, skipping: $u"; fi
    done
    if (( ${#units[@]} == 0 )); then return 0; fi
    run "${as_root[@]}" systemctl "${scope[@]}" enable --now "${units[@]}" \
        || warn "could not enable/start: ${units[*]}"
}

# start_bg <command> [args...]: detached start, skipping programs that are missing or already running
start_bg() {
    local bin="$1" running=1
    if (( DRY_RUN )); then show_cmd setsid -f "$@"; return 0; fi
    if ! command -v "$bin" >/dev/null 2>&1; then
        warn "not found, skipping: $bin"
        return 0
    fi
    if (( $# > 1 )); then
        pgrep -f -- "$*" >/dev/null || running=0
    else
        pgrep -f -- "(^|/)${bin##*/}( |$)" >/dev/null || running=0
    fi
    if (( running )); then
        echo "already running: $*"
    elif setsid -f "$@" >/dev/null 2>&1; then
        echo "started: $*"
    else
        warn "failed to start: $*"
    fi
}

# =========================================================
# Steps
# =========================================================
parse_args() {
    local arg
    for arg in "$@"; do
        case "$arg" in
            -y|--yes)     ASSUME_YES=1 ;;
            --no-reboot)  NO_REBOOT=1 ;;
            -n|--dry-run) DRY_RUN=1 ;;
            -h|--help)    sed -n '2,6p' "$0"; exit 0 ;;
            *) echo "Unknown option: $arg" >&2; exit 2 ;;
        esac
    done
    if (( ASSUME_YES )); then CONFIRM=(--noconfirm); fi
}

start_logging() {
    if (( DRY_RUN )); then
        echo "Dry run: nothing will be changed."
    else
        exec > >(tee -a "$LOG") 2>&1
    fi
}

preflight() {
    local section
    (( EUID != 0 )) || die "Do not run as root. Run as your normal user."
    [[ -f /etc/arch-release ]] || die "This script is for Arch Linux."
    command -v sudo >/dev/null || die "sudo is required."

    [[ -f $PACKAGE_FILE ]] || die "Missing file: $PACKAGE_FILE"
    for section in prerequisites base backlight external-monitor remove; do
        [[ -n "$(read_list "$section")" ]] || die "Section [$section] is missing or empty in $PACKAGE_FILE"
    done
    [[ -f "$SCRIPT_DIR/.config/quickshell/shell.qml" ]] || die "No .config/quickshell/shell.qml in $SCRIPT_DIR."
    if grep -rqsE '^[^-]*(waybar|swaync|swayosd)' "$SCRIPT_DIR/.config/hypr" --include='*.lua'; then
        warn "Your Hyprland config in the repo still mentions waybar/swaync/swayosd; update it first."
    fi

    log "Checking network..."
    curl -fsS --max-time 10 -o /dev/null https://archlinux.org || die "No internet connection."
}

keep_sudo_alive() {
    if (( DRY_RUN )); then return 0; fi
    log "Authenticating sudo (kept alive during install)..."
    sudo -v
    ( while kill -0 "$$" 2>/dev/null; do sudo -n true; sleep 50; done ) &
    SUDO_PID=$!
}

setup_chaotic() {
    log "Configuring pacman..."
    if grep -q '^\[chaotic-aur\]' /etc/pacman.conf; then
        USE_CHAOTIC=1
        echo "Chaotic-AUR already configured."
        return 0
    fi
    if ! ask "Add the Chaotic-AUR repo (prebuilt AUR packages, much faster installs)?" y y; then
        echo "Skipping Chaotic-AUR; AUR packages will be built from source."
        return 0
    fi
    USE_CHAOTIC=1
    run sudo cp /etc/pacman.conf "/etc/pacman.conf.bak.$STAMP"
    run sudo pacman-key --recv-key 3056513887B78AEB --keyserver keyserver.ubuntu.com
    run sudo pacman-key --lsign-key 3056513887B78AEB
    run sudo pacman -U "${CONFIRM[@]}" \
        'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-keyring.pkg.tar.zst' \
        'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-mirrorlist.pkg.tar.zst'
    run sudo sh -c "printf '\n[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist\n' >> /etc/pacman.conf"
}

# Always -Syu, never a bare -Sy; yay comes prebuilt from Chaotic-AUR when possible
update_system() {
    local prereqs=() tmp
    mapfile -t prereqs < <(read_list prerequisites)
    log "Updating system and installing prerequisites..."
    if (( ! USE_CHAOTIC )) || command -v yay >/dev/null; then
        run sudo pacman -Syu --needed "${CONFIRM[@]}" "${prereqs[@]}"
    elif ! run sudo pacman -Syu --needed "${CONFIRM[@]}" "${prereqs[@]}" yay; then
        warn "yay is not available from the repos; building yay-bin instead."
        run sudo pacman -Syu --needed "${CONFIRM[@]}" "${prereqs[@]}"
    fi

    if command -v yay >/dev/null; then return 0; fi
    if (( DRY_RUN )); then echo "[dry-run] yay is installed from a repo, or built from yay-bin"; return 0; fi
    tmp="$(mktemp -d)"
    git clone --depth 1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
    ( cd "$tmp/yay-bin" && makepkg -si "${CONFIRM[@]}" )
    rm -rf "$tmp"
}

detect_hardware() {
    if compgen -G '/sys/class/backlight/*' >/dev/null; then
        HAS_BACKLIGHT=1
        echo "Backlight found: using brightnessctl."
    else
        HAS_BACKLIGHT=0
        echo "No backlight found: using ddcutil."
    fi
}

install_packages() {
    local packages=() to_install=() repo=() aur=() extra=external-monitor pkg
    log "Installing packages..."
    if (( HAS_BACKLIGHT )); then extra=backlight; fi
    mapfile -t packages < <(read_list base; read_list "$extra")

    # pacman -T prints only the packages that are NOT yet satisfied
    mapfile -t to_install < <(pacman -T "${packages[@]}" || true)
    if (( ${#to_install[@]} == 0 )); then
        echo "All packages already installed."
        return 0
    fi

    # Split into sync-repo packages (one pacman transaction) and AUR packages (yay)
    mapfile -t repo < <(pacman -Slq | grep -Fxf <(printf '%s\n' "${to_install[@]}") || true)
    mapfile -t aur  < <(printf '%s\n' "${to_install[@]}" | grep -Fxvf <(printf '%s\n' "${repo[@]}") || true)

    if (( ${#repo[@]} )); then
        echo "Installing ${#repo[@]} repo packages..."
        if ! run sudo pacman -S --needed "${CONFIRM[@]}" "${repo[@]}"; then
            warn "Repo transaction failed; retrying one by one..."
            for pkg in "${repo[@]}"; do
                run sudo pacman -S --needed --noconfirm "$pkg" || FAILED+=("$pkg")
            done
        fi
    fi

    if (( ${#aur[@]} )); then
        echo "Installing ${#aur[@]} AUR packages: ${aur[*]}"
        if ! run yay -S --needed --batchinstall "${CONFIRM[@]}" "${aur[@]}"; then
            warn "AUR install failed; retrying one by one..."
            for pkg in "${aur[@]}"; do
                run yay -S --needed --noconfirm "$pkg" || FAILED+=("$pkg")
            done
        fi
    fi
}

# Stop before touching any config if Quickshell did not install
require_quickshell() {
    if (( DRY_RUN )); then return 0; fi
    is_installed quickshell || is_installed quickshell-git \
        || die "Quickshell is not installed; keeping your current bar and notification daemon. Log: $LOG"
}

setup_i2c() {
    if ! getent group i2c >/dev/null; then
        warn "i2c group does not exist (yet); skipping usermod."
    else
        # /etc/group, not `id`, which only reflects the current login session
        if [[ ",$(getent group i2c | cut -d: -f4)," != *",$USER,"* ]]; then
            run sudo usermod -aG i2c "$USER"
        fi
        if ! grep -qw i2c <<<"$(id -nG)"; then NEED_RELOGIN=1; fi
    fi
    if [[ ! -f /etc/modules-load.d/i2c-dev.conf ]]; then
        run sudo sh -c 'echo i2c-dev > /etc/modules-load.d/i2c-dev.conf'
    fi
    quiet sudo modprobe i2c-dev || true
}

configure_system() {
    log "Applying system configuration..."
    if (( ! HAS_BACKLIGHT )); then setup_i2c; fi

    # Application menu (for Dolphin/Ark "open with")
    if (( DRY_RUN )) || [[ -f /etc/xdg/menus/arch-applications.menu ]]; then
        run sudo ln -sf /etc/xdg/menus/arch-applications.menu /etc/xdg/menus/applications.menu
    else
        warn "arch-applications.menu not found."
    fi
}

deploy_dotfiles() {
    local sources=() item qs_dir="$HOME/.config/quickshell"
    log "Deploying dotfiles..."
    for item in .config .local Pictures .bashrc .bash_profile; do
        if [[ -e "$SCRIPT_DIR/$item" ]]; then sources+=("$item"); else warn "$item not found in repo; skipping."; fi
    done

    run mkdir -p "$BACKUP_DIR"
    # Replace the Quickshell folder as a whole, so stale files cannot break the shell
    if [[ -e $qs_dir || -L $qs_dir ]] && [[ ! $qs_dir -ef "$SCRIPT_DIR/.config/quickshell" ]]; then
        run mkdir -p "$BACKUP_DIR/.config"
        run mv "$qs_dir" "$BACKUP_DIR/.config/quickshell"
    fi

    # -R keeps relative paths, so backups mirror the same layout
    ( cd "$SCRIPT_DIR" && run rsync -aR --backup --backup-dir="$BACKUP_DIR" "${sources[@]}" "$HOME/" )

    if [[ -d "$HOME/.local/bin" ]]; then
        run find "$HOME/.local/bin" -maxdepth 1 -type f ! -perm -u+x -exec chmod u+x '{}' +
    fi

    # .bash_profile keeps its history here; touch leaves an existing file's contents alone
    run mkdir -p "$HOME/.local/state/bash"
    run touch "$HOME/.local/state/bash/history"

    if (( DRY_RUN )); then return 0; fi
    find "$BACKUP_DIR" -depth -type d -empty -delete 2>/dev/null || true
    if [[ -d "$BACKUP_DIR" ]]; then echo "Replaced files were backed up to: $BACKUP_DIR"; fi
}

remove_replaced() {
    local old=() candidates=() pkg
    mapfile -t candidates < <(read_list remove)
    for pkg in "${candidates[@]}"; do
        if is_installed "$pkg"; then old+=("$pkg"); fi
    done
    if (( ${#old[@]} == 0 )); then return 0; fi

    log "Removing replaced programs..."
    if ! ask "Remove packages replaced by Quickshell (${old[*]})?" y y; then
        warn "Keeping ${old[*]}. Another notification daemon can block Quickshell's notifications."
        return 0
    fi
    quiet sudo systemctl disable --now swayosd-libinput-backend.service || true
    for pkg in "${old[@]}"; do   # one at a time, so a dependency only blocks its own package
        run sudo pacman -Rns --noconfirm "$pkg" || warn "could not remove $pkg"
    done
}

enable_services() {
    log "Enabling and starting services..."
    quiet fc-cache || warn "fc-cache failed."
    if systemctl --user show-environment >/dev/null 2>&1; then
        enable_now --user pipewire.socket pipewire-pulse.socket wireplumber.service
    else
        warn "No systemd user session available; user services will start at next login."
    fi
}

set_wallpaper() {
    local wallset="$HOME/.local/bin/wallset"
    start_bg awww-daemon
    if (( ! DRY_RUN )); then
        for _ in {1..20}; do awww query >/dev/null 2>&1 && break; sleep 0.25; done
    fi
    if (( DRY_RUN )) || [[ -x $wallset ]]; then
        run "$wallset" -n || warn "wallset failed; run it manually."
    fi
}

# Mirrors the autostart block in hyprland.lua
start_autostart() {
    start_bg nm-applet
    start_bg hyprsunset.sh init
    start_bg hyprsunset
    start_bg hypridle
    start_bg /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1
    start_bg wl-paste --type text  --watch cliphist store
    start_bg wl-paste --type image --watch cliphist store
}

restart_quickshell() {
    local proc
    for proc in waybar swaync swayosd-server dunst mako; do quiet pkill -x "$proc" || true; done
    quiet qs kill || true
    quiet qs -d || warn "Quickshell failed to start; run 'qs' in a terminal to see why."
}

start_session() {
    if [[ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        echo "Not inside a Hyprland session: run 'wallset -n' after logging in; everything else starts with Hyprland."
        return 0
    fi
    log "Starting session programs..."
    case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac

    set_wallpaper   # first, so Quickshell starts with the generated colors

    quiet dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP QT_QPA_PLATFORMTHEME \
        || warn "dbus-update-activation-environment failed."
    quiet systemctl --user try-restart xdg-desktop-portal-hyprland.service \
        xdg-desktop-portal-gtk.service xdg-desktop-portal.service || true

    start_autostart
    quiet hyprctl reload || warn "hyprctl reload failed."
    restart_quickshell
}

# Done last, so switching networks cannot interrupt downloads
enable_networkmanager() {
    local other=() unit
    log "Enabling NetworkManager..."
    for unit in systemd-networkd.service iwd.service dhcpcd.service connman.service; do
        if systemctl is-enabled --quiet "$unit" 2>/dev/null; then other+=("$unit"); fi
    done
    if (( ${#other[@]} )) && ! systemctl is-enabled --quiet NetworkManager.service 2>/dev/null; then
        warn "Switching can drop your connection, and saved Wi-Fi may need to be entered again."
        if ! ask "Replace ${other[*]} with NetworkManager?" n n; then
            warn "Keeping ${other[*]}; NetworkManager was not enabled."
            return 0
        fi
        run sudo systemctl disable --now "${other[@]}" || warn "could not disable: ${other[*]}"
    fi
    enable_now NetworkManager.service
}

summary() {
    if (( DRY_RUN )); then log "Dry run complete. Nothing was changed."; return 0; fi
    log "Installation complete. Log: $LOG"
    if (( ${#FAILED[@]} )); then warn "These packages failed to install: ${FAILED[*]}"; fi
    if (( NEED_RELOGIN )); then echo "Log out and back in (or reboot) to apply the i2c group change."; fi
}

finish_reboot() {
    if (( DRY_RUN )); then return 0; fi
    if (( NO_REBOOT )); then
        echo "Skipping reboot (--no-reboot)."
    elif (( ASSUME_YES && ${#FAILED[@]} )); then
        echo "Not rebooting automatically because some packages failed."
        exit 1
    elif (( ASSUME_YES )); then
        echo "Rebooting in 10 seconds (Ctrl+C to cancel)..."
        sleep 10
        systemctl reboot
    elif ask "Reboot now?" n n; then
        systemctl reboot
    fi
}

# =========================================================
# Main
# =========================================================
main() {
    parse_args "$@"
    start_logging
    trap cleanup EXIT
    trap 'die "Failed at line $LINENO: $BASH_COMMAND (log: $LOG)"' ERR
    MAKEFLAGS="-j$(nproc)"
    export MAKEFLAGS

    preflight
    keep_sudo_alive
    setup_chaotic
    update_system
    detect_hardware
    install_packages
    require_quickshell
    configure_system
    deploy_dotfiles
    remove_replaced
    enable_services
    start_session
    enable_networkmanager
    summary
    finish_reboot
}

main "$@"
