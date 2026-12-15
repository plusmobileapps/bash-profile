# bash-profile

A zsh profile with helper scripts for Android development on macOS: recording
the screen, taking screenshots, and launching emulators.

## Setup

Clone the repo, then either link its `.zshrc` as your own:

```bash
ln -s ~/development/bash-profile/.zshrc ~/.zshrc
```

or load it from your existing `~/.zshrc`:

```bash
source ~/development/bash-profile/.zshrc
```

The `.zshrc` finds the repo's location by itself, even through a symlink, so
the repo can live anywhere. Open a new terminal afterwards for the aliases to
take effect.

If your shell config already defines functions with the same names
(`screen_record`, `snap_screen`), remove them so only one version is used.

## Requirements

- macOS with zsh (the default shell)
- [`adb`](https://developer.android.com/tools/adb) on `PATH`, for `screen_record` and `snap_screen`
- `python3` on `PATH`, for `screen_record` (checks that the saved MP4 is complete)
- The Google Android CLI (`android`) on `PATH`, for `snap_screen` and `launch_android`

## Commands

### `screen_record [name[.mp4]] [device-serial] [seconds]`

Records the screen of a connected Android device or emulator. Press **Ctrl+C**
to stop early; the recording is still finalized and saved. The limit is 1–180
seconds; the default is 180.

- Saves to `~/Movies/android-screen-recording/`
- The default name is `screen-record-<UTC timestamp>.mp4`
- With several devices connected and no serial given, you're asked which one
  to record, and the serial is added to the filename
- An existing file is never overwritten: `-2`, `-3`, … is added to the name
- The downloaded file is checked to be a complete MP4 before it is saved. If
  anything fails, the copy on the device is kept and its path is printed

```bash
screen_record                         # record the only connected device
screen_record login-flow              # saves login-flow.mp4
screen_record demo emulator-5554 30   # record emulator-5554 for 30 seconds
```

### `snap_screen [name[.png]] [device-serial|--all]`

Takes a screenshot of one or more Android devices and saves it on the Mac.

- Saves to `~/Pictures/android-screenshots/`
- The default name is `screenshot-<UTC timestamp>.png`
- With several devices connected and no serial given, you get a checklist:
  type a number to select or deselect a device, `a` for all, `n` for none,
  Enter to capture, `q` to cancel
- With several devices, each file name includes the device serial
- An existing file is never overwritten

```bash
snap_screen                        # screenshot the only connected device
snap_screen home                   # saves home.png
snap_screen home emulator-5554     # a specific device
snap_screen release-check --all    # every connected device
```

### `launch_android`

An interactive menu that lists your Android virtual devices and starts the one
you pick in one of these modes:

1. Normal (resume from the saved snapshot, with a window)
2. Cold boot (with a window)
3. Headless (no window)
4. Cold boot and headless

Enter `r` to refresh the list, `b` to go back, or `q` to quit. Quitting leaves
any emulators you started running. Set `ANDROID_CLI` to use an `android`
executable that isn't on `PATH`. Runs under bash (including macOS's built-in
Bash 3.2).

## Secrets with Bitwarden

Don't `export` API keys and passwords in `~/.zshrc`. Every program started
from the shell inherits them, including AI coding agents, and a stray `env`
or log prints them. Keep them in Bitwarden instead, and pass them to one
command at a time with `bw_run`.

### One-time setup

```bash
brew install bitwarden-cli
bw login            # once per machine; for EU or self-hosted, run `bw config server <url>` first
```

Put each secret in your vault. A Login item's password field works for a
single value, a Secure Note's notes field for multi-line values such as a
`.p8` key, and custom fields for extra values on the same item.

### Commands

| Command | What it does |
| --- | --- |
| `bw_unlock` | Unlocks the vault for this terminal and syncs it |
| `bw_lock` | Locks the vault and forgets the session |
| `bw_secret <item>[#field]` | Prints one secret (needs `bw_unlock` first) |
| `bw_run [-p profile]... [VAR=item[#field]]... -- cmd` | Runs `cmd` with the secrets set in its environment only, unlocking first if needed |
| `bw_profiles` | Lists your profiles |

`<item>` is an item name or ID; use the ID if two items share a name.
`<field>` is `password` (default), `username`, `notes`, `totp`, `uri`, or the
name of a custom field.

```bash
bw_run SENTRY_AUTH_TOKEN=sentry -- sentry-cli releases list
bw_run -p fastlane -- bundle exec fastlane beta
```

### Profiles

A profile is a file in `~/.config/bw-env/` (or `$BW_ENV_DIR`) that maps
variables to vault items. It holds item names, not secrets, so it's safe to
keep in a dotfiles repo. Example `~/.config/bw-env/fastlane`:

```
# fastlane release secrets
MATCH_PASSWORD=fastlane match
APP_STORE_CONNECT_API_KEY_KEY_ID=App Store Connect API#Key ID
APP_STORE_CONNECT_API_KEY_ISSUER_ID=App Store Connect API#Issuer ID
APP_STORE_CONNECT_API_KEY_KEY=App Store Connect API#notes
```

### How this protects against AI agents

The session key from `bw_unlock` is stored in a shell variable that isn't
exported. Programs you start from the terminal, Claude Code included, can't
see it, so they can't read your vault. `bw_run` exports secrets only inside
a subshell for the one command you give it. Don't run `bw_run ... -- claude`:
that hands the secrets to the agent.

## Layout

```
.zshrc                     aliases for the scripts below
zsh/
  bitwarden.zsh            Bitwarden secret helpers (sourced by .zshrc)
scripts/
  screen_record.sh         zsh
  snap_screen.sh           zsh
  launch-android.sh        bash
```

`screen_record.sh` and `snap_screen.sh` use zsh syntax and run under zsh
despite the `.sh` extension.

### Adding a script

1. Put an executable script in `scripts/` with a shebang line
   (`#!/usr/bin/env zsh` or `#!/usr/bin/env bash`), then run `chmod +x` on it.
2. Add an alias for it to `.zshrc`:

   ```zsh
   alias my_command="$BASH_PROFILE_SCRIPTS/my_command.sh"
   ```

## License

[Apache License 2.0](LICENSE)
