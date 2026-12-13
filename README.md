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

I recommend to install any other extensions through the normal chrome webstore as they will be updated automatically. Some extensions that I recommend are bitwarden, dark reader, opencode, and proton vpn.


