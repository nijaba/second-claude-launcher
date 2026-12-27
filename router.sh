#!/bin/zsh
# Installs, removes or checks Claude Link Router, an optional app that sends each claude:// link to one of the running
# copies of Claude. Unofficial: not made or supported by Anthropic. See docs/design.md, "Link router".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'EOF'
Usage: ./router.sh install | uninstall | status | sign-in <choice>

Claude Link Router is an optional app for people who run two copies of Claude. macOS can open a claude:// link in the
wrong copy; the router sends it to the copy you used last, and asks you which one a sign-in link is for,
unless you choose otherwise.

  install     makes or updates it, starts it now and at each login, and gives it the claude:// links
  uninstall   gives the links back to Claude and removes it. Your copies of Claude and their data aren't touched
  status      says whether it runs, which app has the links, and who gets sign-in links
  sign-in     chooses which copy gets a sign-in link when several run:
                ask       it asks you each time (the usual setting)
                last      the copy you used last
                <copy>    always that copy, such as Work, or Claude for the main one. It asks if that copy isn't running
EOF
}

case ${1:-} in
  install|uninstall|status) (( $# == 1 )) || { usage >&2; exit 1 } ;;
  sign-in) (( $# == 2 )) && [[ -n $2 ]] || { usage >&2; exit 1 } ;;
  '') usage >&2; exit 1 ;;
  -h|--help) usage; exit 0 ;;
  *) die "Unknown command: $1 (see --help)." ;;
esac

scl_tools
scl_real_home
LABEL="Claude Link Router"
ROUTER_ID=$SCL_BUNDLE_PREFIX.link-router
apps=$REAL_HOME/Applications
app="$apps/$LABEL.app"
program="$app/Contents/MacOS/applet"
agents=$REAL_HOME/Library/LaunchAgents
agent=$agents/$ROUTER_ID.plist
domain=gui/$UID
main_data="$REAL_HOME/Library/Application Support/Claude"

links_go_to() { "$OSASCRIPT" -l JavaScript "$HERE/lib/router.js" get }
give_links_to() { "$OSASCRIPT" -l JavaScript "$HERE/lib/router.js" set "$1" >/dev/null }
loaded() { "$LAUNCHCTL" print "$domain/$ROUTER_ID" >/dev/null 2>&1 }
running() { [[ "$("$LAUNCHCTL" print "$domain/$ROUTER_ID" 2>/dev/null)" == *"state = running"* ]] }

# Stops the router and waits until launchd has let go of it. Fails if it is still there.
stop_router() {
  local i
  loaded || return 0
  "$LAUNCHCTL" bootout "$domain/$ROUTER_ID" 2>/dev/null
  for i in {1..25}; do
    loaded || return 0
    sleep 0.2
  done
  return 1
}
start_router() { "$LAUNCHCTL" bootstrap "$domain" "$agent" }

# --- Only our own files (D22) --------------------------------------------------------------------------------------
app_there=0 agent_there=0
if [[ -e $app || -L $app ]]; then
  app_there=1
  [[ ! -L $app && $(scl_plist_get "$app" SCLRouter) == true ]] ||
    die "$app wasn't made by router.sh, so it was left alone."
fi
if [[ -e $agent || -L $agent ]]; then
  agent_there=1
  [[ ! -L $agent && $(/usr/libexec/PlistBuddy -c 'Print :ProgramArguments:0' "$agent" 2>/dev/null) == "$program" ]] ||
    die "$agent wasn't made by router.sh, so it was left alone."
fi

# --- The sign-in setting (D31): the recorded one, or ask --------------------------------------------------------------
signin=ask
(( app_there )) && signin=$(scl_plist_get "$app" SCLSignIn)
: ${signin:=ask}
signin_says() {
  case $signin in
    ask) print -r -- "With several copies running, it asks which one a sign-in link is for." ;;
    last) print -r -- "Sign-in links go to the copy you used last (sign-in last)." ;;
    *) print -r -- "Sign-in links go to $signin." ;;
  esac
}

