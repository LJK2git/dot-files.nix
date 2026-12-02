#!/usr/bin/env bash
# Source of truth:
#   repo   : https://github.com/LJK2git/dot-files.nix.git
#   local  : $HOME/config (this folder, a git checkout of the repo)
#   skills : $HOME/.config/opencode/skills
# This script copies the real config files from their live locations into
# this repo, then commits and pushes them.
set -euo pipefail

REPO="$HOME/config"

# real locations to back up
SOURCES=(
  /etc/nixos/flake.nix
  /etc/nixos/flake.lock
  /etc/nixos/configuration.nix
  /etc/nixos/hardware-configuration.nix
  /etc/tlp.conf
  "$HOME/.config/hypr"
  "$HOME/.config/wallpapers"
  "$HOME/.config/waybar"
  "$HOME/.config/kitty"
  "$HOME/.config/hyprlauncher"
  "$HOME/.config/dunst"
  "$HOME/.config/nvim"
  "$HOME/.config/fastfetch"
  "$HOME/.config/opencode/skills"
  "$HOME/.bashrc"
)

cd "$REPO"

# put the symlinks back no matter how the script exits
restore_links() {
  for src in "${SOURCES[@]}"; do
    src="${src%/}"
    name=$(basename "$src")
    [ -e "$src" ] || continue
    rm -rf "./$name"
    ln -s "$src" "./$name"
  done
}
trap restore_links EXIT

for src in "${SOURCES[@]}"; do
  src="${src%/}"
  name=$(basename "$src")
  [ -e "$src" ] || { echo "skipping missing: $src"; continue; }

  # remove old symlink or stale copy so we never write through a link
  rm -rf "./$name"

  # -L follows any symlinks inside, so real content is copied
  cp -rL "$src" "./$name"
done

git add -A
if git diff --cached --quiet; then
  echo "nothing changed"
else
  git commit -m "Backup $(date '+%Y-%m-%d %H:%M')"
  git push
fi
