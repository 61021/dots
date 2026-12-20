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
- `kw update` runs an interactive Arch/AUR upgrade. `kw packages` checks the rebuild
  lists; `kw packages sync` regenerates them and shows the changes for review.
- `kw backup` starts the existing Restic backup. `kw restore` lists cloud snapshots;
  `kw restore SNAPSHOT_ID` extracts and verifies one in a new private directory under
  home, never over live files. Check available space and network usage first.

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
Standard games keep their original environment. Preserve existing launch options.
