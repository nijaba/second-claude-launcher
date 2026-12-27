#!/bin/zsh
# Turns on or off SecundOh's shortcuts to go to each Claude. Unofficial: not made or supported by Anthropic. See
# docs/design.md, D63.
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: ./shortcuts.sh on | off

  on     Control+Option+Command+1 goes to the main Claude, and the same with 2 to 9 to the second ones, in the order of
         ./status.sh. One that isn't running is opened. SecundOh does it, hidden
  off    no more shortcuts
END
}

case ${1:-} in
  on|off) (( $# == 1 )) || { usage >&2; exit $E_USAGE } ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit $E_USAGE ;;
esac

scl_tools
scl_real_home
source "$HERE/lib/background.zsh"
bg_read_ours

if [[ $1 == off ]]; then
  bg_turn_off shortcuts
  print -r -- "The shortcuts are off."
else
  bg_need_app
  bg_turn_on shortcuts
  print -r -- "The shortcuts are on."
  if scl_windoh_marks; then
    print -r -- "windOh has the same ones. Clear them in its Second Claude settings, or both will answer."
  fi
fi
exit 0
