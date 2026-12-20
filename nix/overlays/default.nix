# Savior packages overlay for nixpkgs
inputs: final: prev: {
  savior-fonts = prev.callPackage ../pkgs/fonts.nix { };
  savior-network = prev.callPackage ../pkgs/savior-network.nix { };
  savior-themes-and-icons = prev.callPackage ../pkgs/themes-and-icons.nix { };
  savior-sddm = prev.callPackage ../pkgs/savior-sddm.nix { };
  savior-shell = prev.callPackage ../pkgs/savior-shell.nix {
    quickshellPkg =
      if inputs ? quickshell
      then inputs.quickshell.packages.${prev.stdenv.hostPlatform.system}.default
      else prev.quickshell;
    savior-fonts = final.savior-fonts;
    savior-network = final.savior-network;
  };
}
