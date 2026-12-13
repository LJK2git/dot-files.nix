#!/usr/bin/env bash
#
# install.sh - put this dot-files repo into place on a NixOS machine.
#
# Run from inside the cloned repo:
#     sudo ./install.sh [options]
#
# Options:
#   --user NAME           install user dotfiles for NAME (default: the user who ran sudo)
#   --rebuild             run nixos-rebuild at the end without asking
#   --no-rebuild          never run nixos-rebuild
#   --keep-repo-here      don't move the repo to ~/config (will break scripts that are used in .bashrc)
#   -h, --help            show this help
#
# If this checkout isn't ~/config, it is cloned there and this copy is deleted at the end
# (only if it has no uncommitted or unpushed work).
# Anything that already exists is moved aside to <name>.bak-<timestamp>, never deleted.

set -euo pipefail

REPO_USER="zuups" # username baked into the repo's configs
DEFAULT_REPO_URL="https://github.com/LJK2git/dot-files.nix.git"
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
TS="$(date +%Y%m%d-%H%M%S)"

REBUILD="ask"
TARGET_USER="${SUDO_USER:-}"
REBUILT=0
KEEP_REPO=0
OLD_REPO_DIR=""

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m !!\033[0m %s\n' "$*" >&2; }
die() {
  printf '\033[1;31m xx\033[0m %s\n' "$*" >&2
  exit 1
}

usage() {
  sed -n '3,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# ---------------------------------------------------------------- arguments
while [ $# -gt 0 ]; do
  case "$1" in
  --user)
    [ $# -ge 2 ] || die "--user needs a name"
    TARGET_USER="$2"
    shift 2
    ;;
  --rebuild)
    REBUILD="yes"
    shift
    ;;
  --no-rebuild)
    REBUILD="no"
    shift
    ;;
  --keep-repo-here)
    KEEP_REPO=1
    shift
    ;;
  -h | --help)
    usage
    exit 0
    ;;
  *) die "unknown option: $1 (try --help)" ;;
  esac
done

# ---------------------------------------------------------------- sanity checks
[ "$(id -u)" -eq 0 ] || die "run this with sudo:  sudo ./install.sh"

if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = "root" ]; then
  die "can't tell which user to install dotfiles for. Run it with sudo from your normal account, or pass --user NAME."
fi
id "$TARGET_USER" >/dev/null 2>&1 || die "user '$TARGET_USER' does not exist on this machine"

TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
TARGET_GROUP="$(id -gn "$TARGET_USER")"
CONFIG_DIR="$TARGET_HOME/config"
[ -d "$TARGET_HOME" ] || die "home directory '$TARGET_HOME' for $TARGET_USER does not exist"

is_nixos() { [ -e /etc/NIXOS ] || grep -qs '^ID=nixos' /etc/os-release; }

# ---------------------------------------------------------------- helpers
same_path() {
  [ -e "$1" ] && [ -e "$2" ] && [ "$(readlink -f "$1")" = "$(readlink -f "$2")" ]
}

# Move an existing file/dir/symlink out of the way.
backup_path() {
  local p="$1"
  if [ -e "$p" ] || [ -L "$p" ]; then
    mv -- "$p" "${p}.bak-${TS}"
    log "backed up $p -> ${p}.bak-${TS}"
  fi
}

# Replace the repo's username/home with the target user's, in an installed copy.
rename_user() {
  [ "$TARGET_USER" != "$REPO_USER" ] || return 0
  [ -f "$1" ] || return 0
  sed -i \
    -e "s|/home/${REPO_USER}|${TARGET_HOME}|g" \
    -e "s|${REPO_USER}|${TARGET_USER}|g" \
    "$1"
}

# install_item <path inside repo> <absolute destination>
install_item() {
  local rel="$1" dst="$2"
  local src="$SCRIPT_DIR/$rel"

  if [ ! -e "$src" ]; then
    warn "not in repo, skipping: $rel"
    return 0
  fi
  if same_path "$src" "$dst"; then
    log "already in place: $dst"
    return 0
  fi

  runuser -u "$TARGET_USER" -- mkdir -p "$(dirname "$dst")"
  backup_path "$dst"
  cp -rL -- "$src" "$dst"
  chown -R "$TARGET_USER:$TARGET_GROUP" "$dst"
  log "installed $rel -> $dst"
}

