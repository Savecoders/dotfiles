#!/usr/bin/env bash

set -e

BASEDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${BASEDIR}" || {
  echo "Error: Could not change to script directory. Exiting."
  exit 1
}

# Function to ask the user for confirmation before executing a command or function.
ask_user() {
  local message=$1
  local func_to_call=$2 # Now takes a function name

  while true; do
    read -r -p "${message} [Y/n] " input

    case $(echo "$input" | tr '[:upper:]' '[:lower:]') in # Convert input to lowercase for robust comparison
    "" | y | yes)
      echo "Okay, executing command!"
      # Check if the function exists before calling
      if type -t "$func_to_call" | grep -q 'function'; then
        "$func_to_call"
      else
        echo "Error: Function '$func_to_call' not found. Skipping."
      fi
      break
      ;;
    n | no)
      echo "Okay, skipping!"
      break
      ;;
    *)
      echo "Invalid input... Please enter Y or n."
      ;;
    esac
  done
}

# Generic function to clone a git repository.
# It handles cleaning up the cloned directory if needed.
clone_repo_temp() {
  local repo_url=$1
  local temp_dir_name
  temp_dir_name=$(basename "$repo_url" .git) # Extract name from URL

  rm -rf "${temp_dir_name}"
  echo "Cloning ${repo_url} into temporary directory: ${temp_dir_name}..."
  if ! git clone --depth 1 "${repo_url}" "${temp_dir_name}"; then
    echo "Error: Failed to clone ${repo_url}. Exiting."
    exit 1
  fi
  echo "Cloning complete."
}

# Function to copy directory contents and then clean up the source if it was temporary.
copy_and_cleanup() {
  local source_path=$1
  local dest_path=$2
  local remove_source=$3 # true/false to remove the source directory after copy

  echo "Copying ${source_path} to ${dest_path}..."
  mkdir -p "${dest_path}" || {
    echo "Error: Could not create destination directory ${dest_path}. Exiting."
    exit 1
  }
  if ! cp -r "${source_path}/." "${dest_path}/"; then
    echo "Error: Failed to copy ${source_path} to ${dest_path}. Exiting."
    exit 1
  fi
  echo "Copy complete."

  if [[ "$remove_source" == "true" ]]; then
    echo "Cleaning up temporary source directory: ${source_path}"
    rm -rf "${source_path}"
  fi
}

# --- Specific Installation/Configuration Functions ---

install_git_submodules() {
  echo "Installing Git submodules..."
  # For layout-machi
  clone_repo_temp https://github.com/xinhaoyuan/layout-machi.git
  copy_and_cleanup "layout-machi" "../config/awesome/modules/layout-machi" true

  # For bling
  clone_repo_temp https://github.com/BlingCorp/bling.git
  copy_and_cleanup "bling" "../config/awesome/modules/bling" true

  # For Savior-zsh-theme
  clone_repo_temp https://github.com/Savecoders/Savior-zsh-theme.git
  copy_and_cleanup "Savior-zsh-theme" "../assets/zsh/Savior-zsh-theme" true
  echo "Git submodule installation complete."
}

install_paru() {
  echo "Installing paru AUR helper..."
  echo "This requires sudo password."
  if ! sudo pacman -S --needed base-devel; then
    echo "Error: Failed to install base-devel. Exiting."
    exit 1
  fi

  clone_repo_temp https://aur.archlinux.org/paru.git
  (cd paru && makepkg -si) || {
    echo "Error: Failed to build and install paru. Exiting."
    exit 1
  }
  rm -rf paru
  echo "paru installation complete."
}

install_packages_from_list() {
  local package_list="${BASEDIR}/needed.list"
  if [[ ! -f "$package_list" ]]; then
    echo "Error: Package list file not found at ${package_list}. Skipping package installation."
    return 1
  fi
  echo "Installing packages from ${package_list} using paru..."
  # Ensure paru is installed before trying to use it
  if ! command -v paru &>/dev/null; then
    echo "Error: 'paru' command not found. Please install paru first. Skipping package installation."
    return 1
  fi
  paru -S --noconfirm --needed - <"${package_list}" || {
    echo "Error: Failed to install packages from ${package_list}."
    return 1
  }
  echo "Package installation complete."
}

install_zsh_ohmyzsh() {
  echo "Installing Zsh and Oh My Zsh..."
  if ! command -v zsh &>/dev/null; then
    echo "Zsh is not installed. Installing Zsh first..."
    # Using pacman for Zsh, assuming Arch Linux
    sudo pacman -S --noconfirm --needed zsh || {
      echo "Error: Failed to install zsh. Exiting."
      exit 1
    }
  fi

  # Check if Oh My Zsh is already installed
  if [[ -d "${HOME}/.oh-my-zsh" ]]; then
    echo "Oh My Zsh is already installed. Skipping re-installation."
  else
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended || {
      echo "Error: Failed to install Oh My Zsh. Exiting."
      exit 1
    }
  fi
  echo "Zsh and Oh My Zsh installation complete."
}

