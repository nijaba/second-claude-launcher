# Claude Link Router, the separate app that routed links until version 0.5.0. router.sh, update.sh and status.sh only
# recognize it, to move it into SecundOh (design D60).

OLD_ROUTER_LABEL="Claude Link Router"
OLD_ROUTER_ID=$SCL_BUNDLE_PREFIX.link-router
old_router_app=$REAL_HOME/Applications/$OLD_ROUTER_LABEL.app
old_router_agent=$REAL_HOME/Library/LaunchAgents/$OLD_ROUTER_ID.plist

old_router_app_there() { [[ ! -L $old_router_app && $(scl_plist_get "$old_router_app" SCLRouter) == true ]] }
old_router_agent_there() {
  [[ -f $old_router_agent && ! -L $old_router_agent &&
     $(/usr/bin/plutil -extract ProgramArguments.0 raw -o - "$old_router_agent" 2>/dev/null) == "$old_router_app/Contents/MacOS/applet" ]]
}
old_router_there() { old_router_app_there || old_router_agent_there }
old_router_running() { [[ "$("$LAUNCHCTL" print "gui/$UID/$OLD_ROUTER_ID" 2>/dev/null)" == *"state = running"* ]] }
old_router_signin() { old_router_app_there && scl_plist_get "$old_router_app" SCLSignIn }

old_router_stop() {
  local i
  "$LAUNCHCTL" print "gui/$UID/$OLD_ROUTER_ID" >/dev/null 2>&1 || return 0
  "$LAUNCHCTL" bootout "gui/$UID/$OLD_ROUTER_ID" 2>/dev/null
  for i in {1..25}; do
    "$LAUNCHCTL" print "gui/$UID/$OLD_ROUTER_ID" >/dev/null 2>&1 || return 0
    sleep 0.2
  done
  return 1
}

# Only what is ours (D22)
old_router_remove() {
  old_router_agent_there && { /bin/rm -f -- "$old_router_agent" || return 1 }
  if old_router_app_there; then
    "$LSREGISTER" -u "$old_router_app" 2>/dev/null
    /bin/rm -rf -- "$old_router_app" || return 1
  fi
  return 0
}
