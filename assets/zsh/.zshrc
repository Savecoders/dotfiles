# Portable Zsh configuration (Arch Linux & NixOS / Home Manager)

# Path to Oh My Zsh installation (when installed)
export ZSH="$HOME/.oh-my-zsh"

# Use Savior theme when available, otherwise fall back to robbyrussell
if [[ -f "$ZSH/themes/Savior.zsh-theme" || -f "$ZSH/custom/themes/Savior.zsh-theme" || -f "$ZSH/custom/themes/Savior-zsh-theme/Savior.zsh-theme" ]]; then
  ZSH_THEME="Savior"
else
  ZSH_THEME="robbyrussell"
fi

# Oh My Zsh plugins (must be declared before sourcing oh-my-zsh.sh)
plugins=(git nvm docker docker-compose sudo)

if [[ -f "$ZSH/oh-my-zsh.sh" ]]; then
  source "$ZSH/oh-my-zsh.sh"
fi

# Helper to prepend a directory to PATH only if it exists and is not already present
_add_to_path() {
  if [[ -d "$1" ]]; then
    case ":$PATH:" in
      *":$1:"*) ;;
      *) export PATH="$1:$PATH" ;;
    esac
  fi
}

# Helper to source the first existing file from a list of candidates
_source_first() {
  local f
  for f in "$@"; do
    if [[ -f "$f" ]]; then
      source "$f"
      return 0
    fi
  done
  return 1
}

# Aliases (guarded by tool availability)
if command -v eza >/dev/null 2>&1; then
  alias ls="eza --icons --group-directories-first"
  alias tree="eza --icons -T"
  alias treel="eza --icons -T -L"
fi
command -v bat >/dev/null 2>&1 && alias cat="bat"
command -v python3 >/dev/null 2>&1 && alias py="python3"
if command -v kitty >/dev/null 2>&1; then
  alias icat="kitty +kitten icat"
  alias theme="kitty +kitten themes --reload-in=all"
fi
alias rmNM='find . -name "node_modules" -exec rm -rf {} +; find . -name "package-lock.json" -exec rm -rf {} +'
[[ -x "$HOME/Downloads/pmd-bin-7.18.0/bin/pmd" ]] && alias pmd="$HOME/Downloads/pmd-bin-7.18.0/bin/pmd"

# fzf integration
[[ -f "$HOME/.fzf.zsh" ]] && source "$HOME/.fzf.zsh"

# Zsh plugins (Arch Linux, NixOS, Home Manager, and Oh My Zsh custom locations)
_source_first \
  /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  "$HOME/.nix-profile/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" \
  /run/current-system/sw/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  "$ZSH/custom/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

_source_first \
  /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
  "$HOME/.nix-profile/share/zsh-autosuggestions/zsh-autosuggestions.zsh" \
  /run/current-system/sw/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
  "$ZSH/custom/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"

[[ -f "$ZSH/plugins/sudo/sudo.plugin.zsh" ]] && source "$ZSH/plugins/sudo/sudo.plugin.zsh"
[[ -f "$ZSH/plugins/docker-compose/docker-compose.plugin.zsh" ]] && source "$ZSH/plugins/docker-compose/docker-compose.plugin.zsh"

# NVM
if [[ -d "$HOME/.nvm" ]]; then
  export NVM_DIR="$HOME/.nvm"
  [[ -s "$NVM_DIR/nvm.sh" ]] && source "$NVM_DIR/nvm.sh"
fi

# Functions
function mkt() {
  mkdir -p {nmap,content,exploits,scripts}
}

