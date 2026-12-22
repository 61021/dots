# dots

Arch + Hyprland dotfiles, managed as a detached git dir over `$HOME`.

## How it works

- The git dir lives at `~/.dots.git`, the work tree is `$HOME`. Plain `git`
  never discovers it; all interaction goes through the `dots` fish function
  ([.config/fish/conf.d/dots.fish](.config/fish/conf.d/dots.fish)).
- [.gitignore](.gitignore) ignores everything (`/*`) and explicitly
  allow-lists what gets tracked.
- A gitleaks pre-push hook ([.config/git-hooks/pre-push](.config/git-hooks/pre-push))
  scans every outgoing commit for secrets.
- No font files, no vendored blobs: everything installable comes from the
  package lists in [.config/packages](.config/packages) (`repo.txt` = explicit
  native, `aur.txt` = explicit AUR). Regenerate them with the `pkgsync` fish
  function.

## What's here

Hyprland, Quickshell (bar, Quick settings, date menu, notifications, app
launcher, password prompts), kitty, fish, neovim, rofi (clipboard and
wallpaper pickers),
btop, mpv, GTK/Qt theming, fontconfig (IBM Plex + JetBrainsMono Nerd Font,
Arabic → IBM Plex Sans Arabic), and assorted scripts under `stuff/scripts`.

## New machine

```fish
git clone --no-checkout https://github.com/61021/dots.git ~/.dots.tmp
mv ~/.dots.tmp/.git ~/.dots.git; rm -rf ~/.dots.tmp
git --git-dir=$HOME/.dots.git --work-tree=$HOME config core.worktree $HOME
git --git-dir=$HOME/.dots.git --work-tree=$HOME config core.hooksPath '~/.config/git-hooks'
git --git-dir=$HOME/.dots.git --work-tree=$HOME checkout main
paru -S --needed - < ~/.config/packages/repo.txt
paru -S --needed - < ~/.config/packages/aur.txt
```

`checkout` refuses to overwrite existing files; move them aside first.

## Laptop controls

Run `kw help` for the full command list. `kw doctor` checks local status without
changing anything. `kw services`, `kw logs kw-game-power`, `kw power`, and
`kw media` show the current services, logs, power state, and download guard queue.
When the network guard blocks downloads during startup, it can interrupt service
conditions. Check the guard event and pending list before restarting anything.

- `kw controller` summarizes this boot's DS4 Bluetooth CRC errors by connection.
  Connect the pad, run `kw controller 30` and move both sticks. Compare Bluetooth
  with the USB receiver or cable. Zero DS4 errors on USB does not test Bluetooth.
- The first Quickshell unlock requires a password. After successful PAM authentication,
  the two configured controllers can use hold-Home on subsequent locks. Configuration
  reloads preserve that state; a full shell restart requires a password again.
- `kw shell edit NAME` copies the desktop shell and prints the folder to edit. `kw shell
  apply NAME` compiles the copy, swaps it in, and puts the old files back if it fails to
  load. It refuses while the screen is locked or a password prompt is open. `kw shell
  undo` takes back the last apply; `kw shell help` lists the rest.
- `kw update` runs an interactive Arch/AUR upgrade. `kw packages` checks the rebuild
  lists; `kw packages sync` regenerates them and shows the changes for review.
- `kw backup` starts the existing Restic backup. `kw restore` lists cloud snapshots;
  `kw restore SNAPSHOT_ID` extracts and verifies one in a new private directory under
  home, never over live files. Check available space and network usage first.

### Settings and Control Center

`Super+I` or `kw settings` opens Settings: Wi-Fi, Bluetooth, Audio, Displays and
VPN. `kw settings wifi`, `bt`, `audio`, `display` or `vpn` go straight to a page. `Super+A` opens Control Center. Click the battery for charging, refresh
rate and power controls. Click the speaker to mute; the arrow opens the mixer.
Hold any tile to arrange, hide or add controls. The layout is still in
[quick-tiles.json](.config/quickshell/quick-tiles.json). Besides
the default eight there are Do not disturb, Caffeine, Phone, Screenshot and Clipboard
tiles. The output preference and app banner preferences live under
`~/.local/state/kw/`, not in this repository.

`Super+C` opens notification search. Click a stack to expand, right-click to pin
the app for the shell session,. Clear
skips pinned apps and uses the current filter. `kw dnd 30`, `kw dnd 60` and
`kw dnd game` pause banners for a timer or an active Steam session. Critical
alerts still appear. Middle-click the now-playing chip to pause.

The capture tile uses Hyprshot and the desktop screen-sharing portal. Choose a
source to record silent WebM video through PipeWire and GStreamer; use the bar
chip or capture tile to stop. Files go to `~/stuff/screenshots`.

### Steam profiles

Edit [games.conf](.config/kw/games.conf) as `AppID tier title`. The service reads it
while playing. `light` selects power saver, `standard` selects balanced (also the
default), and `aaa` selects performance. `kw gaming` shows the table and running
games; `kw gaming 413150 292030` previews the highest profile for a combination.
On suitable AC, the service waits one poll for ASUS power switching, then applies
the game profile. Manual changes take priority until unplugging or ending the
session. Battery and small USB-C chargers keep their normal power policies.

Power profiles work automatically. For GPU preference, use
`/home/khaled/.local/bin/kw gaming run %command%` in an individual game's Steam
launch options. Light games prefer AMD; AAA games prefer NVIDIA on suitable AC.
Standard games keep their original GPU environment. Preserve existing launch options.

`Super+Shift+G`, `kw overlay` or holding Back during a game opens the game
overlay. Outside a game, hold Back and choose Game overlay. Use D-pad, A and B.
The overlay cycles profiles, caps, audio and display choices for the running game. Overrides in
`~/.local/state/kw/games/APPID` take precedence over the table. FPS limits and
MangoHud require the Steam wrapper above and take effect on relaunch. GPU device
indicators describe open device handles, not measured utilization. Create
`~/.local/state/kw/game-manual` to turn the automatic Steam watcher off, and delete it
to turn it back on; manual desktop effects are separate.