install_sddm_theme() {
  echo "Installing Savior SDDM Theme..."
  # Writable runtime theme dir (same location as the NixOS module uses).
  # Matugen's sddm-theme-reload writes theme.conf + background.png here, so
  # SDDM reflects the current wallpaper + palette on the greeter.
  sudo mkdir -p /var/lib/savior-sddm/themes/savior
  sudo cp -r "${BASEDIR}/../config/sddm/themes/savior/." /var/lib/savior-sddm/themes/savior/
  # Assemble shared lock UI kit (single source of truth under config/quickshell)
  sudo mkdir -p /var/lib/savior-sddm/themes/savior/components
  sudo cp -r "${BASEDIR}/../config/quickshell/features/common/lock/." /var/lib/savior-sddm/themes/savior/components/
  # Owned by the desktop user so sddm-theme-reload can update theme.conf/background.png without world-writable 777
  sudo chown -R "${USER}:$(id -gn)" /var/lib/savior-sddm/themes/savior
  sudo chmod -R u+rwX,go+rX,go-w /var/lib/savior-sddm/themes/savior
  sudo mkdir -p /usr/share/sddm/themes
  sudo ln -snf /var/lib/savior-sddm/themes/savior /usr/share/sddm/themes/savior
  sudo mkdir -p /etc/sddm.conf.d/
  echo -e "[Theme]\nCurrent=savior\nThemeDir=/var/lib/savior-sddm/themes" | sudo tee /etc/sddm.conf.d/theme.conf >/dev/null
  if systemctl list-unit-files sddm.service >/dev/null 2>&1; then
    sudo systemctl enable sddm.service || echo "Warning: Could not enable sddm.service (another display manager may be enabled)."
  fi
  echo "Savior SDDM Theme installed and configured."
}

# --- Main Script Execution ---

# Ask for Git submodule installation
ask_user "Are you getting errors when installing git submodules? (This will re-clone and copy them)" "install_git_submodules"

# Ask for paru installation
ask_user "Do you want to install paru (AUR helper)?" "install_paru"

# Ask for package installation from needed.list
ask_user "Do you want to install all packages from needed.list? (Requires paru)" "install_packages_from_list"

# Ask for Zsh and Oh My Zsh installation
ask_user "Do you want to install zsh and ohmyzsh?" "install_zsh_ohmyzsh"

# Ask for Savior SDDM theme installation
ask_user "Do you want to install and configure Savior SDDM theme?" "install_sddm_theme"

echo "--- Post-installation Configuration ---"

# Enable optional user MPD service when available
echo "Configuring user mpd.service (optional)..."
if systemctl --user list-unit-files mpd.service >/dev/null 2>&1; then
  systemctl --user enable --now mpd.service 2>/dev/null || echo "Warning: Failed to start user mpd.service. Check ~/.config/mpd/mpd.conf."
fi

# Copy config files (backing up any existing user directories first)
echo "Copying config files to ~/.config/..."
mkdir -p "${HOME}/.config/" || {
  echo "Error: Could not create ~/.config/. Exiting."
  exit 1
}
backup_dir="${HOME}/.config-backup-$(date +%Y%m%d-%H%M%S)"
for src_entry in "${BASEDIR}/../config/"*; do
  entry_name=$(basename "$src_entry")
  if [[ "$entry_name" == "vscode" ]]; then
    mkdir -p "${HOME}/.config/Code/User"
    if [[ -f "${HOME}/.config/Code/User/settings.json" ]]; then
      mkdir -p "${backup_dir}/Code/User"
      cp -a "${HOME}/.config/Code/User/settings.json" "${backup_dir}/Code/User/settings.json"
    fi
    cp -f "${src_entry}/settings.json" "${HOME}/.config/Code/User/settings.json"
    continue
  fi
  if [[ -e "${HOME}/.config/${entry_name}" ]]; then
    mkdir -p "${backup_dir}"
    cp -a "${HOME}/.config/${entry_name}" "${backup_dir}/${entry_name}"
  fi
  cp -r "${src_entry}" "${HOME}/.config/" || {
    echo "Error: Failed to copy ${entry_name} to ~/.config/. Exiting."
    exit 1
  }
done
if [[ -d "${backup_dir}" ]]; then
  echo "Previous configs backed up to: ${backup_dir}"
fi

