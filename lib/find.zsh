# scl_find_running <desktop folder>
# Prints the process ID of the Claude whose --user-data-dir is exactly that folder.
# Returns 0 if found, 1 if not, 2 if ps failed (then nobody can tell, so callers must not assume it is stopped).
# Uses $PS. Install copies this file into each app's program, so it must stand alone.
scl_find_running() {
  local list p cmd
  list=$("$PS" -xww -o pid=,comm=) || return 2
  # The app itself, not its helpers, which have the same --user-data-dir: only its program file is called Claude
  for p in ${(f)"$(print -r -- "$list" | /usr/bin/awk '/\/Contents\/MacOS\/Claude$/ { print $1 }')"}; do
    cmd=$("$PS" -ww -o command= -p "$p") || continue
    # Followed by a space or the end, so .../work never matches .../work2
    if [[ "$cmd " == *" --user-data-dir=$1 "* ]]; then
      print -r -- "$p"
      return 0
    fi
  done
  return 1
}
