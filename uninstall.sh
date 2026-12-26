#!/bin/zsh
# Removes ~/Applications/Claude <Name>.app and keeps its data. With --delete-data, also deletes its data once you
# type the name. Unofficial: not made or supported by Anthropic. See README.md and docs/design.md.
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"
source "$HERE/lib/find.zsh"

usage() {
  cat <<'EOF'
Usage: ./uninstall.sh [--delete-data] <Name>

Removes ~/Applications/Claude <Name>.app. Its data is kept, unless you give --delete-data and type the name to
confirm. Quit that Claude first.
EOF
}

delete=0
names=()
while (( $# )); do
  case $1 in
    --delete-data) delete=1; shift ;;
    -h|--help) usage; exit 0 ;;
    --) shift; names+=("$@"); break ;;
    -*) die "Unknown option: $1 (see --help)." ;;
    *) names+=("$1"); shift ;;
  esac
done
(( ${#names} == 1 )) || die "Give one name, such as: ./uninstall.sh Work (see --help)."
name=$names[1]
why=$(scl_check_name "$name") || die "$why"
slug=${(L)name}

scl_tools
scl_real_home
app="$REAL_HOME/Applications/Claude $name.app"
label="Claude $name"

[[ -e $app || -L $app ]] || die "$label isn't installed: there's no $app."
scl_is_ours "$app" || die "$app wasn't made by install.sh, so it was left alone."
rec_name=$(scl_plist_get "$app" SCLName)
[[ $rec_name == $name ]] || die "It's installed as Claude $rec_name: use that name."
data=$(scl_plist_get "$app" SCLDataDir)
[[ -n $data ]] || die "$app doesn't say where its data is, so it was left alone."

# Never assume it's stopped (D13)
scl_find_running "$data/desktop" >/dev/null
case $? in
  0) die "$label is running. Quit it, then run this again." ;;
  2) die "Couldn't check whether $label is running, so nothing was removed." ;;
esac

if (( delete )); then
  [[ -t 0 ]] || die "--delete-data asks you to confirm: run it in Terminal. Nothing was removed."
  size=$(/usr/bin/du -sh -- "$data" 2>/dev/null) && size=${size%%$'\t'*} || size="size unknown"
  print -r -- "This removes $app and deletes its data in $data ($size): its sign-in, chats and settings."
  print -rn -- "Type $name to confirm: "
  read -r answer || answer=
  [[ $answer == $name ]] || die "Nothing was removed."
fi

"$LSREGISTER" -u "$app" 2>/dev/null || true
/bin/rm -rf -- "$app" || die "Could not remove $app."
print -r -- "Removed $app."

if (( ! delete )); then
  print -r -- "Its data is kept in $data. To delete it later, run install.sh $name, then uninstall.sh --delete-data $name."
  exit 0
fi

# Delete only what's provably ours (D10, D17, D19)
keep() { print -r -- "Kept $data: $1"; exit 1 }
checked=$(scl_resolve_data "$data") || keep "$checked"
[[ -d $data ]] || { print -r -- "Its data folder, $data, was already gone."; exit 0 }
[[ -f $data/$SCL_MARKER && "$(<"$data/$SCL_MARKER")" == "slug=$slug" ]] ||
  keep "it wasn't created by install.sh for $label, so it is never deleted. Delete it yourself if you're sure."

/bin/rm -rf -- "$data/desktop" "$data/code" || keep "could not delete everything in it."
/bin/rm -f -- "$data/$SCL_MARKER"
if /bin/rmdir -- "$data" 2>/dev/null; then
  print -r -- "Deleted its data, $data."
else
  left=(${(f)"$(/bin/ls -A -- "$data")"})
  print -r -- "Deleted its sign-in, chats and settings. Kept $data, as it also holds: ${(j:, :)left}"
fi
