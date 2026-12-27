# Prints the running second Claudes made by install.sh, for the colored borders (design D59): one
# "process ID<tab>name<tab>badge color" per line. Fails if ps does: then nobody can tell. Run by the helper with zsh -f.
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h:h}
source "$HERE/lib/common.zsh"
source "$HERE/lib/find.zsh"
scl_tools
scl_real_home

for a in ${(f)"$(scl_our_apps)"}; do
  pid=$(scl_find_running "$(scl_plist_get "$a" SCLDataDir)/desktop")
  case $? in
    0) print -r -- "$pid"$'\t'"Claude $(scl_plist_get "$a" SCLName)"$'\t'"$(scl_plist_get "$a" SCLColor)" ;;
    1) ;;
    *) exit $E_CANT_CHECK ;;
  esac
done
exit 0
