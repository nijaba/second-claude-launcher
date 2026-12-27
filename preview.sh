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
Usage: ./preview.sh [--badge TEXT] [--color #RRGGBB] [--base claude|orange] [--picture FILE] <file.png>

Draws the icon that install.sh would make with that badge (default C2) and color (default #009E94). It never replaces
a file. The picture holds Claude's icon: keep it to yourself.
END
}

badge=$SCL_BADGE color=$SCL_COLOR base=claude picture=
files=()
while (( $# )); do
  case $1 in
    --badge|--color|--base|--picture)
      (( $# >= 2 )) || die_with $E_USAGE "$1 needs a value (see --help)."
      case $1 in
        --badge) badge=$2 ;;
        --color) color=$2 ;;
        --base) [[ $2 != picture ]] || die_with $E_USAGE "--base must be claude or orange. For a picture of yours, use --picture."
          base=$2 picture= ;;
        --picture) base=picture picture=${2:a} ;;
      esac
      shift 2 ;;
    -h|--help) usage; exit 0 ;;
    --) shift; files+=("$@"); break ;;
    -*) die_with $E_USAGE "Unknown option: $1 (see --help)." ;;
    *) files+=("$1"); shift ;;
  esac
done
(( ${#files} == 1 )) && [[ -n $files[1] ]] || die_with $E_USAGE "Give one file to draw, such as: ./preview.sh icon.png (see --help)."
scl_check_look "$badge" "$color"
scl_check_base "$base" "$picture"
file=${files[1]:a}

scl_tools
need_claude
[[ ! -e $file && ! -L $file ]] || die "$file exists already, so it was left alone."
[[ -d ${file:h} ]] || die "There is no folder ${file:h}."
"$OSASCRIPT" -l JavaScript "$HERE/lib/icon.js" "$CLAUDE_APP" "$file" "$badge" "$color" "$base" "$picture" >/dev/null && [[ -s $file ]] ||
  die "Could not draw the icon."
exit 0
