# Feature-Flagged Declarative Home Manager Module for Savior Dotfiles
# Hybrid theming: declarative config as the baseline, with Matugen-owned config
# directories seeded as writable copies so live colour regeneration works on NixOS.
inputs: { config, lib, pkgs, ... }:

let
  cfg = config.programs.saviorDotfiles;
  jsonFormat = pkgs.formats.json { };

  saviorThemesAndIcons = pkgs.savior-themes-and-icons or (pkgs.callPackage ../pkgs/themes-and-icons.nix { });
  saviorShell = pkgs.savior-shell or (pkgs.callPackage ../pkgs/savior-shell.nix { });

  # Import modular package groups from nix/pkgs/deps/
  coreDeps = import ../pkgs/deps/core.nix { inherit pkgs; };
  toolsDeps = import ../pkgs/deps/tools.nix { inherit pkgs; };
  mediaDeps = import ../pkgs/deps/media.nix { inherit pkgs; };
  ocrDeps = import ../pkgs/deps/ocr.nix { inherit pkgs; };
  userAppsDeps = import ../pkgs/deps/user-apps.nix { inherit pkgs lib; };
  shellDeps = import ../pkgs/deps/shell.nix { inherit pkgs; };
  wmHyprDeps = import ../pkgs/deps/wm-hyprland.nix { inherit pkgs inputs; };
  wmAwesomeDeps = import ../pkgs/deps/wm-awesome.nix { inherit pkgs; };

  # Config directories that Matugen rewrites at runtime. When Matugen is enabled
  # these are seeded as writable copies (activation) instead of store symlinks.
  # hypr is always seeded writable when Hyprland is enabled so Quickshell decoration
  # sync (custom/general.lua, custom/rules.lua) never fails on a read-only store link.
  matugenDirs = [ "kitty" "wezterm" "cava" "qt5ct" "qt6ct" "qtengine" "sddm" "zed" "nvim" ];

  seedMatugenDirCalls = lib.concatMapStringsSep "\n"
    (name: ''seed_dir ${../../config/${name}} "$HOME/.config/${name}" preserve'')
    matugenDirs;

  hasLocalZshTheme =
    builtins.pathExists ../../assets/zsh/Savior-zsh-theme
    && builtins.readDir ../../assets/zsh/Savior-zsh-theme != { };

  # Quickshell settings.json seed: user-provided declaration wins over the repo default.
  quickshellSettingsSeed = if cfg.settings != { }
    then jsonFormat.generate "settings.json" cfg.settings
    else ../../config/quickshell/settings/settings.json;
