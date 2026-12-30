# `apollo` Headless Mac Mini IaC

Declarative configuration for the headless Mac mini server (`apollo` standard service user + `daniel` SSH-only admin). Designed to be reused directly when migrating to a new Mac mini (e.g. M6 32 GB / 512 GB).

> **Note:** `hosts/` is **not** a GNU Stow package — never run `stow hosts`.

## Architecture

- **`daniel` (Admin, SSH-only):** Owns `/opt/homebrew`, installs minimal system packages from [`Brewfile`](./Brewfile), manages `/etc/auto_*` and `/Library/LaunchDaemons`.
- **`apollo` (Standard non-admin user):** Runs Plex Media Server, Forgejo iOS Runner, Multica daemon, Beszel agent, and weekly cleanup via `/Library/LaunchDaemons/com.apollo.*.plist`.
- **Toolchain split:**
  - System-wide essentials: [`Brewfile`](./Brewfile)
  - Per-user dev/CI/agent toolchain: stowed [`mise/.config/mise/config.toml`](../../mise/.config/mise/config.toml)
- **NAS mount:** Read-only SMB mount at `/Users/apollo/media` from `hades.home.arpa/media`, maintained by the self-healing `com.apollo.mount-media` LaunchDaemon (mounts strictly as `apollo` to avoid macOS `autofs`+`smbfs` single-UID lockouts when a `root` process touches the mount point first).

## Fresh Bootstrap (e.g., New Mac Mini)

1. **Homebrew (as `daniel`):**
   ```sh
   brew bundle --file=hosts/apollo/Brewfile
   ```
2. **Create standard user `apollo`** (System Settings or `sysadminctl`), enable SSH, copy `~/.ssh/authorized_keys`, clone `~/.dotfiles` as `apollo`, and stow user configs (stowing `mise` alongside `zsh` ensures `~/.config` is unfolded into a real directory):
   ```sh
   cd ~/.dotfiles
   stow -R -t ~ zsh starship gitconfig mise
   mise install
   ```
3. **Configure SMB media mount daemon (as `daniel` with `sudo`):**
   - On macOS, `autofs` + `smbfs` enforces single-UID isolation: whichever user touches the mount point first (often `root` after boot or idle unmount) owns the mount, locking out `apollo`. The `com.apollo.mount-media` LaunchDaemon avoids this by reading credentials from root-only `/etc/apollo-smb.env` (`0600`) and dropping privileges strictly for `mount_smbfs` so the mount is always owned by `apollo`.
   - Render [`smb/apollo-smb.env.template`](./smb/apollo-smb.env.template) with the URL-encoded SMB password into `/etc/apollo-smb.env` (`root:wheel`, `0600`).
   - Install the mount script into a root-owned path so the root LaunchDaemon never executes a user-writable file:
     ```sh
     sudo mkdir -p /usr/local/libexec
     sudo install -o root -g wheel -m 755 hosts/apollo/scripts/mount-media.sh /usr/local/libexec/apollo-mount-media.sh
     sudo -u apollo mkdir -p /Users/apollo/media
     ```
4. **Install service configs & LaunchDaemons (as `daniel` with `sudo`):**
   - Place live `/Users/apollo/.config/forgejo-runner/config.yml` (`apollo:staff`, `0600`) from [`forgejo-runner/config.yml.template`](./forgejo-runner/config.yml.template).
   - Install non-secret plists (`0644`, `root:wheel`) and rendered `com.apollo.beszel.plist` (`0600`, `root:wheel`) into `/Library/LaunchDaemons/`:
     ```sh
     sudo install -o root -g wheel -m 644 hosts/apollo/launchd/com.apollo.mount-media.plist /Library/LaunchDaemons/
     sudo install -o root -g wheel -m 644 hosts/apollo/launchd/com.apollo.plex.plist /Library/LaunchDaemons/
     sudo install -o root -g wheel -m 644 hosts/apollo/launchd/com.apollo.forgejo-runner.plist /Library/LaunchDaemons/
     sudo install -o root -g wheel -m 644 hosts/apollo/launchd/com.apollo.multica.plist /Library/LaunchDaemons/
     sudo install -o root -g wheel -m 644 hosts/apollo/launchd/com.apollo.cleanup.plist /Library/LaunchDaemons/
     # Plus rendered com.apollo.beszel.plist (mode 600)
     ```
   - Bootstrap all services:
     ```sh
     for p in mount-media plex forgejo-runner multica beszel cleanup; do
       sudo launchctl bootstrap system "/Library/LaunchDaemons/com.apollo.${p}.plist"
     done
     ```
   - Claim the fresh Plex instance headlessly:
     ```sh
     sudo ./hosts/apollo/scripts/claim-plex.sh
     ```
   - Grant **Full Disk Access** to `/Applications/Plex Media Server.app` (one-time, as admin `daniel` via Screen Sharing: **System Settings → Privacy & Security → Full Disk Access** → `+` → `/Applications/Plex Media Server.app` → toggle ON), then restart Plex so the headless `LaunchDaemon` can read `/Users/apollo/media` without macOS TCC `kTCCServiceSystemPolicyNetworkVolumes` denials:
     ```sh
     sudo launchctl kickstart -k system/com.apollo.plex
     ```
5. **Harden macOS headless settings:**
   ```sh
   sudo ./hosts/apollo/scripts/harden-headless.sh
   # On M6 32 GB:
   # sudo XCODE_MAX_COMPILE_TASKS=8 ./hosts/apollo/scripts/harden-headless.sh
   ```
   On M6 32 GB, you can also raise `--max-concurrent-tasks` in [`launchd/com.apollo.multica.plist`](./launchd/com.apollo.multica.plist) from `1` to `2`–`4`.

## Operational Notes

- **macOS `audiomxd` headless spin-loop workaround:** On macOS 27.2.1 with zero console users logged in, `audiomxd` (`BTAudioRoutingRequest`) + `configd` can enter a spin-loop (~100% CPU + Unified Log flood). If observed, enable **System Settings → Users & Groups → Automatic login → `apollo`** into a stripped-down GUI (solid black wallpaper, no iCloud/Siri/widgets, `displaysleep 1`; `daniel` stays SSH-only).
- **Plex library guardrails:** Disable **Empty trash automatically after every scan** (protects metadata during NAS reboots), set **Generate video preview thumbnails** to **Never**, schedule Butler maintenance `01:00–03:30` (clear of `com.apollo.cleanup` at Sunday `04:00`), and keep **DLNA** disabled.
- **Beszel alerts:** Swap > 2 GB, `/` disk > 80%, RAM > 85%, sustained Load > 4.
