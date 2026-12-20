# NixOS System Module for Savior Dotfiles
inputs: { config, lib, pkgs, ... }:

let
  # savior-* packages prefer the flake overlay (nixpkgs.overlays) and fall back to callPackage
  saviorSddm = pkgs.savior-sddm or (pkgs.callPackage ../pkgs/savior-sddm.nix { });
  saviorFonts = pkgs.savior-fonts or (pkgs.callPackage ../pkgs/fonts.nix { });
in {
  # Import the official Vicinae NixOS module when the input is provided, so the
  # input-server setuid wrapper can be wired automatically below.
  imports = lib.optionals (inputs ? vicinae) [ inputs.vicinae.nixosModules.default ];

  options.services.saviorDesktop = {
    enable = lib.mkEnableOption "Enable Savior NixOS System Desktop integration";

    sddm.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable SDDM display manager with Savior theme";
    };

    pipewire.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable PipeWire audio pipeline";
    };

    acpiCall.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable out-of-tree acpi_call kernel module (opt-in; only needed on specific laptops)";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf config.services.saviorDesktop.enable {
      system.stateVersion = lib.mkDefault "26.05";

      # Hardware, Power & Security System Services
      security.polkit.enable = lib.mkDefault true;
      # PAM service required for Quickshell lockscreen authentication on NixOS
      security.pam.services.quickshell = { };
      services.geoclue2.enable = lib.mkDefault true;
      services.power-profiles-daemon.enable = lib.mkDefault true;
      services.upower.enable = lib.mkDefault true;
      services.acpid.enable = lib.mkDefault true;

      # Network & Bluetooth
      networking.networkmanager.enable = lib.mkDefault true;
      hardware.bluetooth.enable = lib.mkDefault true;
      services.blueman.enable = lib.mkDefault true;

      # Optional out-of-tree acpi_call kernel module
      boot.kernelModules = lib.mkIf config.services.saviorDesktop.acpiCall.enable [ "acpi_call" ];
      boot.extraModulePackages = lib.mkIf config.services.saviorDesktop.acpiCall.enable [
        config.boot.kernelPackages.acpi_call
      ];

      xdg.portal = {
        enable = true;
        extraPortals = [
          pkgs.xdg-desktop-portal-hyprland
          pkgs.xdg-desktop-portal-gtk
        ];
        config.common.default = "*";
      };

      # Hyprland system-wide: ensures the wayland session entry exists for SDDM
      programs.hyprland = {
        enable = lib.mkDefault true;
        package = lib.mkDefault (
          if inputs ? hyprland
          then inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.hyprland
          else pkgs.hyprland
        );
        xwayland.enable = lib.mkDefault true;
      };

      # PipeWire Audio service: ALSA, PulseAudio
      services.pipewire = lib.mkIf config.services.saviorDesktop.pipewire.enable {
        enable = true;
        alsa.enable = true;
        alsa.support32Bit = true;
        pulse.enable = true;
        jack.enable = true;
        wireplumber.enable = true;
      };

      # SDDM uses ThemeDir=/var/lib/savior-sddm/themes (writable runtime seed)
      # so Matugen's sddm-theme-reload post-hook can update theme.conf + background.png.
      services.displayManager = {
        defaultSession = lib.mkDefault "hyprland";
        sddm = lib.mkIf config.services.saviorDesktop.sddm.enable {
          enable = true;
          theme = "savior";
          wayland.enable = true;
          extraPackages = with pkgs.qt6; [
            qt5compat
            qtdeclarative
            qtsvg
          ];
          settings = {
            Theme = {
              ThemeDir = "/var/lib/savior-sddm/themes";
            };
          };
        };
      };

      # Seed the writable runtime theme dir from the store on boot if absent,
      # preserving the last generated theme across reboots.
      systemd.tmpfiles.rules = lib.mkIf config.services.saviorDesktop.sddm.enable [
        "d /var/lib/savior-sddm/themes 0755 - - -"
        "C /var/lib/savior-sddm/themes/savior 0775 - - - ${saviorSddm}/share/sddm/themes/savior"
      ];

      # Register custom bundled fonts plus the project's standard font set system-wide
      fonts.packages = with pkgs; [
        saviorFonts
        noto-fonts-color-emoji
        cascadia-code
        nerd-fonts.fira-code
      ];

      # System-wide packages required for desktop environment
      environment.systemPackages = [
        saviorSddm
        pkgs.qt6.qt5compat
        pkgs.qt6.qtdeclarative
        pkgs.qt6.qtsvg
      ];
    })
    (lib.optionalAttrs (inputs ? vicinae) {
      # Vicinae input-server setuid wrapper (auto-wired when the vicinae input is present)
      programs.vicinae.input-server.package = lib.mkDefault pkgs.vicinae;
    })
  ];
}
