#!/bin/zsh
# Says which copies of Claude and which link router are installed here, and how they are. It changes nothing, and opens
# nothing inside a data folder: it looks for a folder named like an account ID (D53), and --sizes lists the files' sizes. Unofficial: not made or supported by Anthropic. See docs/design.md, "For programs".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"
source "$HERE/lib/find.zsh"
source "$HERE/lib/setup.zsh"

usage() {
  cat <<'END'
Usage: ./status.sh [--json] [--sizes]

Lists the second Claudes made by install.sh and the link router: their version, whether they are running, and whether
an update is available. --json gives the same for programs. --sizes adds the disk space each copy's data takes.
END
}

as_json=0 sizes=0
while (( $# )); do
  case $1 in
    --json) as_json=1; shift ;;
    --sizes) sizes=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die_with $E_USAGE "Unknown option: $1 (see --help)." ;;
  esac
done

scl_tools
scl_real_home
version=$(scl_version) || exit 1

update_of() { case $(scl_compare_versions "$1" "$version") in older) print available ;; same) print none ;; newer) print newer ;; esac }

# The answer is built as a property list, which plutil turns into JSON. While it is built, $text collects the text.
bool() { [[ $1 == true ]] && print -r -- "<key>$2</key><true/>" || print -r -- "<key>$2</key><false/>" }
str() { print -r -- "<key>$2</key><string>$(scl_xml "$1")</string>" }
flag() { "${@:2}" && bool true $1 || bool false $1 }
version_words() {
  local v="made by SecundOh $1"
  [[ -n $1 ]] || v="made before versions were recorded"
  case $2 in
    available) print -r -- "$v, an update is available" ;;
    newer) print -r -- "$v, which is newer than this one" ;;
    *) print -r -- "$v, up to date" ;;
  esac
}

# The bytes a folder takes on the disk, or a failure if any part can't be measured. Files that go away meanwhile, as a
# running Claude's do, are no failure.
size_of() {
  local line kb=
  # The errors come with the answer, whose line starts with a number
  for line in ${(f)"$(/usr/bin/du -sk -- "$1" 2>&1)"}; do
    case $line in
      <->$'\t'*) kb=${line%%$'\t'*} ;;
      *': No such file or directory') ;;
      *) return 1 ;;
    esac
  done
  [[ -n $kb ]] && print -r -- $(( kb * 1024 ))
}

# Sets running and words from what a search for a Claude returned
state_from() {
  case $1 in
    0) running=yes words="running" ;;
    1) running=no words="not running" ;;
    *) running=unknown words="couldn't check whether it is running" ;;
  esac
}

# Sets reopen for the Claude with that process ID, if it runs, and adds what to do to words
reopen_from() {
  reopen=false
  [[ $running == yes ]] && scl_runs_old_claude "$1" || return 0
  reopen=true words+=". Claude was updated: quit and reopen this one"
}

# With --sizes, sets bytes to the size of a folder, and size_words to the same for people; else both are empty
measure() {
  bytes= size_words=
  (( sizes )) && [[ -d $1 ]] && bytes=$(size_of "$1") || return 0
  # In thousands, as Finder counts
  (( bytes >= 1000000000 )) && size_words=$(printf ' (%.1f GB)' $(( bytes / 1e9 ))) ||
    size_words=$(printf ' (%.1f MB)' $(( bytes / 1e6 )))
}

text=("SecundOh $version (unofficial: not made or supported by Anthropic)")
plist=('<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>format</key><integer>1</integer>'
       "$(str "$version" version)")

# --- Claude itself --------------------------------------------------------------------------------------------------------
claude_version=
if [[ -x $CLAUDE ]]; then
  claude_version=$(scl_plist_get "$CLAUDE_APP" CFBundleShortVersionString)
fi
data=$(scl_main_data)
pid=$(scl_find_main)
state_from $?
reopen_from "$pid"
measure "$data"
if [[ -x $CLAUDE ]]; then
  text+=("Claude.app: version ${claude_version:-unknown}" "  Your main Claude: $words" "  Its data: $data$size_words")
else
  text+="Claude.app: not found in /Applications"
fi
plist+=("<key>claude</key><dict>" "$(flag installed test -x "$CLAUDE")" "$(str "$claude_version" version)"
        "$(str "$CLAUDE_APP" app)" "$(str "$data" data)" "$(str "$running" running)" "$(bool $reopen reopen)" "$(flag setup test -n "$(scl_setup_list)")"
        ${bytes:+"<key>dataBytes</key><integer>$bytes</integer>"} "</dict>")
waiting=$(scl_waiting_update)
[[ -z $waiting ]] || text+="  An update to $waiting is waiting: it can be installed once every Claude has quit"
plist+=("<key>claudeUpdate</key><dict>" "$(str "$waiting" version)" "$(str "$(scl_installing)" installing)" "</dict>")

