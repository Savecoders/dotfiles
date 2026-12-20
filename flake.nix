{
  description = "Savior Dotfiles Flake for NixOS and Home Manager";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    quickshell = {
      url = "git+https://git.outfoxxed.me/outfoxxed/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hyprland.url = "github:hyprwm/Hyprland";

    vicinae = {
      url = "github:vicinaehq/vicinae";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # AwesomeWM Git Submodules
    bling = {
      url = "github:BlingCorp/bling";
      flake = false;
    };

    layout-machi = {
      url = "github:xinhaoyuan/layout-machi";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, home-manager, quickshell, hyprland, vicinae, ... }@inputs:
  let
    systems = [ "x86_64-linux" "aarch64-linux" ];
    forAllSystems = nixpkgs.lib.genAttrs systems;
    defaultSystem = "x86_64-linux";
    defaultUsername = "save";
    stateVersion = "26.05";

    overlay = import ./nix/overlays/default.nix inputs;

    pkgsFor = system: import nixpkgs {
      inherit system;
      config.allowUnfree = true;
      overlays = [ overlay ];
    };
  in {
    # Custom package overlay (savior-*)
    overlays.default = overlay;

    formatter = forAllSystems (system: (pkgsFor system).nixpkgs-fmt);

    # Development shell with Nix tooling
    devShells = forAllSystems (system: {
      default = (pkgsFor system).mkShell {
        packages = with (pkgsFor system); [
          nixpkgs-fmt
          nixd
          statix
        ];
      };
    });

    # Self-contained modules: bind flake inputs via closure so third-party flakes
    # never need specialArgs/extraSpecialArgs to avoid infinite recursion.
    homeManagerModules.default = import ./nix/home/default.nix inputs;
    homeManagerModules.saviorDotfiles = self.homeManagerModules.default;
    nixosModules.default = import ./nix/modules/default.nix inputs;
    nixosModules.saviorDesktop = self.nixosModules.default;

    packages = forAllSystems (system:
      let pkgs = pkgsFor system; in rec {
        savior-fonts = pkgs.savior-fonts;
        savior-network = pkgs.savior-network;
        savior-sddm = pkgs.savior-sddm;
        savior-themes-and-icons = pkgs.savior-themes-and-icons;
        savior-shell = pkgs.savior-shell;
        default = savior-shell;
      }
    );

    # Standalone Home Manager convenience output (pure evaluation, no getEnv)
    homeConfigurations.${defaultUsername} = home-manager.lib.homeManagerConfiguration {
      pkgs = pkgsFor defaultSystem;
      modules = [
        self.homeManagerModules.default
        {
          home.username = defaultUsername;
          home.homeDirectory = "/home/${defaultUsername}";
          home.stateVersion = stateVersion;

          programs.saviorDotfiles = {
            enable = true;
            wm.hyprland.enable = true;
            wm.awesome.enable = true;
            quickshell.enable = true;
            matugen.enable = true;
          };
        }
      ];
    };

    # NixOS System convenience output (add your host's hardware-configuration.nix + bootloader)
    nixosConfigurations."desktop" = nixpkgs.lib.nixosSystem {
      system = defaultSystem;
      modules = [
        {
          nixpkgs.config.allowUnfree = true;
          nixpkgs.overlays = [ self.overlays.default ];
        }
        self.nixosModules.default
        home-manager.nixosModules.home-manager
        {
          services.saviorDesktop.enable = true;

          users.users.${defaultUsername} = {
            isNormalUser = true;
            description = defaultUsername;
            extraGroups = [ "networkmanager" "wheel" "audio" "video" ];
            shell = (pkgsFor defaultSystem).zsh;
          };

          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.users.${defaultUsername} = {
            imports = [ self.homeManagerModules.default ];
            home.stateVersion = stateVersion;
            programs.saviorDotfiles.enable = true;
          };
        }
      ];
    };
  };
}
