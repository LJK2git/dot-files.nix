My nixos and hyprland dot files

To install on a fresh nixos system paste these commands in your terminal

```bash
nix-shell -p git --run 'git clone https://github.com/LJK2git/dot-files.nix.git "$HOME/config"' && sudo bash "$HOME/config/install.sh"
```

you need to unpack the chromium extensions I have in /installed/ manually
to do this paste this into your browser

```bash
chrome://extensions/
```
