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

# Turn Android system animations on or off on the connected device
alias enable_animations="$BASH_PROFILE_SCRIPTS/animations.sh enable"
alias disable_animations="$BASH_PROFILE_SCRIPTS/animations.sh disable"

# Show or hide touch indicators on the connected device
alias enable_touches='adb shell settings put system show_touches 1'
alias disable_touches='adb shell settings put system show_touches 0'

# --- General ----------------------------------------------------------------

alias gs='git status'
alias edit_profile='code ~/.zshrc'
alias source_profile='source ~/.zshrc'

# --- Tab completion ---------------------------------------------------------
# Start zsh's completion system if nothing (such as oh-my-zsh) has yet.
if (( ! $+functions[compdef] )); then
  autoload -Uz compinit && compinit
fi

# Complete the serials of devices adb reports as ready; pass --all to offer it too.
_bash_profile_adb_serials() {
  local -a entries
  local line serial state details
  if [[ "$1" == --all ]]; then
    entries+=('--all:every connected device')
  fi
  if (( $+commands[adb] )); then
    for line in ${(f)"$(adb devices -l 2>/dev/null)"}; do
      read -r serial state details <<< "$line"
      [[ "$state" == device ]] || continue
      # Escape colons (e.g. 192.168.1.5:5555) so _describe keeps the full serial.
      entries+=("${serial//:/\\:}:$details")
    done
  fi
  (( ${#entries} )) || { _message 'no ready devices'; return 1; }
  _describe -t devices 'device' entries
}

# screen_record [name[.mp4]] [device-serial] [seconds: 1-180]
_bash_profile_screen_record() {
  local -a seconds=(10 30 60 120 '180:the maximum and default')
  case $CURRENT in
    2) _message 'file name (.mp4 is added)' ;;
    3) _bash_profile_adb_serials ;;
    4) _describe -t seconds 'seconds (any of 1-180)' seconds ;;
  esac
}

# snap_screen [name[.png]] [device-serial|--all]
_bash_profile_snap_screen() {
  case $CURRENT in
    2) _message 'file name (.png is added)' ;;
    3) _bash_profile_adb_serials --all ;;
  esac
}

# Register for the alias names and for the script names the aliases expand to.
compdef _bash_profile_screen_record screen_record screen_record.sh
compdef _bash_profile_snap_screen snap_screen snap_screen.sh
