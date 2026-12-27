#!/bin/zsh
# Turns on or off the colored borders that SecundOh draws around second Claudes, or says how they are.
# Unofficial: not made or supported by Anthropic. See docs/design.md, "Colored borders".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: ./borders.sh on | off | status

Draws a colored border and a label over the windows of each second Claude made by install.sh, with its name and badge
color. SecundOh draws them, hidden, so that app must be in an Applications folder.

  on        turns them on, now and at each login. Run it again if you moved SecundOh
  off       turns them off
  status    says whether they are on
END
}

case ${1:-} in
  on|off|status) (( $# == 1 )) || { usage >&2; exit $E_USAGE } ;;
  '') usage >&2; exit $E_USAGE ;;
  -h|--help) usage; exit 0 ;;
  *) die_with $E_USAGE "Unknown command: $1 (see --help)." ;;
esac

scl_tools
scl_real_home
source "$HERE/lib/background.zsh"
bg_read_ours

case $1 in
  status)
    if ! bg_has borders; then
      print -r -- "Colored borders are off."
    elif bg_running; then
      print -r -- "Colored borders are on."
    else
      print -r -- "Colored borders are on, but SecundOh isn't running. Run ./borders.sh on to start it."
    fi ;;
  off)
    bg_turn_off borders
    print -r -- "Colored borders are off." ;;
  on)
    bg_need_app
    bg_turn_on borders
    print -r -- "Colored borders are on."
    if scl_windoh_marks; then
      print -r -- "windOh marks your second Claudes too, so you will see two borders. Turn off Second Claude in windOh's settings, or run ./borders.sh off."
    fi ;;
esac
exit 0