# Extract nmap information
function extractPorts() {
  local ports ip_address tmp
  ports="$(grep -oP '\d{1,5}/open' "$1" | awk -F'/' '{print $1}' | xargs | tr ' ' ',')"
  ip_address="$(grep -oP '\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}' "$1" | sort -u | head -n 1)"
  tmp="$(mktemp)"
  {
    printf "\n[*] Extracting information...\n"
    printf "\t[*] IP Address: %s\n" "$ip_address"
    printf "\t[*] Open ports: %s\n\n" "$ports"
  } >"$tmp"
  if command -v wl-copy >/dev/null 2>&1 && [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
    printf "%s" "$ports" | wl-copy
    printf "[*] Ports copied to clipboard\n\n" >>"$tmp"
  elif command -v xclip >/dev/null 2>&1 && [[ -n "${DISPLAY:-}" ]]; then
    printf "%s" "$ports" | xclip -sel clip
    printf "[*] Ports copied to clipboard\n\n" >>"$tmp"
  fi
  command cat "$tmp"
  rm -f "$tmp"
}

# Set 'man' colors
function man() {
  env \
    LESS_TERMCAP_mb=$'\e[01;31m' \
    LESS_TERMCAP_md=$'\e[01;31m' \
    LESS_TERMCAP_me=$'\e[0m' \
    LESS_TERMCAP_se=$'\e[0m' \
    LESS_TERMCAP_so=$'\e[01;44;33m' \
    LESS_TERMCAP_ue=$'\e[0m' \
    LESS_TERMCAP_us=$'\e[01;32m' \
    man "$@"
}

# fzf improvement
function fzf-lovely() {
  if [[ "$1" = "h" ]]; then
    fzf -m --reverse --preview-window down:20 --preview '[[ $(file --mime {}) =~ binary ]] &&
      echo {} is a binary file ||
      (bat --style=numbers --color=always {} ||
       highlight -O ansi -l {} ||
       coderay {} ||
       rougify {} ||
       cat {}) 2> /dev/null | head -500'
  else
    fzf -m --preview '[[ $(file --mime {}) =~ binary ]] &&
      echo {} is a binary file ||
      (bat --style=numbers --color=always {} ||
       highlight -O ansi -l {} ||
       coderay {} ||
       rougify {} ||
       cat {}) 2> /dev/null | head -500'
  fi
}

function rmk() {
  command -v scrub >/dev/null 2>&1 && scrub -p dod "$1"
  shred -zun 10 -v "$1"
}

# Optional developer toolchains (only added when installed on this machine)
if [[ -d "$HOME/Android/Sdk" ]]; then
  export ANDROID_HOME="$HOME/Android/Sdk"
  _add_to_path "$ANDROID_HOME/platform-tools"
  _add_to_path "$ANDROID_HOME/tools/bin"
  _add_to_path "$ANDROID_HOME/tools"
  _add_to_path "$ANDROID_HOME/emulator"
fi

if [[ -d "$HOME/Downloads/flutter/bin" ]]; then
  export FLUTTER_HOME="$HOME/Downloads/flutter"
  _add_to_path "$FLUTTER_HOME/bin"
fi

if [[ -z "${CHROME_EXECUTABLE:-}" ]]; then
  for _browser in brave chromium google-chrome-stable google-chrome; do
    if command -v "$_browser" >/dev/null 2>&1; then
      export CHROME_EXECUTABLE="$(command -v "$_browser")"
      break
    fi
  done
  unset _browser
fi

if [[ -d "$HOME/.local/share/pnpm" ]]; then
  export PNPM_HOME="$HOME/.local/share/pnpm"
  _add_to_path "$PNPM_HOME"
fi

if [[ -d "$HOME/.bun" ]]; then
  [[ -s "$HOME/.bun/_bun" ]] && source "$HOME/.bun/_bun"
  export BUN_INSTALL="$HOME/.bun"
  _add_to_path "$BUN_INSTALL/bin"
fi

if [[ -z "${JAVA_HOME:-}" && -d /usr/lib/jvm/default ]]; then
  export JAVA_HOME="/usr/lib/jvm/default"
fi

# Angular CLI autocompletion (only if ng is installed)
if command -v ng >/dev/null 2>&1; then
  source <(ng completion script)
fi

# User local binaries
_add_to_path "$HOME/.local/bin"

# Optional machine-local overrides
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
