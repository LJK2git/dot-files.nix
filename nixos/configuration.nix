# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, pkgs, unstable, nixsearch, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      ./hardware-configuration.nix
    ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.timeout = 0;
  fileSystems."/boot".options = [ "noauto" "x-systemd.automount" ];

  # Use latest kernel.
  boot.kernelPackages = pkgs.linuxPackages_latest;

  networking.hostName = "nixos"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "America/New_York";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_US.UTF-8";
    LC_IDENTIFICATION = "en_US.UTF-8";
    LC_MEASUREMENT = "en_US.UTF-8";
    LC_MONETARY = "en_US.UTF-8";
    LC_NAME = "en_US.UTF-8";
    LC_NUMERIC = "en_US.UTF-8";
    LC_PAPER = "en_US.UTF-8";
    LC_TELEPHONE = "en_US.UTF-8";
    LC_TIME = "en_US.UTF-8";
  };

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users."zuups" = {
    isNormalUser = true;
    description = "zuups";
    extraGroups = [ "networkmanager" "wheel" ];
    packages = with pkgs; [];
  };

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;
  
  # Make certain root commands not require root
  security.sudo.extraRules = [{
  users = [ "zuups" ];
  commands = [{
    command = "/run/current-system/sw/bin/nix-env -p /nix/var/nix/profiles/system --list-generations";
    options = [ "NOPASSWD" ];
    }];
  }];

  # Services
  programs.hyprland.enable = true;
  services.fwupd.enable = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ]; 
  services.usbmuxd.enable = true;  
  programs.neovim.enable = true;
  programs.nix-ld.enable = true;

  # Desktop portals, handle link opening and screensharing.
  xdg.portal.enable = true;
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
  
  # tlp
  # make it so it boots into power-saver
  services.tlp = {
    enable = true;
    settings = {
      TLP_AUTO_SWITCH = 0;
      TLP_DEFAULT_MODE = "SAV";
    };
  };

  # Login Screen with ly
  services.displayManager.ly.enable = true;
  services.displayManager.ly.package = unstable.ly;
  
  # Background for ly
  services.displayManager.ly.settings = {
    animation = "dur_file";
    dur_file_path = "/etc/ly/background/earth-smooth-240x67.dur";
    full_color = true;
    session_log = ".local/state/ly-session.log"; # Without this it creates a .log file in ~/
  };

  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
	hyprland
	kitty
	waybar
	rofi
	hyprpaper
	hyprshot
	wl-clipboard
	hyprlauncher
	dunst
	unstable.ly
	brightnessctl
	libnotify
	tlp
	nemo
	papirus-icon-theme
	nerd-fonts.jetbrains-mono
	nerd-fonts.symbols-only
	vim
	neovim
	gcc
	vimPlugins.LazyVim
	git
	magic-wormhole
	fastfetch
	btop
	unzip
	ungoogled-chromium
	bitwarden-desktop
	discord
	pipewire
	kdePackages.isoimagewriter
	magic-wormhole	
	unstable.iloader
 	unstable.opencode-desktop 
	wireguard-tools
	wireguard-ui
  	nixsearch
	github-cli
  	zip
  ];

  # Fonts
  fonts.packages = with pkgs; [
	nerd-fonts.jetbrains-mono
	nerd-fonts.symbols-only];

  # GTK settings for all GTK3/GTK4 apps.
  # Keeps the icon theme declarative instead of in ~/.config/gtk-*/settings.ini.
  environment.etc."xdg/gtk-3.0/settings.ini".text = ''
    [Settings]
    gtk-theme-name=Adwaita
    gtk-icon-theme-name=Papirus-Dark
    gtk-font-name=AdwaitaMono Nerd Font Propo 11
    gtk-cursor-theme-name=default
    gtk-cursor-theme-size=24
    gtk-toolbar-style=GTK_TOOLBAR_ICONS
    gtk-toolbar-icon-size=GTK_ICON_SIZE_LARGE_TOOLBAR
    gtk-button-images=0
    gtk-menu-images=0
    gtk-enable-event-sounds=1
    gtk-enable-input-feedback-sounds=0
    gtk-xft-antialias=1
    gtk-xft-hinting=1
    gtk-xft-hintstyle=hintslight
    gtk-xft-rgba=rgb
    gtk-application-prefer-dark-theme=1
  '';

  environment.etc."xdg/gtk-4.0/settings.ini".text = ''
    [Settings]
    gtk-theme-name=Adwaita
    gtk-icon-theme-name=Papirus-Dark
    gtk-font-name=AdwaitaMono Nerd Font Propo 11
    gtk-cursor-theme-name=default
    gtk-cursor-theme-size=24
    gtk-application-prefer-dark-theme=1
  '';

  # Wayland GTK3/GTK4 take the icon theme from GSettings/dconf
  # (org.gnome.desktop.interface.icon-theme), which overrides settings.ini.
  # Set and lock it so the stale user value (Adwaita) can't override it.
  programs.dconf.profiles.user.databases = [
    {
      settings = {
        "org/gnome/desktop/interface" = {
          icon-theme = "Papirus-Dark";
        };
      };
      locks = [ "/org/gnome/desktop/interface/icon-theme" ];
    }
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.05"; # Did you read the comment?

}
