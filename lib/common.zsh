# Shared by install.sh, uninstall.sh and router.sh. Only zsh and tools that ship with macOS.

SCL_MARKER=.second-claude-launcher
SCL_BUNDLE_PREFIX=local.second-claude-launcher
CLAUDE_BUNDLE_ID=com.anthropic.claudefordesktop
SCL_LETTERS=abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789

die() { print -u2 -r -- "$*"; exit 1 }

# Sets the tool paths. SCL_TEST_TOOLS, set only by the tests, swaps every one for a stand-in (design D15).
scl_tools() {
  PS=/bin/ps
  OSASCRIPT=/usr/bin/osascript
  MV=/bin/mv
  KILLALL=/usr/bin/killall
  LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  LAUNCHCTL=/bin/launchctl
  CLAUDE_APP=/Applications/Claude.app
  if [[ -n ${SCL_TEST_TOOLS:-} ]]; then
    print -u2 -r -- "WARNING: SCL_TEST_TOOLS is set: using stand-in tools from $SCL_TEST_TOOLS. This is for tests only."
    PS=$SCL_TEST_TOOLS/ps
    OSASCRIPT=$SCL_TEST_TOOLS/osascript
    MV=$SCL_TEST_TOOLS/mv
    KILLALL=$SCL_TEST_TOOLS/killall
    LSREGISTER=$SCL_TEST_TOOLS/lsregister
    LAUNCHCTL=$SCL_TEST_TOOLS/launchctl
    CLAUDE_APP=$SCL_TEST_TOOLS/Claude.app
  fi
  CLAUDE=$CLAUDE_APP/Contents/MacOS/Claude
}

# The settings block at the top of an app's program: scl_launcher_settings <name> <slug> <instance folder>
scl_launcher_settings() {
  local name="Claude $1" slug=$2 data=$3
  local desktop=$data/desktop code=$data/code router=$SCL_BUNDLE_PREFIX.link-router
  print -r -- "NAME=${(q-)name}"
  print -r -- "SLUG=${(q-)slug}"
  print -r -- "DATA=${(q-)data}"
  print -r -- "DESKTOP=${(q-)desktop}"
  print -r -- "CODE=${(q-)code}"
  print -r -- "PS=${(q-)PS}"
  print -r -- "OSASCRIPT=${(q-)OSASCRIPT}"
  print -r -- "LAUNCHCTL=${(q-)LAUNCHCTL}"
  print -r -- "ROUTER_ID=$router"
  print -r -- "ROUTER_AGENT=${(q-)REAL_HOME}/Library/LaunchAgents/$router.plist"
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

scl_plist_get() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Contents/Info.plist" 2>/dev/null }
scl_is_ours() { [[ ! -L $1 && $(scl_plist_get "$1" SecondClaudeLauncher) == true ]] }

# Prints every app in ~/Applications made by install, one per line
scl_our_apps() {
  local a
  for a in "$REAL_HOME"/Applications/*.app(N); do
    scl_is_ours "$a" && print -r -- "$a"
  done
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
