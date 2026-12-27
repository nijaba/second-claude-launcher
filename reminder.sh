#!/bin/zsh
# Turns SecundOh's notifications on or off: when a Claude must be reopened after an update, when a second Claude needs an
# update, or when links stopped working. Unofficial: not made or supported by Anthropic. See docs/design.md, D57.
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: ./reminder.sh on | off

  on     SecundOh, hidden, notifies you when there is something to do: Claudes to quit and reopen after a Claude update,
         second Claudes to update, or links that another app took. Allow its notifications first: the switch in the app
         asks for that
  off    no more notifications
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
  bg_turn_off reminder
  print -r -- "Notifications are off."
else
  bg_need_app
  bg_turn_on reminder
  print -r -- "Notifications are on."
fi
exit 0