# --- status ---------------------------------------------------------------------------------------------------------
if [[ $1 == status ]]; then
  if (( ! app_there )); then
    print -r -- "$LABEL isn't installed."
    (( agent_there )) && print -r -- "Its login item is still there: run ./router.sh uninstall to remove it."
  elif running; then
    print -r -- "$LABEL is running."
  else
    print -r -- "$LABEL is installed but isn't running. Run ./router.sh install to start it."
  fi
  has=$(links_go_to) || die "Couldn't check which app has the claude:// links."
  case $has in
    $ROUTER_ID) print -r -- "A claude:// link goes to the router." ;;
    $CLAUDE_BUNDLE_ID) print -r -- "A claude:// link goes to Claude." ;;
    '') print -r -- "No app has the claude:// links." ;;
    *) print -r -- "A claude:// link goes to another app, $has. The router leaves that alone." ;;
  esac
  (( app_there )) && signin_says
  exit 0
fi

# --- uninstall ------------------------------------------------------------------------------------------------------
if [[ $1 == uninstall ]]; then
  (( app_there || agent_there )) || die "$LABEL isn't installed."
  # Stopped first, or it would take the links back
  stop_router || die "Couldn't stop $LABEL, so nothing was removed. Try again."
  if [[ $(links_go_to) == $ROUTER_ID ]]; then
    give_links_to $CLAUDE_BUNDLE_ID && [[ $(links_go_to) == $CLAUDE_BUNDLE_ID ]] ||
      print -u2 -r -- "Note: couldn't give the claude:// links back. Claude takes them itself when you next open it."
  fi
  /bin/rm -f -- "$agent" || die "Could not remove $agent."
  if (( app_there )); then
    "$LSREGISTER" -u "$app" 2>/dev/null || true
    /bin/rm -rf -- "$app" || die "Could not remove $app."
  fi
  print -r -- "Removed $LABEL. Your copies of Claude and their data weren't touched."
  exit 0
fi