# Expand $HOME placeholders in Qt configs (QSettings and qtengine do not expand $HOME)
for qt_cfg in "${HOME}/.config/qtengine/config.json" "${HOME}/.config/qt5ct/qt5ct.conf" "${HOME}/.config/qt6ct/qt6ct.conf"; do
  if [[ -f "$qt_cfg" ]]; then
    sed -i "s|\$HOME|${HOME}|g" "$qt_cfg"
  fi
done

# Build native Quickshell network watcher binary for the current architecture/glibc when Go is available
if command -v go >/dev/null 2>&1 && [[ -f "${HOME}/.config/quickshell/lib/network.go" ]]; then
  echo "Building native Quickshell network helper..."
  (cd "${HOME}/.config/quickshell/lib" && go build -o network.out network.go) || echo "Warning: Failed to rebuild network.out; keeping existing binary."
fi

# Assemble shared lock UI kit into the user SDDM theme (Matugen palette target)
mkdir -p "${HOME}/.config/sddm/themes/savior/components"
cp -r "${BASEDIR}/../config/quickshell/features/common/lock/." "${HOME}/.config/sddm/themes/savior/components/" || {
  echo "Error: Failed to assemble sddm theme components. Exiting."
  exit 1
}
echo "Config files copied."

# Copy assets resources
echo "Copying Zsh assets..."
mkdir -p "${HOME}/.oh-my-zsh/themes/" || {
  echo "Error: Could not create ~/.oh-my-zsh/themes/. Exiting."
  exit 1
}
if [[ ! -d "${BASEDIR}/../assets/zsh/Savior-zsh-theme" ]] || [[ -z "$(ls -A "${BASEDIR}/../assets/zsh/Savior-zsh-theme" 2>/dev/null)" ]]; then
  echo "Savior-zsh-theme directory is empty; cloning from GitHub..."
  clone_repo_temp https://github.com/Savecoders/Savior-zsh-theme.git
  copy_and_cleanup "Savior-zsh-theme" "${BASEDIR}/../assets/zsh/Savior-zsh-theme" true
fi
cp -r "${BASEDIR}/../assets/zsh/Savior-zsh-theme/." "${HOME}/.oh-my-zsh/themes/" || {
  echo "Error: Failed to copy Savior-zsh-theme. Exiting."
  exit 1
}
if [[ -f "${HOME}/.zshrc" ]]; then
  cp -a "${HOME}/.zshrc" "${HOME}/.zshrc.backup-$(date +%Y%m%d-%H%M%S)"
fi
cp "${BASEDIR}/../assets/zsh/.zshrc" "${HOME}/.zshrc" || {
  echo "Error: Failed to copy .zshrc. Exiting."
  exit 1
}
echo "Zsh resources copied."

# Fonts
echo "Copying fonts..."
mkdir -p "${HOME}/.local/share/fonts/" || {
  echo "Error: Could not create ~/.local/share/fonts/. Exiting."
  exit 1
}
cp -r "${BASEDIR}/../assets/fonts/"* "${HOME}/.local/share/fonts/" || {
  echo "Error: Failed to copy fonts. Exiting."
  exit 1
}
# Refresh font cache after copying fonts
fc-cache -fv || echo "Warning: Failed to refresh font cache."
echo "Fonts copied and cache refreshed."

# Wallpapers
echo "Copying Wallpapers..."
mkdir -p "${HOME}/Pictures/Wallpapers" || {
  echo "Error: Could not create ~/Pictures/Wallpapers. Exiting."
  exit 1
}
cp -r "${BASEDIR}/../assets/wallpapers/"* "${HOME}/Pictures/Wallpapers" || {
  echo "Error: Failed to copy wallpapers. Exiting."
  exit 1
}
echo "Wallpapers copied."

# icons
echo "Untarring and copying icons..."
mkdir -p "${HOME}/.icons" || {
  echo "Error: Could not create ~/.icons. Exiting."
  exit 1
}

