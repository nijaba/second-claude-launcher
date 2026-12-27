#!/bin/zsh
# Updates every second Claude made by install.sh, and the link router if it is installed, to this version. Settings and
# data are kept. Unofficial: not made or supported by Anthropic. See docs/design.md, "For programs".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"
source "$HERE/lib/find.zsh"

usage() {
  cat <<'END'
Usage: ./update.sh

Updates every second Claude and the link router, if installed, to the version of these scripts. Their settings and data
are kept. If you cloned the repository, run git pull first.
END
}

case ${1:-} in
  '') (( $# == 0 )) || die_with $E_USAGE "update.sh takes no name (see --help)." ;;
  -h|--help) usage; exit 0 ;;
  *) die_with $E_USAGE "Unknown option: $1 (see --help)." ;;
esac

scl_tools
scl_real_home
version=$(scl_version) || exit 1

router=$(scl_router_app)
targets=(${(f)"$(scl_our_apps)"})
scl_is_router "$router" && targets+=$router
if (( ! ${#targets} )); then
  print -r -- "Nothing to update: no second Claude made by install.sh is here."
  exit 0
fi
need_claude

icon_of() { /usr/bin/cksum < "$1/Contents/Resources/AppIcon.icns" 2>/dev/null }

failed=() reopen=() unsure=() icon_changed=0
for a in $targets; do
  label=${a:t:r}
  if [[ $(scl_compare_versions "$(scl_plist_get "$a" SCLVersion)" "$version") == newer ]]; then
    print -r -- "Left alone: $label, made by a newer version ($(scl_plist_get "$a" SCLVersion)) than this one ($version)."
    continue
  fi
  if [[ $a == $router ]]; then
    command=(/bin/zsh -f "$HERE/router.sh" install)
  else
    command=(/bin/zsh -f "$HERE/install.sh" --no-dock-restart -- "$(scl_plist_get "$a" SCLName)")
    scl_find_running "$(scl_plist_get "$a" SCLDataDir)/desktop" >/dev/null
    running=$?
    icon=$(icon_of "$a")
  fi
  # What they print is shown only if they fail: it is meant for one copy at a time
  if ! said=$("${(@)command}" 2>&1 </dev/null); then
    failed+=$label
    print -u2 -r -- "Not updated: $label. $said"
    continue
  fi
  print -r -- "Updated: $label."
  [[ $a == $router ]] && continue
  [[ $(icon_of "$a") == $icon ]] || icon_changed=1
  case $running in
    0) reopen+=$label ;;
    2) unsure+=$label ;;
  esac
done

if (( icon_changed )); then
  print -r -- "Restarting the Dock so it shows the new icons."
  "$KILLALL" Dock || true
fi
for label in $reopen; do
  print -r -- "$label is running. Quit $label and reopen it from its icon for the update to apply."
done
for label in $unsure; do
  print -r -- "Couldn't check whether $label is running. If it is, quit it and reopen it from its icon."
done
(( ${#failed} == 0 )) || die "Not everything was updated. Failed: ${(j:, :)failed}."
exit 0
