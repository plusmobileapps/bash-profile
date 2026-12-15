# Bitwarden-backed secrets for the shell.
#
# Secrets stay in your Bitwarden vault and are handed to one command at a
# time, instead of being exported into every process (and every AI agent)
# from ~/.zshrc.
#
#   bw_unlock                         unlock the vault for this terminal
#   bw_lock                           lock the vault and forget the session
#   bw_secret <item>[#field]          print one secret
#   bw_run [-p profile]... [VAR=item[#field]]... -- <command> [args...]
#                                     run a command with secrets in its env
#   bw_profiles                       list profiles in $BW_ENV_DIR
#
# <item> is a Bitwarden item name or ID (IDs never collide). <field> is
# password (default), username, notes, totp, uri, or the name of a custom
# field on the item.
#
# The session key is kept in a shell variable that is NOT exported, so
# programs started from this shell (including AI coding agents) cannot use
# it to read your vault. Only the `bw` calls made by these functions get it.

: ${BW_ENV_DIR:="$HOME/.config/bw-env"}
typeset -g _BW_SESSION

# Run the Bitwarden CLI with this shell's session key, for that call only.
_bw() {
  BW_SESSION="$_BW_SESSION" command bw "$@"
}

_bw_status() {
  _bw status 2>/dev/null | command python3 -c \
    'import json,sys; print(json.load(sys.stdin).get("status", ""))' 2>/dev/null
}

bw_unlock() {
  if ! command -v bw >/dev/null; then
    print -u2 "bw: Bitwarden CLI not found. Install it with: brew install bitwarden-cli"
    return 127
  fi
  case "$(_bw_status)" in
    unlocked)
      return 0 ;;
    unauthenticated)
      print -u2 "bw: not logged in. Run 'bw login' once, then bw_unlock."
      return 1 ;;
  esac
  local key
  key="$(command bw unlock --raw)" || return 1
  [[ -n "$key" ]] || return 1
  _BW_SESSION="$key"
  _bw sync >/dev/null 2>&1 || print -u2 "bw: sync failed, using the cached vault"
}

bw_lock() {
  _BW_SESSION=""
  command bw lock >/dev/null 2>&1
  print -u2 "bw: vault locked"
}

# bw_secret <item>[#field]
# Does not unlock by itself, since it is usually called inside $(...), where
# the session would be lost. Run bw_unlock first, or use bw_run.
bw_secret() {
  if [[ $# -ne 1 ]]; then
    print -u2 "usage: bw_secret <item>[#field]"
    return 2
  fi
  if [[ -z "$_BW_SESSION" ]]; then
    print -u2 "bw: vault is locked. Run bw_unlock first."
    return 1
  fi
  local item="${1%%\#*}" field=password
  [[ "$1" == *\#* ]] && field="${1#*\#}"
  case "$field" in
    password|username|notes|totp|uri)
      _bw get "$field" "$item" ;;
    *)
      _bw get item "$item" | BW_FIELD="$field" command python3 -c '
import json, os, sys
name = os.environ["BW_FIELD"]
item = json.load(sys.stdin)
for f in item.get("fields") or []:
    if f.get("name") == name:
        sys.stdout.write(f.get("value") or "")
        sys.exit(0)
sys.stderr.write("bw: item has no field named %r\n" % name)
sys.exit(1)' ;;
  esac
}

bw_profiles() {
  [[ -d "$BW_ENV_DIR" ]] || { print -u2 "bw: no profiles in $BW_ENV_DIR"; return 1; }
  print -l "$BW_ENV_DIR"/*(N:t)
}

# bw_run [-p profile]... [VAR=item[#field]]... -- command [args...]
# A profile is a file in $BW_ENV_DIR with one VAR=item[#field] per line
# (blank lines and # comments allowed). It holds item names, not secrets.
bw_run() {
  setopt localoptions extendedglob
  local -a specs
  local line
  while (( $# )); do
    case "$1" in
      --) shift; break ;;
      -p)
        local file="$BW_ENV_DIR/$2"
        if [[ -z "$2" || ! -f "$file" ]]; then
          print -u2 "bw_run: no profile '$2' in $BW_ENV_DIR"
          return 2
        fi
        while IFS= read -r line || [[ -n "$line" ]]; do
          line="${line##[[:space:]]#}"; line="${line%%[[:space:]]#}"
          [[ -z "$line" || "$line" == \#* ]] && continue
          specs+=("$line")
        done < "$file"
        shift 2 ;;
      *=*) specs+=("$1"); shift ;;
      *)
        print -u2 "bw_run: expected -p profile, VAR=item, or --, got '$1'"
        return 2 ;;
    esac
  done
  if (( $# == 0 )); then
    print -u2 "usage: bw_run [-p profile]... [VAR=item[#field]]... -- command [args...]"
    return 2
  fi

  bw_unlock || return 1

  local spec var value
  local -a assignments
  for spec in "${specs[@]}"; do
    var="${spec%%=*}"
    if [[ ! "$var" =~ '^[A-Za-z_][A-Za-z0-9_]*$' ]]; then
      print -u2 "bw_run: bad variable name '$var'"
      return 2
    fi
    value="$(bw_secret "${spec#*=}")" || {
      print -u2 "bw_run: could not read ${spec#*=} for $var"
      return 1
    }
    assignments+=("$var=$value")
  done

  # Export only inside a subshell, so the secrets reach this one command
  # and never stay in the interactive shell.
  (
    local a
    for a in "${assignments[@]}"; do export "$a"; done
    "$@"
  )
}