# Function to extract and copy icons
extract_and_copy_icons() {
  local tar_file=$1
  local extract_dir="${BASEDIR}/../assets/icons/extracted_temp" # Temporary extraction dir

  echo "Extracting ${tar_file}..."
  mkdir -p "${extract_dir}" || {
    echo "Error: Could not create temporary extraction directory. Exiting."
    return 1
  }
  if [[ "$tar_file" == *.zip ]]; then
    unzip -q "${BASEDIR}/../assets/icons/${tar_file}" -d "${extract_dir}" || {
      echo "Error: Failed to unzip ${tar_file}."
      return 1
    }
  elif [[ "$tar_file" == *.tar.xz || "$tar_file" == *.tar ]]; then
    tar -xvf "${BASEDIR}/../assets/icons/${tar_file}" -C "${extract_dir}" || {
      echo "Error: Failed to untar ${tar_file}."
      return 1
    }
  else
    echo "Error: Unrecognized archive format for ${tar_file}. Skipping."
    return 1
  fi

  # Copy all extracted contents directly to icons directories
  mkdir -p "${HOME}/.icons" "${HOME}/.local/share/icons"
  cp -r "${extract_dir}"/* "${HOME}/.icons/" 2>/dev/null || true
  cp -r "${extract_dir}"/* "${HOME}/.local/share/icons/" 2>/dev/null || true

  echo "Cleaning up temporary extraction directory: ${extract_dir}"
  rm -rf "${extract_dir}"
  echo "Finished processing ${tar_file}."
}

# Call the function for each icon archive
extract_and_copy_icons "01-Tela.tar.xz"
extract_and_copy_icons "01-WhiteSur.tar.xz"
extract_and_copy_icons "Mkos-Big-Sur.tar.xz"

echo "All icons processed."

# GTK themes
echo "Untarring and copying GTK themes..."
mkdir -p "${HOME}/.local/share/themes" || {
  echo "Error: Could not create ~/.local/share/themes. Exiting."
  exit 1
}

# Function to extract and copy themes
extract_and_copy_themes() {
  local archive_file=$1
  local extract_dir="${BASEDIR}/../assets/themes/extracted_temp" # Temporary extraction dir

  echo "Extracting ${archive_file}..."
  mkdir -p "${extract_dir}" || {
    echo "Error: Could not create temporary extraction directory. Exiting."
    return 1
  }

  local full_archive_path="${BASEDIR}/../assets/themes/${archive_file}"

  if [[ ! -f "$full_archive_path" ]]; then
    echo "Error: Theme archive not found: ${full_archive_path}. Skipping."
    return 1
  fi

  if [[ "$archive_file" == *.zip ]]; then
    unzip -q "$full_archive_path" -d "${extract_dir}" || {
      echo "Error: Failed to unzip ${archive_file}."
      return 1
    }
  elif [[ "$archive_file" == *.tar.xz || "$archive_file" == *.tar ]]; then
    tar -xvf "$full_archive_path" -C "${extract_dir}" || {
      echo "Error: Failed to untar ${archive_file}."
      return 1
    }
  else
    echo "Error: Unrecognized archive format for ${archive_file}. Skipping."
    return 1
  fi

  # Copy all extracted theme contents
  cp -r "${extract_dir}"/* "${HOME}/.local/share/themes/" 2>/dev/null || true

  echo "Cleaning up temporary extraction directory: ${extract_dir}"
  rm -rf "${extract_dir}"
  echo "Finished processing ${archive_file}."
}

# Call the function for each GTK theme archive
extract_and_copy_themes "Colloid.tar.xz"
extract_and_copy_themes "WhiteSur-Dark-solid.tar.xz"
extract_and_copy_themes "Colloid-Everforest.tar.xz"
extract_and_copy_themes "Colloid-Nord.tar.xz"
extract_and_copy_themes "Gruvbox-Dark-BL-LB.zip"
extract_and_copy_themes "Colloid-Gruvbox.tar.xz"
extract_and_copy_themes "adw-gtk3.tar.xz"

# Configure adw-gtk3 GTK4 integration for Matugen colors.css
setup_adw_gtk3_matugen() {
  local target_local="${HOME}/.local/share/themes"
  mkdir -p "$target_local" "${HOME}/.config/gtk-4.0"

  local adw_dir="${target_local}/adw-gtk3/gtk-4.0"

  if [[ -d "$adw_dir" ]]; then
    echo "Configuring Matugen colors.css integration for adw-gtk3 in $adw_dir..."
    touch "$HOME/.config/gtk-4.0/colors.css"
    ln -sf "$HOME/.config/gtk-4.0/colors.css" "$adw_dir/colors.css"

    for css_file in "$adw_dir/gtk.css" "$adw_dir/gtk-dark.css"; do
      if [[ -f "$css_file" ]] && ! grep -q 'colors.css' "$css_file"; then
        echo '@import url("colors.css");' >> "$css_file"
      fi
    done

    ln -sf "$adw_dir/gtk.css" "$HOME/.config/gtk-4.0/gtk.css"
    ln -sf "$adw_dir/gtk-dark.css" "$HOME/.config/gtk-4.0/gtk-dark.css"
    ln -sf "$adw_dir/assets" "$HOME/.config/gtk-4.0/assets"
    ln -sf "$adw_dir/libadwaita.css" "$HOME/.config/gtk-4.0/libadwaita.css"
    ln -sf "$adw_dir/libadwaita-tweaks.css" "$HOME/.config/gtk-4.0/libadwaita-tweaks.css"
  fi
}

setup_adw_gtk3_matugen

echo "All GTK themes processed."
echo "--- Script execution complete ---"
