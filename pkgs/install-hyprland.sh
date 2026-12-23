#!/usr/bin/env bash
# Originally based on HyprV4 by SolDoesTech: https://www.youtube.com/@SolDoesTech
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
configs=(hypr mako waybar wlogout wofi mimeapps.list)
packages=(hyprland hypridle hyprlock xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
    alacritty dolphin qt6ct wofi mako grim slurp swappy jq
    pacman-contrib python-requests brightnessctl pamixer pipewire pipewire-pulse wireplumber
    polkit-gnome gsettings-desktop-schemas network-manager-applet
    bluez bluez-utils blueman
    papirus-icon-theme ttf-jetbrains-mono-nerd noto-fonts-emoji wl-clipboard htop)
headers=()
aur_packages=(waybar-git cryptomator docker-sbx wlogout)
sddm=false desktop=false nvidia=false multilib=false
action=plan

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
usage() {
    cat <<'EOF'
Usage: pkgs/install-hyprland.sh [options]
Default: print the plan without making changes. Applying builds yay if missing.
  --apply              Confirm and perform the full Arch upgrade and setup
  --config-only        Link desktop dotfiles only (no sudo)
  --sddm               Install and enable SDDM for the next boot
  --desktop-apps       Add Firefox, MPV, and Pavucontrol
  --nvidia KERNEL      RTX 2070: install open NVIDIA DKMS and headers for KERNEL
                       (linux, linux-lts, linux-zen, or linux-hardened)
                       Repeat for each installed kernel you boot
  --lib32              Add NVIDIA 32-bit userspace (requires multilib)
  -h, --help           Show this help
EOF
}

while (($#)); do
    case $1 in
        --apply|--config-only)
            [[ $action == plan ]] || die 'Choose only one action.'
            action=${1#--} ;;
        --sddm) sddm=true ;;
        --desktop-apps) desktop=true ;;
        --nvidia)
            case ${2:-} in
                linux|linux-lts|linux-zen|linux-hardened) headers+=("$2-headers") ;;
                *) die '--nvidia requires an Arch kernel package name.' ;;
            esac
            nvidia=true
            shift ;;
        --lib32) multilib=true ;;
        -h|--help) usage; exit 0 ;;
        *) die "Unknown option: $1" ;;
    esac
    shift
done

if $multilib && ! $nvidia; then die '--lib32 requires --nvidia.'; fi
if $sddm; then packages+=(sddm); fi
if $desktop; then packages+=(firefox mpv pavucontrol); fi
if $nvidia; then packages+=(nvidia-open-dkms nvidia-utils "${headers[@]}"); fi
if $multilib; then packages+=(lib32-nvidia-utils); fi

link_configs() {
    local name target
    [[ $config_home == /* ]] || die 'XDG_CONFIG_HOME must be an absolute path.'
    mkdir -p -- "$config_home"
    for name in "${configs[@]}"; do
        target=$config_home/$name
        if [[ -e $target || -L $target ]]; then
            printf 'Keeping existing %s\n' "$target"
        else
            ln -sT -- "$repo/.config/$name" "$target"
            printf 'Linked %s\n' "$target"
        fi
    done
}

if [[ $action == config-only ]]; then
    if $sddm || $desktop || $nvidia; then
        die '--config-only cannot be combined with package options.'
    fi
    ((EUID != 0)) || die 'Run as your regular user.'
    link_configs
    exit 0
fi

bootstrap_yay=false
if ((${#aur_packages[@]})) && ! command -v yay >/dev/null; then
    bootstrap_yay=true
    packages+=(base-devel git)
fi

printf 'Full Arch upgrade and install (official repositories):\n'
printf '  %s\n' "${packages[@]}"
if $bootstrap_yay; then printf 'Build and install yay from the AUR as your regular user.\n'; fi
if ((${#aur_packages[@]})); then
    printf 'Then install via yay (review build files and prompts):\n'
    printf '  %s\n' "${aur_packages[@]}"
fi
printf 'Link missing desktop configs under %s; keep existing files.\n' "$config_home"
printf 'Install hyprcwd to /usr/local/bin if absent.\n'
if $sddm; then printf 'Enable SDDM (do not start it now).\n'; fi
printf 'Enable and start Bluetooth.\n'
if $nvidia; then printf 'No manual changes to bootloader or initramfs configuration.\n'; fi
[[ $action == apply ]] || exit 0

((EUID != 0)) || die 'Run as your regular user, not with sudo.'
[[ $config_home == /* ]] || die 'XDG_CONFIG_HOME must be an absolute path.'
command -v pacman >/dev/null || die 'pacman is required (run on Arch Linux).'
command -v sudo >/dev/null || die 'sudo is required.'
for header in "${headers[@]}"; do
    pacman -Q "${header%-headers}" >/dev/null || die "Install the kernel ${header%-headers} first."
done
if $multilib; then
    pacman-conf --repo-list | grep -Fx 'multilib' >/dev/null || die 'Enable multilib in pacman.conf first.'
fi
if $sddm && [[ -L /etc/systemd/system/display-manager.service ]] &&
    [[ $(readlink /etc/systemd/system/display-manager.service) != */sddm.service ]]; then
    die 'A different display manager is already enabled.'
fi
read -r -p 'Proceed? [y/N] ' answer || exit 1
[[ $answer == [yY] ]] || exit 0

trap 'printf "Setup failed at line %s; inspect the output above before retrying.\n" "$LINENO" >&2' ERR
sudo pacman -Syu --needed -- "${packages[@]}"
if $bootstrap_yay; then
    (
        build_dir=$(mktemp -d)
        trap 'rm -rf -- "$build_dir"' EXIT
        git clone https://aur.archlinux.org/yay.git "$build_dir/yay"
        cd -- "$build_dir/yay"
        printf 'Review the yay build files in %s before continuing.\n' "$PWD"
        read -r -p 'Build and install yay? [y/N] ' answer
        [[ $answer == [yY] ]] || die 'yay installation declined.'
        makepkg --syncdeps --install --needed
    )
fi
if ((${#aur_packages[@]})); then
    command -v yay >/dev/null || die 'yay is not on PATH after setup.'
    yay -S --aur --needed -- "${aur_packages[@]}"
fi
if [[ ! -e /usr/local/bin/hyprcwd && ! -L /usr/local/bin/hyprcwd ]]; then
    sudo install -Dm755 -- "$repo/pkgs/hyprcwd" /usr/local/bin/hyprcwd
else
    printf 'Keeping existing /usr/local/bin/hyprcwd\n'
fi
link_configs
sudo systemctl enable --now bluetooth.service
if $sddm; then sudo systemctl enable sddm.service; fi
printf 'Setup complete. Log in to Hyprland after reboot, or launch it from a TTY.\n'
if $nvidia; then printf 'Check pacman hook output and `dkms status` before rebooting.\n'; fi
