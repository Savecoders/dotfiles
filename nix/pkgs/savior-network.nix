# Native Go build for Quickshell network watcher helper (arch-independent)
{ pkgs }:

pkgs.stdenv.mkDerivation {
  pname = "savior-network";
  version = "1.0.0";

  src = ../../config/quickshell/lib;

  nativeBuildInputs = [ pkgs.go ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild
    export GOCACHE="$TMPDIR/go-cache"
    export HOME="$TMPDIR"
    CGO_ENABLED=0 go build -trimpath -o savior-network network.go
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    install -m 755 savior-network $out/bin/savior-network
    runHook postInstall
  '';

  meta = with pkgs.lib; {
    description = "Native network status watcher helper for Savior Quickshell";
    mainProgram = "savior-network";
    platforms = platforms.linux;
  };
}