# --- sign-in: which copy, then the same steps as an update ----------------------------------------------------------
if [[ $1 == sign-in ]]; then
  (( app_there )) || die "$LABEL isn't installed. Run ./router.sh install first."
  if [[ ${(L)2} == (ask|last) ]]; then
    signin=${(L)2}
  else
    list=$(/bin/zsh -f "$app/Contents/Resources/copies.zsh") ||
      die "Couldn't check which copies of Claude are running. Nothing was changed."
    typeset -aU known=(Claude)
    for a in ${(f)"$(scl_our_apps)"}; do known+=${a:t:r}; done
    for a in ${(f)list}; do known+=${a#*$'\t'}; done
    # Ignoring case, as the router does when it compares
    fits=()
    for a in $known; do [[ ${(L)a} == ${(L)2} || ${(L)a} == "claude ${(L)2}" ]] && fits+=$a; done
    (( ${#fits} )) || die "No copy of Claude is called \"$2\". Known now: ${(j:, :)known}. A copy install.sh didn't make must be running."
    (( ${#fits} == 1 )) || die "\"$2\" fits more than one copy: ${(j:, :)fits}. Nothing was changed."
    signin=$fits[1]
  fi
fi

# --- install: checks ------------------------------------------------------------------------------------------------
[[ -x $CLAUDE ]] || die "Claude.app was not found in /Applications. Install Claude first, then run this again."
has=$(links_go_to) || die "Couldn't check which app has the claude:// links. Nothing was changed."
[[ $has == $CLAUDE_BUNDLE_ID || $has == $ROUTER_ID || -z $has ]] ||
  die "Another app, $has, has the claude:// links, so nothing was changed. To use the router, give them back to Claude first."

# --- Build it next to the target (D12) -----------------------------------------------------------------------------
/bin/mkdir -p -- "$apps" "$agents" || die "Could not create $apps and $agents."
stage=$(/usr/bin/mktemp -d "$apps/.second-claude-launcher.XXXXXX") || die "Could not create a temporary folder in $apps."
keep_stage=0
cleanup() { (( keep_stage )) || /bin/rm -rf -- "$stage" }
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

new="$stage/new/$LABEL.app"
/bin/mkdir -p -- "$stage/new" || die "Could not build the app."
as_text() { local s=${1//\\/\\\\}; print -r -- "\"${s//\"/\\\"}\"" }    # as an AppleScript text
{
  print -r -- 'use framework "Foundation"'
  print -r -- 'use framework "AppKit"'
  print -r -- 'use scripting additions'
  print -r -- "property OSASCRIPT : $(as_text "$OSASCRIPT")"
  print -r -- "property ROUTER_ID : $(as_text "$ROUTER_ID")"
  print -r -- "property CLAUDE_APP : $(as_text "$CLAUDE_APP")"
  print -r -- "property MAIN_DATA : $(as_text "$main_data")"
  print -r -- "property SIGN_IN : $(as_text "$signin")"
  cat -- "$HERE/lib/router.applescript" "$HERE/lib/route.applescript" "$HERE/lib/sessions.applescript"
} > "$stage/router.applescript" || die "Could not write the router's program."
# It reports its signing on stderr even when all is well: shown only if it fails
said=$(/usr/bin/osacompile -s -o "$new" "$stage/router.applescript" 2>&1) ||
  die "Could not build the router; nothing was changed. $said"

{
  print -r -- '#!/bin/zsh'
  print -r -- "PS=${(q-)PS}"
  print -r -- "APPS=${(q-)apps}"
  print -r -- "MAIN_DATA=${(q-)main_data}"
  cat -- "$HERE/lib/copies.zsh"
} > "$new/Contents/Resources/copies.zsh" && /bin/cp -- "$HERE/lib/router.js" "$new/Contents/Resources/router.js" ||
  die "Could not build the app."

info="$new/Contents/Info.plist"
/usr/bin/plutil -replace CFBundleIdentifier -string "$ROUTER_ID" "$info" &&
  /usr/bin/plutil -replace CFBundleName -string "$LABEL" "$info" &&
  /usr/bin/plutil -replace SCLRouter -bool true "$info" &&
  /usr/bin/plutil -replace SCLSignIn -string "$signin" "$info" &&
  /usr/bin/plutil -replace LSUIElement -bool true "$info" &&
  /usr/bin/plutil -replace CFBundleURLTypes -json \
    '[{"CFBundleURLName":"Claude link","CFBundleURLSchemes":["claude"]}]' "$info" ||
  die "Could not write the app's Info.plist."
[[ -x $new/Contents/MacOS/applet ]] || die "The built app has no program; nothing was changed."
# osacompile signed it before those changes: sign it again, for this Mac only
/usr/bin/codesign --force --sign - "$new" 2>/dev/null || die "Could not sign the app; nothing was changed."

cat > "$stage/agent.plist" <<EOF || die "Could not write the login item."
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key><string>$ROUTER_ID</string>
	<key>ProgramArguments</key><array><string>$(scl_xml "$program")</string></array>
	<key>AssociatedBundleIdentifiers</key><array><string>$ROUTER_ID</string></array>
	<key>RunAtLoad</key><true/>
	<key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
	<key>LimitLoadToSessionType</key><string>Aqua</string>
</dict>
</plist>
EOF

# --- Swap: old aside, new in, old back if that fails (D12) ---------------------------------------------------------
print -r -- "$LABEL starts at login: macOS may say that a background item was added."
stop_router || die "Couldn't stop the running $LABEL. Nothing was changed."
if (( app_there )); then
  "$MV" -- "$app" "$stage/old.app" || { start_router; die "Could not move the old app aside. Nothing was changed." }
fi
if [[ -e $app || -L $app ]] || ! "$MV" -- "$new" "$app"; then
  if (( app_there )); then
    if [[ ! -e $app ]] && "$MV" -- "$stage/old.app" "$app"; then
      (( agent_there )) && start_router
      die "Could not put the new app in place. The old one is back, unchanged."
    fi
    keep_stage=1
    die "Could not put the new app in place, nor the old one back. The old app is in $stage/old.app: move it back to $apps yourself."
  fi
  die "Could not put the new app in $apps."
fi
/bin/cp -- "$stage/agent.plist" "$agent" || die "Could not write $agent. Run ./router.sh uninstall, then try again."
"$LSREGISTER" -f "$app" || print -u2 -r -- "Note: macOS didn't take note of the app yet."

# --- Start it, then give it the links ------------------------------------------------------------------------------
if ! start_router; then
  [[ $has == $ROUTER_ID ]] && give_links_to $CLAUDE_BUNDLE_ID
  die "Couldn't start $LABEL, so Claude keeps the claude:// links. Run ./router.sh install again, or uninstall."
fi
give_links_to $ROUTER_ID
[[ $(links_go_to) == $ROUTER_ID ]] ||
  die "$LABEL is running, but macOS didn't give it the claude:// links. It keeps trying: check with ./router.sh status."

(( app_there )) && print -r -- "Updated $app." || print -r -- "Made $app."
print -r -- "A claude:// link now goes to the copy of Claude you used last."
signin_says
print -r -- "To remove it: ./router.sh uninstall"
exit 0
