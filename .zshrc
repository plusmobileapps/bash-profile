# Shell profile for this repo.
# Use it by symlinking:  ln -s /path/to/bash-profile/.zshrc ~/.zshrc
# or sourcing it from an existing ~/.zshrc:  source /path/to/bash-profile/.zshrc

# Absolute path to this repo, resolved through any symlink to this file.
export BASH_PROFILE_DIR="${${(%):-%x}:A:h}"
BASH_PROFILE_SCRIPTS="$BASH_PROFILE_DIR/scripts"

# --- Script aliases ---------------------------------------------------------
# Each script lives in scripts/ and is run directly (it carries its own shebang).

# Record an Android screen: screen_record [name[.mp4]] [device-serial] [seconds: 1-180]
alias screen_record="$BASH_PROFILE_SCRIPTS/screen_record.sh"

# Screenshot Android devices to the Mac: snap_screen [name[.png]] [device-serial|--all]
alias snap_screen="$BASH_PROFILE_SCRIPTS/snap_screen.sh"

# Pick an Android emulator and launch mode interactively: launch_android
alias launch_android="$BASH_PROFILE_SCRIPTS/launch-android.sh"

# --- Secrets ----------------------------------------------------------------
# Bitwarden-backed secrets: bw_unlock, bw_lock, bw_secret, bw_run, bw_profiles.
source "$BASH_PROFILE_DIR/zsh/bitwarden.zsh"
