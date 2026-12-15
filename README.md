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

### `enable_animations` / `disable_animations`

Sets the device's window, transition, and animator duration scales to 1 (on)
or 0 (off). Turning animations off is useful before running UI tests. Works on
the single connected device; with several connected, set `ANDROID_SERIAL` to
pick one.

```bash
disable_animations
ANDROID_SERIAL=emulator-5554 enable_animations
```

### `enable_touches` / `disable_touches`

Shows or hides a dot wherever you touch the screen, which makes taps visible in
screen recordings. Like the animation commands, set `ANDROID_SERIAL` when more
than one device is connected.

### General aliases

| Alias | Runs |
|---|---|
| `gs` | `git status` |
| `edit_profile` | `code ~/.zshrc` (opens it in VS Code) |
| `source_profile` | `source ~/.zshrc` (reloads it in the current shell) |

## Tab completion

All commands complete by name. `screen_record` and `snap_screen` also complete
their arguments:

- the device serial argument lists the devices `adb` reports as ready
  (plus `--all` for `snap_screen`)
- the `screen_record` duration suggests 10, 30, 60, 120, or 180 seconds

The `.zshrc` starts zsh's completion system (`compinit`) itself if nothing such
as oh-my-zsh has already done so.

## Layout

```
.zshrc                     aliases for the scripts below
scripts/
  screen_record.sh         zsh
  snap_screen.sh           zsh
  launch-android.sh        bash
  animations.sh            bash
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
