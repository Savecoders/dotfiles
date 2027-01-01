# Unified buildEnv package: Quickshell + custom fonts + native network helper + savior-shell launcher.
# Everything else (matugen, rofi, grim, playerctl, ...) lives in home.packages.
{ pkgs
, quickshellPkg ? pkgs.quickshell
, savior-fonts ? pkgs.callPackage ./fonts.nix { }
, savior-network ? pkgs.callPackage ./savior-network.nix { }
}:

let
  xkbConfig = pkgs.xkeyboard_config or pkgs.xkeyboard-config or pkgs.xorg.xkeyboardconfig;
  qtQmlPath = pkgs.lib.concatStringsSep ":" [
    "${quickshellPkg}/lib/qt-6/qml"
    "${pkgs.qt6.qtdeclarative}/lib/qt-6/qml"
    "${pkgs.qt6.qtmultimedia}/lib/qt-6/qml"
    "${pkgs.qt6.qt5compat}/lib/qt-6/qml"
  ];

  # Shell launcher wrapper
  launcher = pkgs.writeShellScriptBin "savior-shell" ''
    export PATH="${quickshellPkg}/bin:${savior-network}/bin:${savior-fonts}/bin:$PATH"

    # Quickshell & Qt6 QML modules (including QtMultimedia and Qt5Compat)
    export QML2_IMPORT_PATH="${qtQmlPath}:''${QML2_IMPORT_PATH:-}"
    export QML_IMPORT_PATH="$QML2_IMPORT_PATH"

    # Prepend font dir to XDG_DATA_DIRS instead of clobbering FONTCONFIG_PATH
    export XDG_DATA_DIRS="${savior-fonts}/share:''${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"

    # Expose XKB layout/variant catalog for Quickshell Keyboard settings on NixOS
    export XKB_CONFIG_ROOT="''${XKB_CONFIG_ROOT:-${xkbConfig}/share/X11/xkb}"

    # Use system PAM service on NixOS when configured by services.saviorDesktop
    if [ -z "''${QUICKSHELL_PAM_SERVICE:-}" ] && [ -r /etc/pam.d/quickshell ]; then
      export QUICKSHELL_PAM_SERVICE="quickshell"
    fi

    # Memory decay, disable THP, simple animation driver
    export MALLOC_CONF="''${MALLOC_CONF:-thp:never,narenas:4,dirty_decay_ms:2000,muzzy_decay_ms:2000}"
    export QSG_USE_SIMPLE_ANIMATION_DRIVER=1
    export QT_WAYLAND_DISABLE_WINDOWDECORATION=1

    exec ${quickshellPkg}/bin/quickshell -p "$HOME/.config/quickshell/shell.qml" "$@"
  '';
in pkgs.buildEnv {
  name = "savior-shell";
  paths = [ quickshellPkg savior-fonts savior-network launcher ];
  meta = with pkgs.lib; {
    description = "Savior Quickshell environment and launcher";
    mainProgram = "savior-shell";
  };
}