# Run a command as the target user with their HOME.
as_user() { runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" "$@"; }

# ---------------------------------------------------------------- repo location (~/config)
# The repo is meant to live in ~/config (script.sh and the `dotfiles` alias expect that).
# If we were started from somewhere else, clone it to ~/config and use that copy.
relocate_repo() {
  if [ "$KEEP_REPO" -eq 1 ]; then
    log "leaving the repo where it is (--keep-repo-here)"
    return 0
  fi
  if same_path "$SCRIPT_DIR" "$CONFIG_DIR"; then
    log "repo is already in $CONFIG_DIR"
    return 0
  fi

  log "Repo is in $SCRIPT_DIR, moving it to $CONFIG_DIR"

  local url=""
  url="$(as_user git -C "$SCRIPT_DIR" remote get-url origin 2>/dev/null || true)"
  [ -n "$url" ] || url="$DEFAULT_REPO_URL"

  backup_path "$CONFIG_DIR"

  if command -v git >/dev/null 2>&1 && as_user git clone "$url" "$CONFIG_DIR"; then
    log "cloned $url -> $CONFIG_DIR"
  else
    warn "git clone failed (or git isn't installed) - copying this checkout instead"
    cp -a -- "$SCRIPT_DIR" "$CONFIG_DIR"
    chown -R "$TARGET_USER:$TARGET_GROUP" "$CONFIG_DIR"
  fi

  OLD_REPO_DIR="$SCRIPT_DIR"
  SCRIPT_DIR="$CONFIG_DIR"
}

# Delete the original checkout, but only when that can't lose any work.
cleanup_old_repo() {
  [ -n "$OLD_REPO_DIR" ] || return 0

  case "$OLD_REPO_DIR" in
  / | "$TARGET_HOME" | "$TARGET_HOME"/)
    warn "not deleting $OLD_REPO_DIR (too important)"
    return 0
    ;;
  esac
  case "$CONFIG_DIR/" in
  "$OLD_REPO_DIR"/*)
    warn "not deleting $OLD_REPO_DIR (it contains $CONFIG_DIR)"
    return 0
    ;;
  esac
  if [ ! -d "$OLD_REPO_DIR/.git" ]; then
    warn "not deleting $OLD_REPO_DIR (not a git checkout)"
    return 0
  fi

  local dirty ahead
  dirty="$(as_user git -C "$OLD_REPO_DIR" status --porcelain 2>/dev/null || echo '?')"
  ahead="$(as_user git -C "$OLD_REPO_DIR" rev-list --count '@{u}..HEAD' 2>/dev/null || echo '?')"

  if [ -n "$dirty" ] || [ "$ahead" != "0" ]; then
    warn "kept $OLD_REPO_DIR: it has uncommitted/untracked files or unpushed commits."
    warn "commit + push them, then delete it yourself:  rm -rf $OLD_REPO_DIR"
    return 0
  fi

  rm -rf -- "$OLD_REPO_DIR"
  log "deleted the old checkout $OLD_REPO_DIR"
  OLD_REPO_DIR_DELETED=1
}

# ---------------------------------------------------------------- user dotfiles
install_user_dotfiles() {
  log "Installing dotfiles for $TARGET_USER ($TARGET_HOME)"

  # repo path : path relative to the user's home
  local items=(
    "hypr:.config/hypr"
    "waybar:.config/waybar"
    "kitty:.config/kitty"
    "hyprlauncher:.config/hyprlauncher"
    "dunst:.config/dunst"
    "nvim:.config/nvim"
    "nemo:.config/nemo"
    "gtk-3.0:.config/gtk-3.0"
    "fastfetch:.config/fastfetch"
    "wallpapers:.config/wallpapers"
    "skills:.config/opencode/skills"
    ".bashrc:.bashrc"
  )

  local item
  for item in "${items[@]}"; do
    install_item "${item%%:*}" "$TARGET_HOME/${item#*:}"
  done

  # hyprpaper.conf has an absolute /home/<user>/... wallpaper path
  rename_user "$TARGET_HOME/.config/hypr/hyprpaper.conf"

  # helper scripts must be executable
  if [ -d "$TARGET_HOME/.config/hypr/scripts" ]; then
    find "$TARGET_HOME/.config/hypr/scripts" -type f -exec chmod +x {} +
  fi

  # hyprpaper + wallpaper-cycle.sh expect ~/.config/wallpapers/*.jpg (1.jpg first)
  if [ ! -d "$TARGET_HOME/.config/wallpapers" ]; then
    runuser -u "$TARGET_USER" -- mkdir -p "$TARGET_HOME/.config/wallpapers"
    warn "no wallpapers in the repo - put your .jpg files (starting with 1.jpg) in ~/.config/wallpapers"
  fi
}

# ---------------------------------------------------------------- NixOS system config
install_nixos() {
  local src="$SCRIPT_DIR/nixos" dst="/etc/nixos"

  if ! is_nixos; then
    warn "this is not NixOS - skipping /etc/nixos"
    return 0
  fi
  if [ ! -d "$src" ]; then
    warn "no nixos/ directory in the repo - skipping system config"
    return 0
  fi
  if same_path "$src" "$dst"; then
    log "/etc/nixos is already this repo's nixos/ directory"
    return 0
  fi

  log "Installing NixOS config into $dst"

  # remember this machine's stateVersion; it must never change after install
  local old_sv=""
  if [ -f "$dst/configuration.nix" ]; then
    old_sv="$(sed -n 's/^[[:space:]]*system\.stateVersion[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' \
      "$dst/configuration.nix" | head -n 1)"
  fi

  mkdir -p "$dst"
  if [ -n "$(ls -A "$dst")" ]; then
    cp -a "$dst" "${dst}.bak-${TS}"
    log "backed up $dst -> ${dst}.bak-${TS}"
  fi

  local f
  for f in configuration.nix flake.nix flake.lock; do
    if [ -f "$src/$f" ]; then
      install -m 0644 -o root -g root "$src/$f" "$dst/$f"
      log "installed nixos/$f"
    else
      warn "nixos/$f is missing from the repo"
    fi
  done

  rename_user "$dst/configuration.nix"

  if [ -n "$old_sv" ] && [ -f "$dst/configuration.nix" ]; then
    sed -i "s|^\([[:space:]]*system\.stateVersion[[:space:]]*=[[:space:]]*\)\"[^\"]*\"|\1\"${old_sv}\"|" \
      "$dst/configuration.nix"
    log "kept this machine's system.stateVersion ($old_sv)"
  fi

  # hardware-configuration.nix is specific to each machine's disks/CPU, so never use the repo's
  if [ -f "$dst/hardware-configuration.nix" ]; then
    log "keeping this machine's existing hardware-configuration.nix"
  else
    local hw
    hw="$(nixos-generate-config --show-hardware-config)" ||
      die "couldn't generate hardware-configuration.nix; run nixos-generate-config and re-run this script"
    printf '%s\n' "$hw" >"$dst/hardware-configuration.nix"
    log "generated hardware-configuration.nix for this machine"
  fi
}

# ---------------------------------------------------------------- rebuild
maybe_rebuild() {
  is_nixos || return 0
  [ -f /etc/nixos/flake.nix ] || return 0

  if ! command -v nixos-rebuild >/dev/null 2>&1; then
    warn "nixos-rebuild not found - skipping rebuild"
    return 0
  fi

  local answer="$REBUILD" reply=""
  if [ "$answer" = "ask" ]; then
    if [ -t 0 ]; then
      read -r -p "Run 'nixos-rebuild switch' now? This can take a while. [y/N] " reply || reply=""
      case "$reply" in [Yy]*) answer="yes" ;; *) answer="no" ;; esac
    else
      answer="no"
    fi
  fi
  [ "$answer" = "yes" ] || return 0

  log "Rebuilding the system (flakes are enabled just for this command)"
  if NIX_CONFIG="experimental-features = nix-command flakes" \
    nixos-rebuild switch --flake /etc/nixos#nixos; then
    REBUILT=1
    log "rebuild finished"
  else
    warn "rebuild failed - fix the error above, then run:"
    warn "  sudo nixos-rebuild switch --flake /etc/nixos#nixos"
  fi
}

# ---------------------------------------------------------------- run
OLD_REPO_DIR_DELETED=0
relocate_repo
install_user_dotfiles
install_nixos
maybe_rebuild
cleanup_old_repo

echo
log "Done."
echo "    - Existing files were moved aside as <name>.bak-${TS}"
echo "    - Your repo lives in $SCRIPT_DIR (run 'dotfiles' to back up; its first run turns the entries into symlinks)"
if [ "$OLD_REPO_DIR_DELETED" -eq 1 ]; then
  echo "    - The old checkout was deleted - if your shell was inside it, run:  cd ~"
fi
echo "    - Not installed on purpose: ly/ and tlp.conf. On NixOS both are generated from"
echo "      configuration.nix (services.displayManager.ly / services.tlp), so they come with the rebuild."
if [ "$REBUILT" -eq 0 ] && is_nixos; then
  echo "    - You haven't rebuilt yet. When ready:"
  echo "        sudo nixos-rebuild switch --flake /etc/nixos#nixos"
fi
echo "    - Reboot (or log out and back in) to start Hyprland from the ly login screen."
echo
printf '\033[1;33mREMINDER:\033[0m the Chrome extensions are NOT restored by this script - install them manually.\n'
