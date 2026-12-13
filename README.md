My nixos and hyprland dot files

To install on a fresh nixos system paste these commands in your terminal

```bash
nix-shell -p git --run 'git clone https://github.com/LJK2git/dot-files.nix.git "$HOME/config"' && sudo bash "$HOME/config/install.sh"
```


## Credits

The extensions in /installed/ aren't installed by `install.sh`. To add them unpacked them through `chrome://extensions` with Developer mode turned on.

- **[Claude Switchboard](https://github.com/dotKa/claude-switchboard)**: lets you use multiple Claude accounts more easily by switching between them in the browser without having to logout and log back in.
- **[uBlock Origin](https://github.com/gorhill/uBlock)** by gorhill: an ad blocker. No longer available on the Chrome Web Store, so it has to be added as an unpacked extension.

I recommend to install any other extensions through the chrome extension store as they are updated automatically.
Some extra extensions that I use are Bitwarden, Dark reader, ProtonVPN, and OpenCode
