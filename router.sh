#!/bin/zsh
# Turns SecundOh's link router on or off, or checks it: it sends each claude:// link to one of the running copies of
# Claude. Unofficial: not made or supported by Anthropic. See docs/design.md, "Link router".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: ./router.sh install | uninstall | status | sign-in <choice>

For people who run two copies of Claude. macOS can open a claude:// link in the wrong copy; SecundOh, hidden, sends it to
the copy you used last, and asks you which one a sign-in link is for, unless you choose otherwise. SecundOh must be in an
Applications folder.

  install     turns it on, now and at each login, and gives SecundOh the claude:// links. It replaces Claude Link Router,
              the separate app that did this until version 0.5.0, and keeps its setting
  uninstall   gives the links back to Claude. Your copies of Claude and their data aren't touched
  status      says whether it runs, which app has the links, and who gets sign-in links
  sign-in     chooses which copy gets a sign-in link when several run:
                ask       it asks you each time (the usual setting)
                last      the copy you used last
                <copy>    always that copy, such as Work, or Claude for the main one. It asks if that copy isn't running
END
}

case ${1:-} in
  install|uninstall|status) (( $# == 1 )) || { usage >&2; exit $E_USAGE } ;;
  sign-in) (( $# == 2 )) && [[ -n $2 ]] || { usage >&2; exit $E_USAGE } ;;
  '') usage >&2; exit $E_USAGE ;;
  -h|--help) usage; exit 0 ;;
  *) die_with $E_USAGE "Unknown command: $1 (see --help)." ;;
esac

scl_tools
scl_real_home
source "$HERE/lib/background.zsh"
source "$HERE/lib/old-router.zsh"
bg_read_ours

give_links_to() { "$OSASCRIPT" -l JavaScript "$HERE/lib/router.js" set "$1" >/dev/null }
signin_says() {
  case $1 in
    ask) print -r -- "With several copies running, it asks which one a sign-in link is for." ;;
    last) print -r -- "Sign-in links go to the copy you used last (sign-in last)." ;;
    *) print -r -- "Sign-in links go to $1." ;;
  esac
}

case $1 in
  status)
    if bg_has links; then
      bg_running && print -r -- "The link router is on." ||
        print -r -- "The link router is on, but SecundOh isn't running. Run ./router.sh install to start it."
    elif old_router_there; then
      print -r -- "The earlier $OLD_ROUTER_LABEL is installed. Run ./router.sh install to move it into SecundOh."
    else
      print -r -- "The link router is off."
    fi
    has=$(scl_links_go_to) || die "Couldn't check which app has the claude:// links."
    case $has in
      $SECUNDOH_ID) print -r -- "A claude:// link goes to SecundOh." ;;
      $OLD_ROUTER_ID) print -r -- "A claude:// link goes to $OLD_ROUTER_LABEL." ;;
      $CLAUDE_BUNDLE_ID) print -r -- "A claude:// link goes to Claude." ;;
      '') print -r -- "No app has the claude:// links." ;;
      *) print -r -- "A claude:// link goes to another app, $has. SecundOh leaves that alone." ;;
    esac
    if bg_has links; then signin_says "${bg_signin:-ask}"; fi
    exit 0 ;;

  uninstall)
    bg_has links || old_router_there || die "The link router isn't on."
    # Off first, or it would take the links back
    bg_turn_off links
    old_router_stop || die "Couldn't stop $OLD_ROUTER_LABEL. Try again."
    if [[ $(scl_links_go_to) == ($SECUNDOH_ID|$OLD_ROUTER_ID) ]]; then
      give_links_to $CLAUDE_BUNDLE_ID && [[ $(scl_links_go_to) == $CLAUDE_BUNDLE_ID ]] ||
        print -u2 -r -- "Note: couldn't give the claude:// links back. Claude takes them itself when you next open it."
    fi
    old_router_remove
    print -r -- "The link router is off, and Claude has its links back. Your copies of Claude and their data weren't touched."
    exit 0 ;;

  sign-in)
    bg_has links || die "The link router isn't on. Run ./router.sh install first."
    if [[ ${(L)2} == (ask|last) ]]; then
      bg_signin=${(L)2}
    else
      known=$(scl_signin_known) ||
        die_with $E_CANT_CHECK "Couldn't check which copies of Claude are running. Nothing was changed."
      known=(${(f)known})
      fits=(${(f)"$(scl_signin_fits "$2" $known)"})
      (( ${#fits} )) || die_with $E_USAGE "No copy of Claude is called \"$2\". Known now: ${(j:, :)known}. A copy install.sh didn't make must be running."
      (( ${#fits} == 1 )) || die_with $E_USAGE "\"$2\" fits more than one copy: ${(j:, :)fits}. Nothing was changed."
      bg_signin=$fits[1]
    fi
    bg_need_app
    bg_save
    signin_says "$bg_signin"
    exit 0 ;;
esac

# --- install --------------------------------------------------------------------------------------------------------
need_claude
bg_need_app
has=$(scl_links_go_to) || die "Couldn't check which app has the claude:// links. Nothing was changed."
[[ $has == ($CLAUDE_BUNDLE_ID|$SECUNDOH_ID|$OLD_ROUTER_ID) || -z $has ]] ||
  die_with $E_LINKS_TAKEN "Another app, $has, has the claude:// links, so nothing was changed. To use the router, give them back to Claude first."

: ${bg_signin:=$(old_router_signin)}
: ${bg_signin:=ask}
bg_turn_on links
"$LSREGISTER" -f "$bg_app" || print -u2 -r -- "Note: macOS didn't take note of SecundOh yet."
give_links_to $SECUNDOH_ID
[[ $(scl_links_go_to) == $SECUNDOH_ID ]] ||
  die "SecundOh is running, but macOS didn't give it the claude:// links. It keeps trying: check with ./router.sh status."
# Only now that SecundOh has the links
if old_router_there; then
  old_router_stop && old_router_remove && print -r -- "Replaced $OLD_ROUTER_LABEL, which is gone. Its setting is kept." ||
    print -u2 -r -- "Note: couldn't remove $OLD_ROUTER_LABEL. It does nothing now. Run ./router.sh install again."
fi
print -r -- "The link router is on: a claude:// link goes to the copy of Claude you used last."
signin_says "$bg_signin"
print -r -- "To turn it off: ./router.sh uninstall"
exit 0
