{
  description = "NixOS system";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    nix-search-cli.url = "github:peterldowns/nix-search-cli";
  };

  outputs = { nixpkgs, nixpkgs-unstable, nix-search-cli, ... }:
  let
    system = "x86_64-linux";
  in
  {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      inherit system;
      specialArgs = {
        unstable = import nixpkgs-unstable {
          inherit system;
          config.allowUnfree = true;
        };
        nixsearch = nix-search-cli.packages.${system}.default;
      };
      modules = [
        ./configuration.nix

        ({ pkgs, ... }:
          let
            iloaderVersion = "2.4.9";
            iloaderSrc = pkgs.fetchurl {
              url = "https://github.com/nab138/iloader/releases/download/v${iloaderVersion}/iloader-linux-amd64.AppImage";
              hash = "sha256-3v2PMsB4cYkPPNB+hWW2Q04sWplSgzkJEHY7gnnYy74=";
            };
            iloaderExtracted = pkgs.appimageTools.extract {
              pname = "iloader";
              version = iloaderVersion;
              src = iloaderSrc;
            };
            iloaderDesktop = pkgs.runCommand "iloader-desktop-${iloaderVersion}" { } ''
              mkdir -p $out/share/applications $out/share/icons
              cp ${iloaderExtracted}/usr/share/applications/iloader.desktop $out/share/applications/
              cp -r ${iloaderExtracted}/usr/share/icons/hicolor $out/share/icons/
            '';
          in
          {
            environment.systemPackages = [
              (pkgs.appimageTools.wrapType2 {
                pname = "iloader";
                version = iloaderVersion;
                src = iloaderSrc;
              })
              iloaderDesktop
            ];
          })
      ];
    };
  };
}
