{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";

    home-manager.url = "github:nix-community/home-manager/release-26.05";

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.1.0";

      inputs.nixpkgs.follows = "nixpkgs";
    };

    antigravity-cli-nix = {
      url = "github:bigFin/antigravity-cli-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    view-server = {
      url = "github:Ongy/view-server";
      inputs.nixpkgs.follows = "nixpkgs";
    };

  };

 outputs = { self, nixpkgs, nixpkgs-unstable, nixos-hardware, home-manager, lanzaboote, antigravity-cli-nix, antigravity-nix, view-server }: 
    let
      sendspin-overlay = final: prev: {
        sendspin-go = prev.sendspin-go.overrideAttrs (oldAttrs: rec {
          version = "1.8.0";
          src = prev.fetchFromGitHub {
            owner = "Sendspin";
            repo = "sendspin-go";
            tag = "v${version}";
            hash = "sha256-T0lOczyUi6YvlMqbrdAnWpFmTqJ7fVKm5yOeZueLwkg=";
          };
          vendorHash = "sha256-4V/EQ07jMKiEHPYm4s/U8zafD/IEoRjdYKHHmuHtD1Y=";
          patches = (oldAttrs.patches or [ ]) ++ [
            ./sendspin.patch
          ];
        });
      };
    in {
      overlays.default = sendspin-overlay;
    nixosConfigurations.ongy-nixos = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [
        ./configuration.nix
        ./common.nix
        nixos-hardware.nixosModules.framework-12-13th-gen-intel
 
        # Manage ongy user stuff
        home-manager.nixosModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.extraSpecialArgs = { inherit antigravity-cli-nix; inherit antigravity-nix; };
          home-manager.users.ongy = ./home-manager.nix;
        }

        # Secure boot related tooling
        lanzaboote.nixosModules.lanzaboote
        ({ pkgs, lib, ... }: {

          environment.systemPackages = [
            # For debugging and troubleshooting Secure Boot.
            pkgs.sbctl
          ];

          # Lanzaboote currently replaces the systemd-boot module.
          # This setting is usually set to true in configuration.nix
          # generated at installation time. So we force it to false
          # for now.
          boot.loader.systemd-boot.enable = lib.mkForce false;

          boot.lanzaboote = {
            enable = true;
            pkiBundle = "/var/lib/sbctl";
          };
        })
        {
          networking = {
            hostName = "ongy-nixos";
          };
        }
      ];
    };
    nixosConfigurations.pi = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./common.nix
        ./server.nix
        ./configuration-pi.nix
        ./sendspin.nix
        nixos-hardware.nixosModules.raspberry-pi-4

        {
          networking = {
            hostName = "pi";
          };
        }
      ];
    };
    nixosConfigurations.la-frite = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./common.nix
        ./server.nix
        ./sendspin.nix
        ./la-frite.nix

        {
          networking = {
            hostName = "la-frite";
          };
        }
      ];
    };
    nixosConfigurations.wario = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      specialArgs = { inherit view-server nixpkgs-unstable; };
      modules = [
        ./common.nix
        ./server.nix
        ./wario.nix

        {
          networking = {
            hostName = "wario";
          };
        }
      ];
    };
    nixosConfigurations.rock5bp-sd = nixpkgs.lib.nixosSystem {
      system = "aarch64-linux";
      modules = [
        ./common.nix
        ./server.nix
        ./rock5bp-sd.nix

        {
          networking = {
            hostName = "rock5bp";
          };
        }
      ];
    };
    packages.aarch64-linux.rock5bp-sd-image =
      self.nixosConfigurations.rock5bp-sd.config.system.build.sdImage;
  };
}
