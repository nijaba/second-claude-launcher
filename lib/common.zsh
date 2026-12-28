# Shared by the .sh scripts, which set HERE, their folder, first. Only zsh and tools that ship with macOS.

SCL_MARKER=.second-claude-launcher
SCL_BUNDLE_PREFIX=local.second-claude-launcher
CLAUDE_BUNDLE_ID=com.anthropic.claudefordesktop
SCL_LETTERS=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789

# Exit codes that programs can rely on (design D36). Anything else that goes wrong is 1.
E_USAGE=2 E_RUNNING=10 E_FILES=11 E_NO_CLAUDE=12 E_NOT_OURS=13 E_CANT_CHECK=14 E_LINKS_TAKEN=15 E_NO_APP=16

die() { print -u2 -r -- "$*"; exit 1 }
die_with() { local code=$1; shift; print -u2 -r -- "$*"; exit $code }    # die_with <exit code> <message>
need_claude() {
  [[ -x $CLAUDE ]] ||
    die_with $E_NO_CLAUDE "Claude.app was not found in /Applications. Install Claude first, then run this again."
}

# Sets the tool paths. SCL_TEST_TOOLS, set only by the tests, swaps every one for a stand-in (design D15).
scl_tools() {
  PS=/bin/ps
  OSASCRIPT=/usr/bin/osascript
  MV=/bin/mv
  KILLALL=/usr/bin/killall
  LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  LAUNCHCTL=/bin/launchctl
  OPEN=/usr/bin/open
  LSOF=/usr/sbin/lsof
  CURL=/usr/bin/curl
  GIT=/usr/bin/git
  XCRUN=/usr/bin/xcrun
  DEFAULTS=/usr/bin/defaults
  CLAUDE_APP=/Applications/Claude.app
  SHARED_APPS=/Applications
  if [[ -n ${SCL_TEST_TOOLS:-} ]]; then
    print -u2 -r -- "WARNING: SCL_TEST_TOOLS is set: using stand-in tools from $SCL_TEST_TOOLS. This is for tests only."
    PS=$SCL_TEST_TOOLS/ps
    OSASCRIPT=$SCL_TEST_TOOLS/osascript
    MV=$SCL_TEST_TOOLS/mv
    KILLALL=$SCL_TEST_TOOLS/killall
    LSREGISTER=$SCL_TEST_TOOLS/lsregister
    LAUNCHCTL=$SCL_TEST_TOOLS/launchctl
    OPEN=$SCL_TEST_TOOLS/open
    LSOF=$SCL_TEST_TOOLS/lsof
    CURL=$SCL_TEST_TOOLS/curl
    GIT=$SCL_TEST_TOOLS/git
    XCRUN=$SCL_TEST_TOOLS/xcrun
    DEFAULTS=$SCL_TEST_TOOLS/defaults
    CLAUDE_APP=$SCL_TEST_TOOLS/Claude.app
    SHARED_APPS=$SCL_TEST_TOOLS/Applications
  fi
  CLAUDE=$CLAUDE_APP/Contents/MacOS/Claude
}

# The main Claude's data folder
scl_main_data() { print -r -- "$REAL_HOME/Library/Application Support/Claude" }

# Prints the process ID of the main Claude: one started without a data folder, or with the main one.
# Returns 0 if found, 1 if not, 2 if ps failed, as scl_find_running does.
scl_find_main() {
  local list p cmd
  list=$("$PS" -xww -o pid=,comm=) || return 2
  for p in ${(f)"$(print -r -- "$list" | /usr/bin/awk '/\/Contents\/MacOS\/Claude$/ { print $1 }')"}; do
    cmd=$("$PS" -ww -o command= -p "$p") || continue    # it has just quit
    if [[ $cmd != *" --user-data-dir="* || "$cmd " == *" --user-data-dir=$(scl_main_data) "* ]]; then
      print -r -- "$p"
      return 0
    fi
  done
  return 1
}

