# The body of each app's program. install.sh puts before it: #!/bin/zsh, the settings (NAME, SLUG, DATA, DESKTOP,
# CODE, PS, OSASCRIPT, LAUNCHCTL, BACKGROUND_ID, BACKGROUND_AGENT, CLAUDE) and lib/find.zsh. It reads no other setting from outside.
#
# If this copy of Claude is already running, it is asked to come forward and show its window, as a click in the Dock
# does. It is never started twice: Claude doesn't stop two copies from using the same data folder.

fail() {
  "$OSASCRIPT" -e 'on run argv' -e 'display alert (item 1 of argv) message (item 2 of argv) as critical' \
    -e 'end run' "$NAME" "$1"
  exit 1
}

# Its folders. One it creates is marked as its own, so uninstall --delete-data may remove it later.
if [[ ! -d $DATA ]]; then
  /bin/mkdir -p -- "$DATA" && print -r -- "slug=$SLUG" > "$DATA/.second-claude-launcher" ||
    fail "Could not create its folder, $DATA."
fi
/bin/mkdir -p -- "$DESKTOP" "$CODE" || fail "Could not create its folders in $DATA."

# SecundOh in the background, if it is on: started if it isn't running. Claude opens even if that fails.
if [[ -f $BACKGROUND_AGENT ]]; then
  "$LAUNCHCTL" kickstart "gui/$UID/$BACKGROUND_ID" || "$LAUNCHCTL" bootstrap "gui/$UID" "$BACKGROUND_AGENT"
fi >/dev/null 2>&1

pid=$(scl_find_running "$DESKTOP")
found=$?
(( found == 2 )) && fail "Could not check whether it is already running, so it wasn't started."

if (( found == 0 )); then
  "$OSASCRIPT" -l JavaScript - "$pid" <<'JS' || fail "It is running, but could not be brought forward. Click its icon in the Dock."
ObjC.import("AppKit")
function run(argv) {
  const pid = Number(argv[0]), D = $.NSAppleEventDescriptor, error = Ref()
  const event = D.appleEventWithEventClassEventIDTargetDescriptorReturnIDTransactionID(
    0x61657674, 0x72617070, D.descriptorWithProcessIdentifier(pid), -1, 0)    // aevt, rapp: reopen
  event.sendEventWithOptionsTimeoutError(1, 3, error)    // 1: no reply wanted
  if (error[0] && !error[0].isNil()) throw new Error(ObjC.unwrap(error[0].localizedDescription))
  $.NSRunningApplication.runningApplicationWithProcessIdentifier(pid).activateWithOptions(3)
}
JS
  exit 0
fi

# Become Claude (exec) rather than open it: the running Claude then belongs to this app's Dock icon.
# Claude.app itself isn't changed.
[[ -x $CLAUDE ]] || fail "Claude.app was not found in the main Applications folder."
export CLAUDE_CONFIG_DIR=$CODE
exec "$CLAUDE" --user-data-dir="$DESKTOP"
