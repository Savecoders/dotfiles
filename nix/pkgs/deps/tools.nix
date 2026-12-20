# Desktop utilities required by widgets, scripts, and theming
{ pkgs }:

with pkgs; [
  matugen
  brightnessctl
  playerctl
  pulseaudio
  pipewire
  wireplumber
  ffmpeg
  grim
  slurp
  swappy
  wf-recorder
  wl-clipboard
  cliphist
  libnotify
  upower
  acpi
  acpid
  lm_sensors
  scrot
  gpick
  inotify-tools
  xdotool
  xclip
  jq
  unzip
  curl
  nodejs
  util-linux
  zenity
  networkmanagerapplet
  networkmanager
  bluez
  power-profiles-daemon
  wlogout
  shfmt
  gsettings-desktop-schemas
  glib.bin
  adw-gtk3
  kdePackages.polkit-kde-agent-1
]