# Whether the Claude with that process ID runs an earlier program file than the one in Claude.app (design D54).
# Returns 0 if it does, 1 if not, 2 if that can't be told.
scl_runs_old_claude() {
  local now line
  now=$(/usr/bin/stat -f %i "$CLAUDE" 2>/dev/null) || return 2
  local -a files
  # One line "i<file number>" for each program file and library it runs
  files=(${(M)${(f)"$("$LSOF" -nP -a -p "$1" -d txt -Fi 2>/dev/null)"}:#i<->})
  (( ${#files} )) || return 2
  (( ${files[(Ie)i$now]} )) && return 1
  return 0
}

# --- Claude's own updates (design D64) ------------------------------------------------------------------------------------
# Prints the version of the Claude update that waits to be installed, or nothing. Only what Claude's updater names in its
# file is looked at, and only in its own folder: where that app is, its ID and its version.
scl_waiting_update() {
  local folder=$REAL_HOME/Library/Caches/$CLAUDE_BUNDLE_ID.ShipIt app new now
  app=$(/usr/bin/plutil -extract updateBundleURL raw -o - "$folder/ShipItState.plist" 2>/dev/null) || return 0
  [[ $app == file:///* ]] || return 0
  app=${app#file://}
  # %20 and the like: a backslash of the address itself stays one
  app=${app//\\/\\\\}
  app=$(print -n -- "${app//\%/\\x}")
  app=${${app%/}:A}
  [[ $app == ${folder:A}/* && $(scl_plist_get "$app" CFBundleIdentifier) == $CLAUDE_BUNDLE_ID ]] || return 0
  new=$(scl_plist_get "$app" CFBundleShortVersionString) now=$(scl_plist_get "$CLAUDE_APP" CFBundleShortVersionString)
  [[ $new == <->.<->.<-> && $now == <->.<->.<-> && $(scl_compare_versions "$new" "$now") == newer ]] || return 0
  print -r -- "$new"
}

# Prints yes if Claude's installer runs, waiting for every Claude to quit or at work, else no; unknown if ps fails
scl_installing() {
  local list
  list=$("$PS" -xww -o pid=,comm=) || { print unknown; return }
  [[ $list == *" $CLAUDE_APP/Contents/Frameworks/Squirrel.framework/"*/ShipIt* ]] && print yes || print no
}

# Prints yes if a copy with that desktop folder was ever signed in, else no, or unknown if it can't look (design D53).
# Claude names a folder after the account's ID. Only the name's shape is looked at, and the ID is never printed.
scl_was_signed_in() {
  local kind f id='^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$'
  for kind in "$1" "$1/claude-code-sessions" "$1/local-agent-mode-sessions"; do
    [[ ! -d $kind || ( -r $kind && -x $kind ) ]] || { print unknown; return }
    [[ $kind != $1 ]] || continue
    for f in "$kind"/*(N/:t); do
      [[ $f =~ $id ]] && { print yes; return }
    done
  done
  print no
}

# The settings block at the top of an app's program: scl_launcher_settings <name> <slug> <instance folder>
scl_launcher_settings() {
  local name="Claude $1" slug=$2 data=$3
  local desktop=$data/desktop code=$data/code
  print -r -- "NAME=${(q-)name}"
  print -r -- "SLUG=${(q-)slug}"
  print -r -- "DATA=${(q-)data}"
  print -r -- "DESKTOP=${(q-)desktop}"
  print -r -- "CODE=${(q-)code}"
  print -r -- "PS=${(q-)PS}"
  print -r -- "OSASCRIPT=${(q-)OSASCRIPT}"
  print -r -- "LAUNCHCTL=${(q-)LAUNCHCTL}"
  print -r -- "BACKGROUND_ID=$BACKGROUND_ID"
  print -r -- "BACKGROUND_AGENT=${(q-)REAL_HOME}/Library/LaunchAgents/$BACKGROUND_ID.plist"
  print -r -- "CLAUDE=${(q-)CLAUDE}"
}

# Names: 1 to 30 ASCII letters and digits (design D9). Prints why not.
scl_check_name() {
  if [[ -z $1 ]]; then
    print -r -- "Give a name, such as: Work"
  elif (( ${#1} > 30 )) || [[ $1 == *[^$SCL_LETTERS]* ]]; then
    print -r -- "\"${1//[^ -~]/?}\" can't be used: a name is 1 to 30 letters (a to z, A to Z) and digits, nothing else."
  else
    return 0
  fi
  return 1
}

# REAL_HOME: the home folder with every link resolved (design D17)
scl_real_home() {
  REAL_HOME=$(cd -- "$HOME" 2>/dev/null && pwd -P) || die "Can't open your home folder, $HOME."
  [[ $REAL_HOME != / ]] || die "Your home folder can't be /."
}

# The badge and color, for install and preview
SCL_BADGE=C2 SCL_COLOR='#009E94'
scl_check_look() {
  [[ -n $1 && ${#1} -le 3 && $1 != *[^$SCL_LETTERS]* ]] || die_with $E_USAGE "The badge must be 1 to 3 letters or digits: $1"
  [[ $2 =~ '^#[0-9A-Fa-f]{6}$' ]] || die_with $E_USAGE "The color must look like #009E94: $2"
}

# The icon under the badge (design D55): scl_check_base <base> <picture>
scl_check_base() {
  [[ $1 == (claude|orange|picture) ]] || die_with $E_USAGE "--base must be claude or orange: $1. For a picture of yours, use --picture."
  [[ $1 != picture || -f $2 ]] || die "The picture isn't there, or isn't a file: $2"
}

# --- Versions (design D37) ----------------------------------------------------------------------------------------------
scl_version() {
  local v
  v=$(<"$HERE/VERSION") 2>/dev/null && [[ $v == <->.<->.<-> ]] || die "The file VERSION is missing or damaged in $HERE."
  print -r -- "$v"
}

# scl_compare_versions <a> <b>: prints older, same or newer, for a against b. No version, or not one, is older.
scl_compare_versions() {
  local -a a=(${(s:.:)1}) b=(${(s:.:)2})
  local i
  [[ $1 == <->.<->.<-> ]] || { print older; return }
  for i in 1 2 3; do
    (( 10#$a[i] < 10#$b[i] )) && { print older; return }
    (( 10#$a[i] > 10#$b[i] )) && { print newer; return }
  done
  print same
}

# Without the file, PlistBuddy would print an error as if it were the value
scl_plist_get() { [[ -f $1/Contents/Info.plist ]] && /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null }
scl_is_ours() { [[ ! -L $1 && $(scl_plist_get "$1" SecondClaudeLauncher) == true ]] }

# Prints every app in ~/Applications made by install, one per line
scl_our_apps() {
  local a
  for a in "$REAL_HOME"/Applications/*.app(N); do
    scl_is_ours "$a" && print -r -- "$a"
  done
  return 0
}

# --- SecundOh in the background (design D60) ----------------------------------------------------------------------------
SECUNDOH_ID=io.github.nijaba.secundoh
# With a hyphen, so that no copy's bundle ID can be the same (D9)
BACKGROUND_ID=$SCL_BUNDLE_PREFIX.secundoh-background

scl_links_go_to() { "$OSASCRIPT" -l JavaScript "$HERE/lib/router.js" get }    # a bundle ID, or nothing
# Whether windOh marks second Claudes too. Only that value of its settings is read.
scl_windoh_marks() {
  [[ $(/usr/bin/plutil -extract extras.ClaudeTint.enabled raw -o - "$REAL_HOME/.config/hammerspoon2/windOh.json" 2>/dev/null) == true ]]
}

# --- Names for router.sh sign-in (design D31) ---------------------------------------------------------------------------
# scl_signin_known: prints the name of every copy known now, one per line. Fails if ps does.
scl_signin_known() {
  local list a
  list=$(/bin/zsh -f "$HERE/lib/copies.zsh" 2>/dev/null) || return 1
  local -aU known=(Claude)
  for a in ${(f)"$(scl_our_apps)"}; do known+=${a:t:r}; done
  for a in ${(f)list}; do known+=${"${(@ps:\t:)a}"[2]}; done
  print -rl -- $known
}

# scl_signin_fits <name> <known name>...: prints those the name stands for, ignoring case, as the router compares
scl_signin_fits() {
  local a name=${(L)1}; shift
  for a in "$@"; do [[ ${(L)a} == $name || ${(L)a} == "claude $name" ]] && print -r -- "$a"; done
  return 0
}

# scl_resolve_data <folder>: prints its real path, or why it can't be used (and fails). Design D17.
scl_resolve_data() {
  local dir=$1 rest part cur
  if [[ $dir != /* ]]; then
    print -r -- "The data folder must be a full path, starting with /: $dir"; return 1
  fi
  if [[ $dir == *//* || $dir == */ || $dir == */./* || $dir == */. || $dir == */../* || $dir == */.. ]]; then
    print -r -- "Write the data folder plainly, without //, a final /, . or ..: $dir"; return 1
  fi
  if [[ $dir == *[^$SCL_LETTERS._/\ -]* ]]; then
    print -r -- "The data folder may only have letters, digits, spaces and . _ - in it: $dir"; return 1
  fi
  if [[ $dir == $HOME || $dir == $REAL_HOME ]]; then
    print -r -- "The data folder can't be your home folder itself."; return 1
  elif [[ $dir == "$HOME"/* ]]; then
    rest=${dir#"$HOME"/}
  elif [[ $dir == "$REAL_HOME"/* ]]; then
    rest=${dir#"$REAL_HOME"/}
  else
    print -r -- "The data folder must be inside your home folder ($HOME): $dir"; return 1
  fi
  cur=$REAL_HOME
  for part in ${(s:/:)rest}; do
    cur=$cur/$part
    if [[ -L $cur ]]; then
      print -r -- "$cur is a symbolic link: give the folder it points to, or another one."; return 1
    fi
    [[ -e $cur ]] || continue
    if [[ ! -d $cur ]]; then
      print -r -- "$cur is a file, not a folder."; return 1
    fi
  done
  print -r -- "$cur"
}

# Folder identity (design D18): the same device and inode if both exist; equal ignoring case if neither does.
scl_same() {
  if [[ -e $1 && -e $2 ]]; then
    [[ "$(/usr/bin/stat -L -f '%d:%i' -- "$1")" == "$(/usr/bin/stat -L -f '%d:%i' -- "$2")" ]]
  elif [[ ! -e $1 && ! -e $2 ]]; then
    [[ ${(L)1} == ${(L)2} ]]
  else
    return 1
  fi
}

# scl_inside <a> <b>: a is b, or inside it
scl_inside() {
  local x=$1
  while true; do
    scl_same "$x" "$2" && return 0
    [[ $x == / || -z $x ]] && return 1
    x=${x:h}
  done
}

scl_overlap() { scl_inside "$1" "$2" || scl_inside "$2" "$1" }

scl_xml() {
  local s=$1
  s=${s//&/&amp;}; s=${s//</&lt;}; s=${s//>/&gt;}
  print -r -- "$s"
}

# --- The terminal command, claude-<slug> (design D30) ---------------------------------------------------------------
scl_command_path() { print -r -- "$REAL_HOME/.local/bin/claude-$1" }
scl_command_mark() { print -r -- "# second-claude-launcher: terminal command, slug=$1" }

# scl_command_is_ours <slug>: a regular file whose second line is our mark
scl_command_is_ours() {
  local file=$(scl_command_path "$1")
  [[ -f $file && ! -L $file && "$(/usr/bin/sed -n 2p -- "$file" 2>/dev/null)" == "$(scl_command_mark "$1")" ]]
}

# scl_command_text <name> <slug> <instance folder>
scl_command_text() {
  local label="Claude $1" code=$3/code own=$REAL_HOME/.local/bin/claude
  print -r -- '#!/bin/zsh -f'
  scl_command_mark "$2"
  print -r -- "# Runs Claude Code with $label's settings and its own sign-in. Made by install.sh, which rewrites it."
  print -r -- "scl_name=${(q-)label}"
  print -r -- "scl_code=${(q-)code}"
  print -r -- "scl_own=${(q-)own}"
  cat <<'EOF'
if [[ ! -d $scl_code ]]; then
  print -u2 -r -- "$scl_name's folder is missing: $scl_code. Open $scl_name once to make it again."
  exit 1
fi
scl_claude=$(whence -p claude) || scl_claude=$scl_own
if [[ ! -x $scl_claude ]]; then
  print -u2 -r -- "Claude Code was not found: there's no claude command on your PATH. Install it, then try again."
  exit 127
fi
export CLAUDE_CONFIG_DIR=$scl_code
exec "$scl_claude" "$@"
EOF
}
