# NixOS module entrypoint
inputs: { ... }:

{
  imports = [
    (import ./nixos.nix inputs)
  ];
}
