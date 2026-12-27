#!/bin/zsh
# Opens the main Claude, or brings it forward if it runs. macOS alone could pick a copy instead, as they are the same app
# to it. Unofficial: not made or supported by Anthropic. See docs/design.md, "For programs".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: ./open-main.sh

Opens your main Claude, or brings it forward if it is running, even while second Claudes run.
END
}

case ${1:-} in
  -h|--help) usage; exit 0 ;;
esac
(( $# == 0 )) || die_with $E_USAGE "It takes no option (see --help)."

scl_tools
scl_real_home
need_claude
pid=$(scl_find_main)
case $? in
  0) "$OSASCRIPT" -l JavaScript "$HERE/lib/forward.js" "$pid" >/dev/null ||
       die "Claude is running, but could not be brought forward. Click its icon in the Dock." ;;
  1) "$OPEN" -n "$CLAUDE_APP" || die "Claude could not be opened." ;;
  *) die_with $E_CANT_CHECK "Couldn't check whether Claude is already running, so it wasn't started." ;;
esac
exit 0
