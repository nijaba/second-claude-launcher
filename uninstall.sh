#!/bin/zsh
# Removes ~/Applications/Claude <Name>.app and keeps its data. With --delete-data, also deletes its data once you
# type the name; that also works after the app is gone. Unofficial: not made or supported by Anthropic.
# See README.md and docs/design.md.
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"
source "$HERE/lib/find.zsh"

usage() {
  cat <<'EOF'
Usage: ./uninstall.sh [--delete-data [--data FOLDER]] <Name>

Removes ~/Applications/Claude <Name>.app. Its data is kept, unless you give --delete-data and type the name to
confirm. Quit that Claude first. Once the app is gone, --delete-data still deletes its data: add --data FOLDER if
you installed it with --data.

For programs that run this without a terminal:
  --typed-name TEXT  what the user typed to confirm --delete-data: exactly the name, or nothing is removed
EOF
}

delete=0 data_opt= has_typed=0 typed=
names=()
while (( $# )); do
  case $1 in
    --delete-data) delete=1; shift ;;
    --data) (( $# >= 2 )) || die_with $E_USAGE "--data needs a value (see --help)."; data_opt=$2; shift 2 ;;
    --typed-name) (( $# >= 2 )) || die_with $E_USAGE "--typed-name needs a value (see --help)."
                  has_typed=1; typed=$2; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    --) shift; names+=("$@"); break ;;
    -*) die_with $E_USAGE "Unknown option: $1 (see --help)." ;;
    *) names+=("$1"); shift ;;
  esac
done
(( ${#names} == 1 )) || die_with $E_USAGE "Give one name, such as: ./uninstall.sh Work (see --help)."
[[ -z $data_opt ]] || (( delete )) || die_with $E_USAGE "--data only goes with --delete-data."
(( ! has_typed || delete )) || die_with $E_USAGE "--typed-name only goes with --delete-data."
name=$names[1]
why=$(scl_check_name "$name") || die_with $E_USAGE "$why"
# Quoted: what was typed is never a pattern (D40)
[[ $has_typed == 0 || $typed == "$name" ]] || die_with $E_USAGE "What was typed isn't $name. Nothing was removed."
slug=${(L)name}

scl_tools
scl_real_home
app="$REAL_HOME/Applications/Claude $name.app"
label="Claude $name"
default_data=$REAL_HOME/.claude-instances/$slug

# --- Which folder: the app's, or with the app gone, --data or the default (D20) ----------------------------------
if [[ -e $app || -L $app ]]; then
  app_present=1
  scl_is_ours "$app" || die_with $E_NOT_OURS "$app wasn't made by install.sh, so it was left alone."
  rec_name=$(scl_plist_get "$app" SCLName)
  [[ $rec_name == $name ]] || die "It's installed as Claude $rec_name: use that name."
  data=$(scl_plist_get "$app" SCLDataDir)
  [[ -n $data ]] || die "$app doesn't say where its data is, so it was left alone."
  if [[ -n $data_opt ]]; then
    given=$(scl_resolve_data "$data_opt") || die "$given"
    scl_same "$given" "$data" || die "$label uses $data, not $given. Nothing was removed."
  fi
else
  app_present=0
  (( delete )) || die "$label isn't installed: there's no $app."
  if [[ -n $data_opt ]]; then
    data=$(scl_resolve_data "$data_opt") || die "$data Nothing was deleted."
  else
    data=$(scl_resolve_data "$default_data") || die "$data Nothing was deleted."
  fi
fi

# --- Never while a Claude uses it, nor if that can't be checked (D13, D20) ---------------------------------------
scl_find_running "$data/desktop" >/dev/null
case $? in
  0) die_with $E_RUNNING "$label is running (a Claude uses $data). Quit it, then run this again. Nothing was removed." ;;
  2) die_with $E_CANT_CHECK "Couldn't check whether $label is running, so nothing was removed." ;;
esac

# --- Is the data provably ours? ------------------------------------------------------------------------------------
# Prints why not, or nothing (D10, D17, D18, D19)
why_not_ours() {
  local checked a
  checked=$(scl_resolve_data "$data") || { print -r -- "$checked"; return }
  [[ -d $data ]] || { print -r -- "there's no folder $data."; return }
  [[ -f $data/$SCL_MARKER && "$(<"$data/$SCL_MARKER")" == "slug=$slug" ]] || {
    print -r -- "it wasn't created by install.sh for $label, so it is never deleted. Delete it yourself if you're sure."
    return
  }
  for a in ${(f)"$(scl_our_apps)"}; do
    (( app_present )) && scl_same "$a" "$app" && continue
    scl_overlap "$data" "$(scl_plist_get "$a" SCLDataDir)" && { print -r -- "${a:t:r} uses it."; return }
  done
}

if (( delete )); then
  why=$(why_not_ours)
  if [[ -n $why ]] && (( ! app_present )); then
    die "Nothing was deleted: $why"
  fi
  (( has_typed )) || [[ -t 0 ]] || die "--delete-data asks you to confirm: run it in Terminal. Nothing was removed."
  size=$(/usr/bin/du -sh -- "$data" 2>/dev/null) && size=${size%%$'\t'*} || size="size unknown"
  if (( app_present )); then
    print -r -- "This removes $app and deletes its data in $data ($size): its sign-in, chats and settings."
  else
    print -r -- "This deletes the data of $label in $data ($size): its sign-in, chats and settings."
  fi
  scl_command_is_ours "$slug" && print -r -- "Close any claude-$slug session in Terminal first."
  if (( ! has_typed )); then
    print -rn -- "Type $name to confirm: "
    read -r answer || answer=
    [[ $answer == $name ]] || die "Nothing was removed."
  fi
fi

# --- The app --------------------------------------------------------------------------------------------------------
if (( app_present )); then
  "$LSREGISTER" -u "$app" 2>/dev/null || true
  /bin/rm -rf -- "$app" || die "Could not remove $app."
  print -r -- "Removed $app."
fi

if scl_command_is_ours "$slug"; then
  command_file=$(scl_command_path "$slug")
  /bin/rm -f -- "$command_file" && print -r -- "Removed its terminal command, $command_file." ||
    print -u2 -r -- "Could not remove its terminal command, $command_file. Delete it yourself."
fi

if (( ! delete )); then
  cmd="${(q-)HERE}/uninstall.sh --delete-data"
  scl_same "$data" "$default_data" || cmd+=" --data ${(q-)data}"
  print -r -- "Its data is kept in $data. To delete it, run:"
  print -r -- "  $cmd $name"
  exit 0
fi

# --- The data: only desktop/, code/ and the marker, then the folder if empty (D19) ---------------------------------
[[ -z $why ]] || { print -r -- "Kept $data: $why"; exit 1 }
/bin/rm -rf -- "$data/desktop" "$data/code" || { print -r -- "Kept $data: could not delete everything in it."; exit 1 }
/bin/rm -f -- "$data/$SCL_MARKER"
if /bin/rmdir -- "$data" 2>/dev/null; then
  print -r -- "Deleted its data, $data."
else
  left=(${(f)"$(/bin/ls -A -- "$data")"})
  print -r -- "Deleted its sign-in, chats and settings. Kept $data, as it also holds: ${(j:, :)left}"
fi
