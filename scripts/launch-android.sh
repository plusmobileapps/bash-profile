#!/usr/bin/env bash
# Interactive AVD launcher; compatible with macOS Bash 3.2+.
set -u

usage() {
  cat <<'HELP'
Usage: bash launch-android.sh

Choose an existing Android emulator, then a launch mode.
Requires the Google Android CLI (android) on PATH.
To create a device, see: android emulator create --help
Optional: set ANDROID_CLI to the path of your android executable.
Quitting leaves running emulators running.
HELP
}
case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  '') ;;
  *) usage >&2; exit 2 ;;
esac
if [ "$#" -gt 0 ]; then usage >&2; exit 2; fi

android_cli=${ANDROID_CLI:-android}
if ! command -v "$android_cli" >/dev/null 2>&1; then
  printf 'Cannot find Android CLI: %s\nAdd it to PATH or set ANDROID_CLI.\n' "$android_cli" >&2
  exit 1
fi
trap 'printf "\nLauncher interrupted. Check device status before retrying.\n"; exit 130' INT

while :; do
  printf '\nLoading Android virtual devices...\n'
  if ! device_output=$("$android_cli" emulator list); then
    printf 'Could not list devices. Check the CLI error above.\n' >&2
    exit 1
  fi
  # CLI output contains one AVD name per line. Preserve literal characters.
  devices=()
  while IFS= read -r name; do
    name=${name%$'\r'}
    [ -n "$name" ] && devices+=("$name")
  done <<< "$device_output"

  if [ "${#devices[@]}" -eq 0 ]; then
    printf 'No virtual devices found. Create one with:\n  android emulator create --help\n'
  else
    printf '\nAndroid emulators\n'
    index=1
    for name in ${devices[@]+"${devices[@]}"}; do
      printf '  %d) %s\n' "$index" "$name"
      index=$((index + 1))
    done
  fi
  printf '  r) Refresh\n  q) Quit\n'

  selected=''
  while :; do
    printf '\nChoose a device: '
    if ! IFS= read -r choice; then printf '\n'; exit 0; fi
    case "$choice" in
      q|Q) exit 0 ;;
      r|R) break ;;
    esac
    index=1
    for name in ${devices[@]+"${devices[@]}"}; do
      if [ "$choice" = "$index" ]; then selected=$name; break; fi
      index=$((index + 1))
    done
    [ -n "$selected" ] && break
    printf 'Enter a listed number, r, or q.\n'
  done
  [ -n "$selected" ] || continue

  printf '\nLaunch %s\n' "$selected"
  printf '  1) Normal (saved snapshot, with window)\n  2) Cold boot (skip snapshot, with window)\n  3) Headless (no window)\n  4) Cold boot + headless\n  b) Back\n'
  flags=()
  while :; do
    printf '\nLaunch mode [1]: '
    if ! IFS= read -r mode; then printf '\n'; exit 0; fi
    case "$mode" in
      ''|1) break ;;
      2) flags=(--cold); break ;;
      3) flags=(--headless); break ;;
      4) flags=(--cold --headless); break ;;
      b|B) break ;;
      q|Q) exit 0 ;;
      *) printf 'Enter 1, 2, 3, 4, b, or q.\n' ;;
    esac
  done
  case "$mode" in b|B) continue ;; esac

  printf '\nStarting %s; waiting for the emulator to be ready...\n' "$selected"
  # This empty-array expansion also works with nounset on macOS Bash 3.2.
  if "$android_cli" emulator start ${flags[@]+"${flags[@]}"} "$selected"; then
    printf '\n%s is ready.\n' "$selected"
  else
    printf '\nCould not start %s. Check the CLI error above.\n' "$selected" >&2
  fi
done
