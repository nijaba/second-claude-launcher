#!/bin/zsh
# Updates SecundOh.app itself, for the app: with the command line, use git pull instead. Unofficial: not made or supported
# by Anthropic. See docs/design.md, "SecundOh's own updates".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: self-update.sh check | get <version> | start <process ID> | swap <process ID> <SecundOh.app>

For SecundOh itself, which runs these in turn:
  check    asks GitHub for the newest release, and prints its version if it is newer than this one
  get      fetches that release and builds it, apart from the installed app. Needs Xcode
  start    leaves "swap" running on its own, for the SecundOh with that process ID, which then quits
  swap     waits for that SecundOh to end, replaces it with the one that was built, and opens it
To update from Terminal, run git pull, then app/build.zsh --install.
END
}

is_version() { [[ $1 == <->.<->.<-> ]] }

command=${1:-}
case $command in
  check) (( $# == 1 )) || die_with $E_USAGE "check takes nothing else (see --help)." ;;
  get) (( $# == 2 )) && is_version "$2" || die_with $E_USAGE "get needs a version, such as 1.2.3 (see --help)." ;;
  start) (( $# == 2 )) && [[ $2 == <-> ]] || die_with $E_USAGE "start needs a process ID (see --help)." ;;
  swap) (( $# == 3 )) && [[ $2 == <-> ]] || die_with $E_USAGE "swap needs a process ID and an app (see --help)." ;;
  -h|--help) usage; exit 0 ;;
  *) die_with $E_USAGE "Unknown command: $command (see --help)." ;;
esac

scl_tools
scl_real_home
# Fixed: nothing that GitHub answers can change where the code comes from
RELEASES=https://api.github.com/repos/nijaba/secundoh/releases/latest
REPOSITORY=https://github.com/nijaba/secundoh.git
stage=$REAL_HOME/Library/Caches/$SECUNDOH_ID/update
built=$stage/app/SecundOh.app
version=$(scl_version) || exit 1

# Of all that a build prints, what went wrong: build.zsh's own words, and the first error of the compiler
why() {
  print -r -- "$1" | /usr/bin/awk '{ gsub(/\033\[[0-9;]*m/, "") } /^[^ ].*error: / && !e { e = 1; print substr($0, 1, 300) } /^build: / { sub(/^build: /, ""); print substr($0, 1, 300) }'
}
is_secundoh() { [[ -d $1 && ! -L $1 && $(scl_plist_get "$1" CFBundleIdentifier) == $SECUNDOH_ID ]] }
is_built() { is_secundoh "$built" && /usr/bin/codesign --verify --deep --strict "$built" 2>/dev/null }

case $command in
  check)
    # -q: without the user's own curl settings
    answer=$("$CURL" -q -fsS --proto '=https' --max-time 20 -A SecundOh "$RELEASES" 2>/dev/null) ||
      die "Couldn't ask GitHub for the newest version. Check your connection, then try again."
    newest=$(print -r -- "$answer" | /usr/bin/plutil -extract tag_name raw -o - - 2>/dev/null)
    newest=${newest#v}
    is_version "$newest" || die "GitHub's answer names no version of SecundOh that this one understands."
    [[ $(scl_compare_versions "$newest" "$version") != newer ]] || print -r -- "$newest"
    exit 0 ;;

  get)
    new=$2
    [[ $(scl_compare_versions "$new" "$version") == newer ]] || die "SecundOh $new isn't newer than this one, $version."
    # Without it, git and swift would only offer to install Apple's tools
    "$XCRUN" --find swift >/dev/null 2>&1 ||
      die "Updating needs Xcode, free in the App Store. Open it once after installing it, then try again."
    /bin/rm -rf -- "$stage"
    /bin/mkdir -p -- "$stage/app" || die "Could not create $stage."
    trap '/bin/rm -rf -- "$stage/source"; is_built || /bin/rm -rf -- "$stage"' EXIT
    said=$(GIT_TERMINAL_PROMPT=0 "$GIT" -c advice.detachedHead=false clone --quiet --depth 1 --branch "v$new" "$REPOSITORY" "$stage/source" 2>&1) ||
      die "Couldn't get SecundOh $new from GitHub. $said"
    [[ "$(<"$stage/source/VERSION")" == $new ]] || die "The release called $new holds another version, so it wasn't used."
    said=$(/bin/zsh -f "$stage/source/app/build.zsh" --for-update "$stage/app" 2>&1) ||
      { /bin/rm -rf -- "$built"; die "Couldn't build SecundOh $new. $(why "$said")" }
    is_built && [[ $(scl_plist_get "$built" CFBundleShortVersionString) == $new ]] ||
      { /bin/rm -rf -- "$built"; die "What was built isn't SecundOh $new, so it wasn't used." }
    print -r -- "SecundOh $new is ready."
    exit 0 ;;

  start)
    app=${HERE:h:h:h}
    is_built && is_secundoh "$app" || die "There is no update that is ready."
    # In a process group of its own: launchd ends SecundOh's group with it. The new version's script does it, from outside
    # the app that it replaces.
    setopt monitor
    /bin/zsh -f "$built/Contents/Resources/scripts/self-update.sh" swap "$2" "$app" </dev/null >/dev/null 2>&1 &!
    exit 0 ;;
esac

# --- swap -----------------------------------------------------------------------------------------------------------
app=$3 aside=${3:h}/.SecundOh.old incoming=${3:h}/.SecundOh.new
[[ $app == ("$REAL_HOME/Applications"|"$SHARED_APPS")/SecundOh.app ]] && is_secundoh "$app" ||
  die_with $E_NOT_OURS "$app isn't SecundOh in an Applications folder, so it was left alone."

note() { "$DEFAULTS" write $SECUNDOH_ID "$1" -string "$2" }
reopen() {
  # Time for the login item's one to be there, else "open" starts another beside it
  "$LAUNCHCTL" kickstart -k "gui/$UID/$BACKGROUND_ID" 2>/dev/null && sleep 2
  "$OPEN" "$app"
}
# The old one is opened again, and says why
give_up() {
  note updateProblem "$1"
  /bin/rm -rf -- "$incoming" "$stage"
  reopen
  die "$1"
}

is_built || give_up "The new SecundOh isn't there any more. Try again."
patience=300    # a fifth of a second each
[[ -z ${SCL_TEST_TOOLS:-} ]] || patience=10
while kill -0 $2 2>/dev/null; do
  (( patience-- > 0 )) || give_up "SecundOh didn't quit, so it wasn't replaced. Try again."
  sleep 0.2
done

new=$(scl_plist_get "$built" CFBundleShortVersionString)
/bin/rm -rf -- "$incoming" "$aside"
/usr/bin/ditto --norsrc --noextattr "$built" "$incoming" || give_up "Couldn't write in ${app:h}, so SecundOh wasn't replaced."
"$MV" -- "$app" "$aside" || give_up "Couldn't replace SecundOh in ${app:h}."
if ! "$MV" -- "$incoming" "$app"; then
  /bin/mv -- "$aside" "$app"
  give_up "Couldn't put the new SecundOh in ${app:h}, so the earlier one is back."
fi
/bin/rm -rf -- "$aside" "$stage"
"$DEFAULTS" delete $SECUNDOH_ID updateProblem 2>/dev/null
note updatedTo "$new"
reopen
