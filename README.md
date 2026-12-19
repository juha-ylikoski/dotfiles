# Dotfiles

Configuration files for Linux and related software.

## Bootstrap Hyprland on Arch Linux

Run as your regular user from a permanent checkout: the installer links to this
repository rather than copying it. Start by reviewing the plan:

```sh
bash pkgs/install-hyprland.sh
bash pkgs/install-hyprland.sh --apply --sddm
```

`--apply` prompts before a full Arch upgrade and package install. SDDM is
optional and is enabled, not started. Bluetooth is installed and enabled by
default. Add `--desktop-apps` for Firefox, MPV, and Pavucontrol. The network
tray applet assumes NetworkManager is already in use; the installer does not
change networking. Waybar's optional logout button needs `wlogout`, which is
not installed by the bootstrap. The fixed AUR list in `pkgs/install-hyprland.sh`
contains `waybar-git`, `cryptomator`, and `docker-sbx`. After the official
package transaction, the installer builds `yay` from the AUR if it is missing.
Review its build files before confirming. The installer then uses `yay` to
install the listed packages with prompts enabled.

On the **RTX 2070** machine only, select the kernel package you already use:

```sh
bash pkgs/install-hyprland.sh --apply --sddm --nvidia linux-lts
```

Use `--nvidia linux` for the standard kernel; repeat `--nvidia` if you boot
multiple kernels. This installs the open NVIDIA DKMS driver and matching
headers without editing your boot configuration. Check pacman's hook output
and `dkms status` before rebooting. Add `--lib32` only if you need 32-bit NVIDIA
libraries and have enabled Arch's multilib repository.

To link only the desktop dotfiles, run `make install-desktop`. Both paths leave
existing files, directories, and symlinks under `${XDG_CONFIG_HOME:-$HOME/.config}`
alone. Review or move existing configs manually if you want to use these instead.
The Hyprland config uses Lua and requires a release that supports it. After
logging in, run `hyprctl configerrors` and check that your keybindings and panel
work; the installer does not launch or validate a graphical session.
