# SecundOh's one login item (design D60), for borders.sh, router.sh, reminder.sh, shortcuts.sh and status.sh. It starts SecundOh hidden
# at login. Its arguments say what is on, and SecundOh reads them again whenever the file changes: so this file is the only
# place where these settings are kept, and changing one restarts nothing.
#   SecundOh --background [borders] [links] [reminder] [shortcuts] [sign-in=<choice>]

BG_FEATURES=(borders links reminder shortcuts)
bg_agent=$REAL_HOME/Library/LaunchAgents/$BACKGROUND_ID.plist
bg_domain=gui/$UID

# Sets bg_program, bg_on (what is on) and bg_signin from the login item. Fails if there is one that isn't ours.
bg_read() {
  bg_program= bg_on=() bg_signin=
  [[ -e $bg_agent || -L $bg_agent ]] || return 0
  [[ -f $bg_agent && ! -L $bg_agent ]] || return 1
  local i=2 a
  bg_program=$(/usr/bin/plutil -extract ProgramArguments.0 raw -o - "$bg_agent" 2>/dev/null) || return 1
  [[ $(/usr/bin/plutil -extract ProgramArguments.1 raw -o - "$bg_agent" 2>/dev/null) == --background ]] || return 1
  while a=$(/usr/bin/plutil -extract ProgramArguments.$i raw -o - "$bg_agent" 2>/dev/null); do
    case $a in
      sign-in=*) bg_signin=${a#sign-in=} ;;
      *) bg_on+=$a ;;
    esac
    (( ++i ))
  done
}
bg_read_ours() { bg_read || die_with $E_NOT_OURS "$bg_agent wasn't made by SecundOh, so it was left alone." }
bg_has() { (( ${bg_on[(Ie)$1]} )) }
bg_loaded() { "$LAUNCHCTL" print "$bg_domain/$BACKGROUND_ID" >/dev/null 2>&1 }
bg_running() { [[ "$("$LAUNCHCTL" print "$bg_domain/$BACKGROUND_ID" 2>/dev/null)" == *"state = running"* ]] }

# Prints the SecundOh to start, or fails: one that can run hidden, in an Applications folder
bg_find_app() {
  local a
  for a in "$REAL_HOME/Applications/SecundOh.app" "$SHARED_APPS/SecundOh.app"; do
    [[ -x $a/Contents/MacOS/SecundOh && $(scl_plist_get "$a" CFBundleIdentifier) == $SECUNDOH_ID &&
       $(scl_plist_get "$a" SCLBackground) == true ]] && { print -r -- "$a"; return 0 }
  done
  return 1
}
bg_need_app() {
  bg_app=$(bg_find_app) ||
    die_with $E_NO_APP "SecundOh.app isn't in an Applications folder, or is too old. This needs it. Nothing was changed."
}

# Makes launchd forget it. It ends SecundOh if it still runs.
bg_unload() {
  local i
  bg_loaded || return 0
  "$LAUNCHCTL" bootout "$bg_domain/$BACKGROUND_ID" 2>/dev/null
  for i in {1..25}; do bg_loaded || return 0; sleep 0.2; done
  return 1
}

bg_text() {
  local a
  print -r -- '<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>'
  print -r -- "	<key>Label</key><string>$BACKGROUND_ID</string>"
  print -r -- "	<key>ProgramArguments</key><array>"
  for a in "$1" --background $bg_on ${bg_signin:+"sign-in=$bg_signin"}; do print -r -- "		<string>$(scl_xml "$a")</string>"; done
  print -r -- "	</array>
	<key>AssociatedBundleIdentifiers</key><array><string>$SECUNDOH_ID</string></array>
	<key>RunAtLoad</key><true/>
	<key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
	<key>LimitLoadToSessionType</key><string>Aqua</string>
	<key>ProcessType</key><string>Interactive</string>
</dict>
</plist>"
}

# Saves bg_on and bg_signin, and starts SecundOh (bg_app) if it isn't running. If that fails, all is as before.
bg_save() {
  local before=$bg_program program=$bg_app/Contents/MacOS/SecundOh new=$bg_agent.new old=
  /bin/mkdir -p -- "${bg_agent:h}" || die "Could not create ${bg_agent:h}."
  bg_on=(${(@)BG_FEATURES:*bg_on})
  bg_text "$program" > "$new" || { /bin/rm -f -- "$new"; die "Could not write $bg_agent. Nothing was changed." }
  [[ -z $before ]] || old=$(<"$bg_agent")
  # In one step, as SecundOh may read it at any time
  /bin/mv -f -- "$new" "$bg_agent" || { /bin/rm -f -- "$new"; die "Could not write $bg_agent. Nothing was changed." }
  [[ -z $before || $before == $program ]] && bg_running && return 0
  bg_unload && "$LAUNCHCTL" bootstrap "$bg_domain" "$bg_agent" && return 0
  if [[ -n $before ]]; then print -r -- "$old" > "$bg_agent"; else /bin/rm -f -- "$bg_agent"; fi
  die "Couldn't start SecundOh in the background, so nothing was changed. Try again."
}

# bg_turn_on <feature>
bg_turn_on() {
  local first=0
  [[ -n $bg_program ]] || first=1
  bg_has $1 || bg_on+=$1
  bg_save
  (( first )) && print -r -- "SecundOh now starts at login, hidden. macOS may say that a background item was added."
  return 0
}

# bg_turn_off <feature>. With nothing left on, the login item goes, and SecundOh ends by itself unless its window is open.
bg_turn_off() {
  local i
  bg_has $1 || return 0
  bg_on=(${(@)bg_on:#$1})
  [[ $1 != links ]] || bg_signin=
  if (( ${#bg_on} )); then
    bg_app=${bg_program%/Contents/MacOS/SecundOh}
    # Even if that app is gone: then there is nothing to start
    if [[ -x $bg_program ]]; then bg_save; else bg_text "$bg_program" > "$bg_agent"; fi
    return
  fi
  /bin/rm -f -- "$bg_agent" || die "Could not remove $bg_agent."
  for i in {1..15}; do
    bg_running || { bg_unload; return 0 }
    sleep 0.2
  done
  return 0
}
