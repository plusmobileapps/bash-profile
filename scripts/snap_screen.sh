#!/usr/bin/env zsh
# Take screenshots of one or more Android devices and save them on the Mac.
# Note: this script uses zsh syntax (emulate, 1-based arrays), so it runs
# under zsh regardless of the .sh extension.

# Capture to the Mac: snap_screen [name[.png]] [device-serial|--all]
snap_screen() {
  emulate -L zsh
  if (( $# > 2 )); then
    printf 'Usage: snap_screen [name[.png]] [device-serial|--all]\n' >&2
    return 2
  fi
  local dir="$HOME/Pictures/android-screenshots"
  local name="${1:-screenshot-$(date -u +%Y-%m-%dT%H-%M-%SZ)}"
  local target="${2:-}" output serial state details reply safe_serial file stem
  local -a serials labels checked
  local i count selected failures=0 suffix
  case "$name" in
    */*) printf 'Please provide a filename, without a directory.\n' >&2; return 2 ;;
    *.png) ;;
    *) name="$name.png" ;;
  esac
  command -v adb >/dev/null 2>&1 || { printf 'adb is required on PATH.\n' >&2; return 1; }
  command -v android >/dev/null 2>&1 || { printf 'android is required on PATH.\n' >&2; return 1; }
  output=$(adb devices -l) || return 1
  while read -r serial state details; do
    [[ -z "$serial" || "$serial" == List ]] && continue
    if [[ "$state" == device ]]; then
      serials+=("$serial")
      labels+=("$serial  $details")
      checked+=(0)
    elif [[ "$state" == offline || "$state" == unauthorized || "$state" == no ]]; then
      printf 'Skipping %s: %s %s\n' "$serial" "$state" "$details" >&2
    fi
  done <<< "$output"
  count=${#serials[@]}
  if (( count == 0 )); then
    printf 'No ready devices. Start an emulator or connect and authorize a device.\n' >&2
    return 1
  fi

  if [[ "$target" == --all ]]; then
    for (( i=1; i<=count; i++ )); do checked[i]=1; done
  elif [[ -n "$target" ]]; then
    selected=0
    for (( i=1; i<=count; i++ )); do
      if [[ "${serials[i]}" == "$target" ]]; then checked[i]=1; selected=1; fi
    done
    if (( ! selected )); then printf 'Device is not ready or connected: %s\n' "$target" >&2; return 1; fi
  elif (( count == 1 )); then
    checked[1]=1
  else
    while true; do
      printf '\nSelect devices for screenshots:\n'
      selected=0
      for (( i=1; i<=count; i++ )); do
        if (( checked[i] )); then state=x; (( selected += 1 )); else state=' '; fi
        printf '  %d) [%s] %s\n' "$i" "$state" "${labels[i]}"
      done
      printf '\nNumber: toggle a device | a: select all | n: clear | Enter: capture | q: cancel\n> '
      IFS= read -r reply || return 1
      case "$reply" in
        q|Q) printf 'Cancelled.\n'; return 0 ;;
        a|A) for (( i=1; i<=count; i++ )); do checked[i]=1; done ;;
        n|N) for (( i=1; i<=count; i++ )); do checked[i]=0; done ;;
        '')
          if (( selected > 0 )); then break; fi
          printf 'Select at least one device.\n'
          ;;
        *)
          # Compare strings instead of evaluating user input as arithmetic.
          selected=0
          for (( i=1; i<=count; i++ )); do
            if [[ "$reply" == "$i" ]]; then checked[i]=$(( 1 - checked[i] )); selected=1; break; fi
          done
          (( selected )) || printf 'Enter a listed number, a, n, Enter, or q.\n'
          ;;
      esac
    done
  fi

  mkdir -p "$dir" || return 1
  for (( i=1; i<=count; i++ )); do
    (( checked[i] )) || continue
    serial=${serials[i]}
    stem=${name%.png}
    if (( count > 1 )) || [[ "$target" == --all ]]; then
      safe_serial=${serial//[^a-zA-Z0-9._-]/_}
      stem="$stem-$safe_serial"
    fi
    file="$dir/$stem.png"
    suffix=2
    while [[ -e "$file" ]]; do
      file="$dir/$stem-$suffix.png"
      (( suffix += 1 ))
    done
    printf '\nCapturing %s...\n' "$serial"
    if android screen capture "--device=$serial" "--output=$file"; then
      printf 'Saved to %s\n' "$file"
    else
      printf 'Screenshot failed for %s; continuing with remaining devices.\n' "$serial" >&2
      (( failures += 1 ))
    fi
  done
  (( failures == 0 ))
}

snap_screen "$@"
