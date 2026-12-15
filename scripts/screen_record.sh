#!/usr/bin/env zsh
# Record an Android device screen over adb and save the MP4 locally.
# Note: this script uses zsh syntax (emulate, <1-180> ranges, 1-based arrays),
# so it runs under zsh regardless of the .sh extension.

# Record video: screen_record [name[.mp4]] [device-serial] [seconds: 1-180]
# Run in a subshell so signal handlers and variables stay local to this call.
screen_record() (
  emulate -L zsh
  if (( $# > 3 )); then
    printf 'Usage: screen_record [name[.mp4]] [device-serial] [seconds: 1-180]\n' >&2
    return 2
  fi
  local dir="$HOME/Movies/android-screen-recording"
  local name="${1:-screen-record-$(date -u +%Y-%m-%dT%H-%M-%SZ)}"
  local target="${2:-}" duration="${3:-180}"
  local output serial state details reply remote file stem temp='' safe_serial pid_file
  local recorder_job stop_requested=0
  local -a serials labels
  local i count suffix=2 record_rc
  case "$name" in
    */*) printf 'Please provide a filename without a directory.\n' >&2; return 2 ;;
    *.mp4) ;;
    *) name="$name.mp4" ;;
  esac
  # Reject expressions and oversized values before arithmetic evaluation.
  if [[ "$duration" != <1-180> ]]; then
    printf 'Duration must be a whole number from 1 to 180 seconds.\n' >&2
    return 2
  fi
  command -v adb >/dev/null 2>&1 || { printf 'adb is required on PATH.\n' >&2; return 1; }
  command -v python3 >/dev/null 2>&1 || { printf 'python3 is required to validate the MP4.\n' >&2; return 1; }
  output=$(adb devices -l) || return 1
  while read -r serial state details; do
    [[ -z "$serial" || "$serial" == List ]] && continue
    if [[ "$state" == device ]]; then
      serials+=("$serial")
      labels+=("$serial  $details")
    elif [[ "$state" == offline || "$state" == unauthorized || "$state" == no ]]; then
      printf 'Skipping %s: %s %s\n' "$serial" "$state" "$details" >&2
    fi
  done <<< "$output"
  count=${#serials[@]}
  if (( count == 0 )); then printf 'No ready devices connected.\n' >&2; return 1; fi
  if [[ -n "$target" ]]; then
    serial=''
    for (( i=1; i<=count; i++ )); do
      if [[ "${serials[i]}" == "$target" ]]; then serial=$target; break; fi
    done
    if [[ -z "$serial" ]]; then printf 'Device is not ready or connected: %s\n' "$target" >&2; return 1; fi
  elif (( count == 1 )); then
    serial=${serials[1]}
  else
    printf '\nChoose one device to record:\n'
    for (( i=1; i<=count; i++ )); do printf '  %d) %s\n' "$i" "${labels[i]}"; done
    serial=''
    while [[ -z "$serial" ]]; do
      printf 'Device number (q to cancel): '
      IFS= read -r reply || return 1
      [[ "$reply" == [qQ] ]] && { printf 'Cancelled.\n'; return 0; }
      for (( i=1; i<=count; i++ )); do
        if [[ "$reply" == "$i" ]]; then serial=${serials[i]}; break; fi
      done
      [[ -n "$serial" ]] || printf 'Enter a listed number or q.\n'
    done
  fi

  mkdir -p "$dir" || return 1
  stem=${name%.mp4}
  if (( count > 1 )); then
    safe_serial=${serial//[^a-zA-Z0-9._-]/_}
    stem="$stem-$safe_serial"
  fi
  remote="/data/local/tmp/screen-record-$(date -u +%Y%m%dT%H%M%SZ)-$$-$RANDOM.mp4"
  pid_file="$remote.pid"
  _screen_record_stop() {
    (( stop_requested )) && return 0
    printf '\nStopping the device recorder; waiting for MP4 finalization...\n'
    # Only signal the recorder launched by this invocation, not other recordings.
    if adb -s "$serial" shell "if [ -s '$pid_file' ]; then kill -2 \$(cat '$pid_file'); else exit 1; fi"; then
      stop_requested=1
    else
      printf 'Could not signal the recorder. Retry Ctrl+C or wait for the time limit.\n' >&2
    fi
  }
  printf '\nRecording %s for up to %s seconds. Press Ctrl+C to stop and save.\n' "$serial" "$duration"
  trap '_screen_record_stop' INT
  # Keep the transport alive on Ctrl+C. The trap signals the remote recorder,
  # while the remote shell waits for it to close the MP4 before adb returns.
  (
    trap '' INT
    exec adb -s "$serial" shell "screenrecord --verbose --time-limit '$duration' '$remote' & recorder_pid=\$!; printf '%s\\n' \"\$recorder_pid\" > '$pid_file'; wait \"\$recorder_pid\"; recorder_rc=\$?; rm -f '$pid_file'; exit \"\$recorder_rc\""
  ) </dev/null &
  recorder_job=$!
  while true; do
    wait "$recorder_job"
    record_rc=$?
    # A handled Ctrl+C can interrupt wait while adb is still running.
    kill -0 "$recorder_job" 2>/dev/null || break
  done
  # No changes to the caller's traps: this function runs in a subshell.
  trap - INT

  if ! adb -s "$serial" shell test -s "$remote"; then
    printf 'No nonempty recording could be found (recording exit code %s).\n' "$record_rc" >&2
    printf 'If the device disconnected, reconnect and check: %s\n' "$remote" >&2
    return 1
  fi
  if (( record_rc != 0 && record_rc != 130 )); then
    printf 'Recorder exited with code %s; attempting to save the available video.\n' "$record_rc" >&2
  fi
  printf 'Downloading recording...\n'
  if ! temp=$(mktemp "$dir/.screen-record.XXXXXX"); then
    printf 'Could not create a local download file. Device copy retained: %s\n' "$remote" >&2
    return 1
  fi
  trap '[[ -z "$temp" ]] || rm -f -- "$temp"' EXIT
  if ! adb -s "$serial" pull "$remote" "$temp" || [[ ! -s "$temp" ]]; then
    printf 'Download failed. The device copy was kept. Retry with:\n' >&2
    printf '  adb -s %q pull %q %q\n' "$serial" "$remote" "$dir/$stem.mp4" >&2
    return 1
  fi
  # A successful pull only verifies transport. Check finalized MP4 structure too.
  if ! python3 - "$temp" <<'PY'
import struct
import sys
from pathlib import Path

path = Path(sys.argv[1])
length = path.stat().st_size
position = 0
boxes = set()
try:
    with path.open("rb") as video:
        while position < length:
            video.seek(position)
            header = video.read(8)
            if len(header) != 8:
                raise ValueError("incomplete MP4 box header")
            size, kind = struct.unpack(">I4s", header)
            header_size = 8
            if size == 1:
                extended = video.read(8)
                if len(extended) != 8:
                    raise ValueError("incomplete extended MP4 box header")
                size = struct.unpack(">Q", extended)[0]
                header_size = 16
            elif size == 0:
                size = length - position
            if size < header_size or position + size > length:
                raise ValueError("unfinished or truncated MP4 box")
            boxes.add(kind)
            position += size
    if not {b"ftyp", b"mdat", b"moov"}.issubset(boxes):
        raise ValueError("missing MP4 metadata or video data")
except (OSError, ValueError, struct.error) as error:
    print(f"MP4 validation failed: {error}", file=sys.stderr)
    sys.exit(1)
PY
  then
    printf 'Recording is incomplete. Device copy retained: %s\n' "$remote" >&2
    return 1
  fi
  file="$dir/$stem.mp4"
  while [[ -e "$file" ]]; do
    file="$dir/$stem-$suffix.mp4"
    (( suffix += 1 ))
  done
  if ! mv -- "$temp" "$file"; then
    printf 'Could not save locally. Device copy retained: %s\n' "$remote" >&2
    return 1
  fi
  temp=''
  printf 'Saved to %s\n' "$file"
  if ! adb -s "$serial" shell rm -f "$remote"; then
    printf 'Video saved locally, but could not remove device copy: %s\n' "$remote" >&2
  fi
  return 0
)

screen_record "$@"