# --- The copies -----------------------------------------------------------------------------------------------------------
plist+="<key>copies</key><array>"
copies=(${(f)"$(scl_our_apps)"})
(( ${#copies} )) || text+=("" "No second Claude made by install.sh is here. ./install.sh Work makes one.")
for a in $copies; do
  data=$(scl_plist_get "$a" SCLDataDir) v=$(scl_plist_get "$a" SCLVersion)
  update=$(update_of "$v")
  pid=$(scl_find_running "$data/desktop")
  state_from $?
  reopen_from "$pid"
  signed_in=$(scl_was_signed_in "$data/desktop")
  plist+="<dict>"
  plist+=("$(str "$(scl_plist_get "$a" SCLName)" name)" "$(str "$a" app)" "$(str "$data" data)"
          "$(flag dataExists test -d "$data")"
          "$(str "$(scl_plist_get "$a" SCLBadge)" badge)" "$(str "$(scl_plist_get "$a" SCLColor)" color)")
  base=$(scl_plist_get "$a" SCLBase)
  [[ $base == (orange|picture) ]] || base=claude    # also when made before that choice existed
  plist+=$(str $base base)
  # Not recorded means on: made before that choice existed
  for k in icon command; do
    choice=$(scl_plist_get "$a" SCL${(C)k})
    plist+=$(bool "${choice:-true}" $k)
  done
  measure "$data"
  [[ -z $bytes ]] || plist+="<key>dataBytes</key><integer>$bytes</integer>"
  plist+=("$(str "$v" version)" "$(str "$update" update)" "$(str "$running" running)" "$(bool $reopen reopen)"
          "$(str "$signed_in" signedIn)" "</dict>")
  [[ $signed_in != no ]] || words+=". Not signed in yet"
  text+=("" "${a:t:r}: $words" "  $(version_words "$v" $update)" "  Its data: $data$size_words")
  [[ -d $data ]] || text[-1]+=" (missing: opening it makes a new, empty one)"
done
plist+="</array>"

# --- SecundOh in the background: links, borders and notifications ---------------------------------------------------------
source "$HERE/lib/background.zsh"
source "$HERE/lib/old-router.zsh"
bg_read || bg_on=()    # one that isn't ours: nothing of ours is on
bg_running && background=true || background=false
installed=false running=false signin= v= update= choices=()
if bg_has links; then
  installed=true running=$background signin=$bg_signin
  v=$(scl_plist_get "${bg_program%/Contents/MacOS/SecundOh}" CFBundleShortVersionString)
  update=none
elif old_router_app_there; then
  installed=true
  old_router_running && running=true
  signin=$(old_router_signin)
  v=$(scl_plist_get "$old_router_app" SCLVersion)
  update=available
fi
if [[ $installed == true ]]; then
  : ${signin:=ask}
  if known=$(scl_signin_known); then
    known=(${(f)known})
    # Those that router.sh sign-in takes: the name of one copy only, and not that of a setting
    for a in $known; do
      fits=(${(f)"$(scl_signin_fits "$a" $known)"})
      [[ ${(L)a} != (ask|last) ]] && (( ${#fits} == 1 )) && choices+=$a
    done
  fi
fi
links_app=
if has=$(scl_links_go_to 2>/dev/null); then
  case $has in
    $SECUNDOH_ID|$OLD_ROUTER_ID) links=router words="the router" ;;
    $CLAUDE_BUNDLE_ID) links=claude words="Claude" ;;
    '') links=none words="no app" ;;
    *) links=other links_app=$has words="another app, $has" ;;
  esac
else
  links=unknown words="couldn't check"
fi
plist+=("<key>router</key><dict>" "$(bool $installed installed)" "$(bool $running running)" "$(str $links links)"
        "$(str "$links_app" linksApp)" "$(str "$signin" signIn)" "$(str "$v" version)" "$(str "$update" update)"
        "<key>signInChoices</key><array>")
for a in $choices; do plist+="<string>$(scl_xml "$a")</string>"; done
plist+="</array></dict>"

bg_has borders && borders=true || borders=false
[[ $borders == true ]] && drawn=$background || drawn=false
bg_has reminder && reminder=true || reminder=false
bg_has shortcuts && shortcuts=true || shortcuts=false
plist+=("<key>borders</key><dict>" "$(bool $borders on)" "$(bool $drawn running)" "$(flag windOh scl_windoh_marks)" "</dict>"
        "$(bool $reminder reminder)" "$(bool $shortcuts shortcuts)" "</dict></plist>")

text+=""
if [[ $installed == true ]]; then
  [[ $running == true ]] && text+="Link router: on" || text+="Link router: on, but not running"
  [[ $update != available ]] || text+="  The earlier Claude Link Router app: run ./router.sh install to move it into SecundOh"
  text+="  Sign-in links: $signin"
else
  text+="Link router: off (optional)"
fi
text+="  claude:// links go to: $words"
state_words() { [[ $1 != true ]] && print "off (optional)" || { [[ $background == true ]] && print on || print "on, but SecundOh isn't running" } }
text+=("" "Colored borders: $(state_words $borders)" "Notifications: $(state_words $reminder)" "Shortcuts: $(state_words $shortcuts)")

# --- The answer -------------------------------------------------------------------------------------------------------------
if (( as_json )); then
  print -rl -- $plist | /usr/bin/plutil -convert json -o - - || die "Could not write the answer."
  print
else
  print -rl -- "${(@)text}"
fi
exit 0