in {
  # Backward compatibility option aliases
  imports = [
    (lib.mkRenamedOptionModule
      [ "programs" "saviorDotfiles" "enableMediaTools" ]
      [ "programs" "saviorDotfiles" "media" "enable" ])
    (lib.mkRenamedOptionModule
      [ "programs" "saviorDotfiles" "enableOCR" ]
      [ "programs" "saviorDotfiles" "ocr" "enable" ])
    (lib.mkRenamedOptionModule
      [ "programs" "saviorDotfiles" "enableUserApps" ]
      [ "programs" "saviorDotfiles" "userApps" "enable" ])
  ]
  # Official Vicinae module; only imported when the input is provided
  ++ lib.optionals (inputs ? vicinae) [ inputs.vicinae.homeManagerModules.default ];

  options.programs.saviorDotfiles = {
    enable = lib.mkEnableOption "Savior dotfiles (AwesomeWM/Hyprland/Quickshell)";

    wm.hyprland.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable Hyprland integration and Wayland utilities";
    };

    wm.awesome.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable AwesomeWM integration and X11 utilities";
    };

    quickshell.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable Quickshell Desktop Shell";
    };

    matugen.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable Matugen dynamic theming engine and writable colour seeds";
    };

    media.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable audio & visualizer tools (cava, mpd, ncmpcpp, playerctl)";
    };

    ocr.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable OCR tooling";
    };

    userApps.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable recommended user applications (vscode, obsidian, brave, zed, thunar, kitty, wezterm, rofi, neovim)";
    };

    settings = lib.mkOption {
      type = jsonFormat.type;
      default = { };
      description = "Optional declarative configuration for quickshell/settings.json";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      home.packages =
        lib.optionals cfg.quickshell.enable [ saviorShell ]
        ++ coreDeps
        ++ toolsDeps
        ++ shellDeps
        ++ lib.optionals (cfg.wm.hyprland.enable || cfg.wm.awesome.enable) [ pkgs.xwayland ]
        ++ lib.optionals cfg.wm.hyprland.enable wmHyprDeps
        ++ lib.optionals cfg.wm.awesome.enable wmAwesomeDeps
        ++ lib.optionals cfg.media.enable mediaDeps
        ++ lib.optionals cfg.ocr.enable ocrDeps
        ++ lib.optionals cfg.userApps.enable userAppsDeps;

      fonts.fontconfig.enable = true;

      # Activate GTK themes and icons
      gtk = {
        enable = true;
        theme = {
          name = if cfg.matugen.enable then "adw-gtk3-dark" else "Colloid-Dark";
          package = saviorThemesAndIcons;
        };
        iconTheme = {
          name = "WhiteSur-dark";
          package = saviorThemesAndIcons;
        };
      };

      # Link declarative config directories into ~/.config gated by feature flags.
      # awesome uses recursive = true so submodule symlinks under awesome/modules/* do not collide.
      xdg.configFile =
        {
          "btop".source = ../../config/btop;
          "dunst".source = ../../config/dunst;
          "fastfetch".source = ../../config/fastfetch;
          "herdr".source = ../../config/herdr;
          "kvantum".source = ../../config/kvantum;
          "obsidian".source = ../../config/obsidian;
          "picom".source = ../../config/picom;
          "ranger".source = ../../config/ranger;
          "rofi".source = ../../config/rofi;
          "Code/User/settings.json".source = ../../config/vscode/settings.json;
        }
        // lib.optionalAttrs cfg.wm.awesome.enable {
          "awesome" = {
            source = ../../config/awesome;
            recursive = true;
          };
        }
        // lib.optionalAttrs cfg.quickshell.enable {
          "quickshell/shell.qml".source = ../../config/quickshell/shell.qml;
          "quickshell/assets".source = ../../config/quickshell/assets;
          "quickshell/core".source = ../../config/quickshell/core;
          "quickshell/features".source = ../../config/quickshell/features;
          "quickshell/services".source = ../../config/quickshell/services;
          "quickshell/lib".source = ../../config/quickshell/lib;
          "quickshell/scripts".source = ../../config/quickshell/scripts;
        }
        // lib.optionalAttrs cfg.matugen.enable {
          "matugen".source = ../../config/matugen;
        }
        // lib.optionalAttrs (!cfg.matugen.enable) (lib.genAttrs matugenDirs (name: {
          source = ../../config/${name};
        }));

      home.file =
        {
          "Pictures/Wallpapers".source = ../../assets/wallpapers;
          ".zshrc".source = ../../assets/zsh/.zshrc;
        }
        // lib.optionalAttrs (inputs ? savior-zsh-theme) {
          ".oh-my-zsh/custom/themes/Savior-zsh-theme".source = inputs.savior-zsh-theme;
        }
        // lib.optionalAttrs (!(inputs ? savior-zsh-theme) && hasLocalZshTheme) {
          ".oh-my-zsh/custom/themes/Savior-zsh-theme".source = ../../assets/zsh/Savior-zsh-theme;
        }
        // lib.optionalAttrs (cfg.wm.awesome.enable && inputs ? bling) {
          ".config/awesome/modules/bling".source = inputs.bling;
        }
        // lib.optionalAttrs (cfg.wm.awesome.enable && inputs ? layout-machi) {
          ".config/awesome/modules/layout-machi".source = inputs.layout-machi;
        };

      home.activation.seedWritableConfigs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        (
          set -euo pipefail

          seed_file() {
            local src="$1" dst="$2" mode="''${3:-replace}"
            mkdir -p "$(dirname "$dst")"
            if [ "$mode" = "preserve" ] && [ -e "$dst" ] && [ ! -L "$dst" ]; then
              return 0
            fi
            local tmp="$dst.tmp.$$"
            rm -f "$tmp"
            cp -f "$src" "$tmp"
            chmod u+w "$tmp"
            mv -f "$tmp" "$dst"
          }

          seed_dir() {
            local src="$1" dst="$2" mode="''${3:-preserve}"
            if [ "$mode" = "preserve" ] && [ -d "$dst" ] && [ ! -L "$dst" ]; then
              return 0
            fi
            local tmp="$dst.tmp.$$"
            rm -rf "$tmp"
            mkdir -p "$(dirname "$tmp")"
            cp -r "$src" "$tmp"
            chmod -R u+w "$tmp"
            rm -rf "$dst"
            mv "$tmp" "$dst"
          }

          # Writable XDG runtime directories for Quickshell state & cache
          mkdir -p "$HOME/.cache/savior" "$HOME/.local/state/savior"

          ${lib.optionalString cfg.quickshell.enable ''
          mkdir -p "$HOME/.config/quickshell/cache"
          # Quickshell settings persistence (writable; preserve user changes)
          seed_file ${quickshellSettingsSeed} "$HOME/.config/quickshell/settings/settings.json" preserve
          ''}

          ${lib.optionalString (cfg.quickshell.enable || cfg.matugen.enable) ''
          # Quickshell palette (target of matugen's quickshell template)
          seed_file ${../../config/quickshell/settings/colours.json} "$HOME/.config/quickshell/settings/colours.json" preserve
          ''}

          ${lib.optionalString (cfg.wm.hyprland.enable || cfg.matugen.enable) ''
          # Keep Hyprland config writable for Matugen colors.lua and Quickshell custom/{general,rules}.lua
          seed_dir ${../../config/hypr} "$HOME/.config/hypr" preserve
          ''}

          ${lib.optionalString cfg.matugen.enable ''
          # Matugen-owned config dirs (writable copies so live regeneration works)
          ${seedMatugenDirCalls}

          # Assemble SDDM shared lock UI kit inside writable ~/.config/sddm/themes/savior
          if [ -d "$HOME/.config/sddm/themes/savior" ]; then
            seed_dir ${../../config/quickshell/features/common/lock} "$HOME/.config/sddm/themes/savior/components" replace
          fi

          # Expand $HOME placeholders in Qt configs (QSettings and qtengine do not expand $HOME)
          for qt_cfg in "$HOME/.config/qtengine/config.json" "$HOME/.config/qt5ct/qt5ct.conf" "$HOME/.config/qt6ct/qt6ct.conf"; do
            if [ -f "$qt_cfg" ] && [ ! -L "$qt_cfg" ]; then
              sed -i "s|\$HOME|$HOME|g" "$qt_cfg"
            fi
          done

          # GTK colour targets
          seed_file ${../../config/gtk-3.0/colors.css} "$HOME/.config/gtk-3.0/colors.css" preserve
          seed_file ${../../config/gtk-3.0/gtk.css} "$HOME/.config/gtk-3.0/gtk.css" replace
          seed_file ${../../config/gtk-4.0/colors.css} "$HOME/.config/gtk-4.0/colors.css" preserve

          # Configure GTK4 Matugen integration safely without writing into read-only /nix/store
          ADW_SRC=""
          for candidate in \
            "$HOME/.local/share/themes/adw-gtk3/gtk-4.0" \
            "${saviorThemesAndIcons}/share/themes/adw-gtk3/gtk-4.0" \
            "${pkgs.adw-gtk3}/share/themes/adw-gtk3/gtk-4.0"; do
            if [ -d "$candidate" ]; then
              ADW_SRC="$candidate"
              break
            fi
          done

          if [ -n "$ADW_SRC" ]; then
            [ -e "$ADW_SRC/assets" ] && ln -sfn "$ADW_SRC/assets" "$HOME/.config/gtk-4.0/assets"
            [ -f "$ADW_SRC/libadwaita.css" ] && ln -sfn "$ADW_SRC/libadwaita.css" "$HOME/.config/gtk-4.0/libadwaita.css"
            [ -f "$ADW_SRC/libadwaita-tweaks.css" ] && ln -sfn "$ADW_SRC/libadwaita-tweaks.css" "$HOME/.config/gtk-4.0/libadwaita-tweaks.css"
            for css_name in gtk.css gtk-dark.css; do
              if [ -f "$ADW_SRC/$css_name" ]; then
                tmp="$HOME/.config/gtk-4.0/$css_name.tmp.$$"
                cp -f "$ADW_SRC/$css_name" "$tmp"
                chmod u+w "$tmp"
                if ! grep -q 'colors.css' "$tmp"; then
                  printf '\n@import url("colors.css");\n' >> "$tmp"
                fi
                mv -f "$tmp" "$HOME/.config/gtk-4.0/$css_name"
              fi
            done
          else
            seed_file ${../../config/gtk-4.0/gtk.css} "$HOME/.config/gtk-4.0/gtk.css" replace
          fi
          ''}
        ) || { echo "seedWritableConfigs failed" >&2; exit 1; }
      '';

      # Systemd User Service for Quickshell (autostart.lua skips launching a duplicate when enabled/active)
      systemd.user.services.quickshell = lib.mkIf cfg.quickshell.enable {
        Unit = {
          Description = "Quickshell Savior Desktop Shell";
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
        };

        Service = {
          ExecStart = "${saviorShell}/bin/savior-shell";
          Restart = "on-failure";
          RestartSec = "2s";
        };

        Install.WantedBy = [ "graphical-session.target" ];
      };
    })
    (lib.optionalAttrs (inputs ? vicinae) {
      # Vicinae launcher ref: https://docs.vicinae.com/nixos
      programs.vicinae = lib.mkIf (cfg.enable && cfg.userApps.enable) {
        enable = true;
        package = pkgs.vicinae;
        systemd = {
          enable = true;
          autoStart = true;
          environment = {
            USE_LAYER_SHELL = 1;
          };
        };
        settings = {
          consider_preedit = false;
          font.normal = {
            family = "SF Pro Display";
            size = 10.5;
          };
          theme.dark = {
            name = "vicinae-dark";
            icon_theme = "Mkos-Big-Sur";
          };
          launcher_window.opacity = 0.9;
          providers = {
            "@thomaslombart/store.raycast.github".preferences = {
              includeTeamReviewRequests = false;
              isOpenInBrowser = true;
              repositoryCloneProtocol = "ssh";
            };
            applications.preferences.paths = [
              "~/.local/share/applications"
              "~/.nix-profile/share/applications"
              "/run/current-system/sw/share/applications"
              "/usr/share/applications"
            ];
            clipboard.preferences.monitoring = true;
          };
        };
      };
    })
  ];
}
