#!/bin/zsh
# Draws the icon that install.sh would make, as a PNG file, and changes nothing else.
# Unofficial: not made or supported by Anthropic. See docs/design.md, "For programs".
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"

usage() {
  cat <<'END'
Usage: ./preview.sh [--badge TEXT] [--color #RRGGBB] <file.png>

Draws the icon that install.sh would make with that badge (default C2) and color (default #009E94). It never replaces
a file. The picture holds Claude's icon: keep it to yourself.
END
}

badge=$SCL_BADGE color=$SCL_COLOR
files=()
while (( $# )); do
  case $1 in
    --badge|--color)
      (( $# >= 2 )) || die_with $E_USAGE "$1 needs a value (see --help)."
      [[ $1 == --badge ]] && badge=$2 || color=$2
      shift 2 ;;
    -h|--help) usage; exit 0 ;;
    --) shift; files+=("$@"); break ;;
    -*) die_with $E_USAGE "Unknown option: $1 (see --help)." ;;
    *) files+=("$1"); shift ;;
  esac
done
(( ${#files} == 1 )) && [[ -n $files[1] ]] || die_with $E_USAGE "Give one file to draw, such as: ./preview.sh icon.png (see --help)."
scl_check_look "$badge" "$color"
file=${files[1]:a}

scl_tools
need_claude
[[ ! -e $file && ! -L $file ]] || die "$file exists already, so it was left alone."
[[ -d ${file:h} ]] || die "There is no folder ${file:h}."
"$OSASCRIPT" -l JavaScript "$HERE/lib/icon.js" "$CLAUDE_APP" "$file" "$badge" "$color" >/dev/null && [[ -s $file ]] ||
  die "Could not draw the icon."
exit 0
