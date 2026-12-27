# Prints the running copies of Claude, one "process ID<tab>name<tab>data folder" per line. Fails if ps does. SecundOh runs
# it with zsh -f for each link. The name is Claude for the main copy, the app's name for one made by install.sh, or else the
# short name of its data folder. Copies that would share a name, ignoring case as the router does, show their whole folder.
emulate -R zsh
setopt pipe_fail
export LC_ALL=C

HERE=${0:A:h:h}
source "$HERE/lib/common.zsh"
scl_tools
scl_real_home
list=$("$PS" -xww -o pid=,comm=) || exit 1

typeset -A made    # desktop folder -> app name
for a in "$REAL_HOME"/Applications/*.app(N); do
  [[ ! -L $a && $(/usr/libexec/PlistBuddy -c 'Print :SecondClaudeLauncher' "$a/Contents/Info.plist" 2>/dev/null) == true ]] || continue
  data=$(/usr/libexec/PlistBuddy -c 'Print :SCLDataDir' "$a/Contents/Info.plist" 2>/dev/null) || continue
  made[$data/desktop]=${a:t:r}
done

pids=()
typeset -A names folders seen
# The app itself, not its helpers: only its program file is called Claude
for p in ${(f)"$(print -r -- "$list" | /usr/bin/awk '/\/Contents\/MacOS\/Claude$/ { print $1 }')"}; do
  cmd=$("$PS" -ww -o command= -p "$p") || continue    # it has just quit
  name=Claude folder=
  if [[ $cmd == *" --user-data-dir="* ]]; then
    folder=${cmd#* --user-data-dir=}; folder=${folder%% --*}
    name=${${folder%/desktop}:t}
    for d in ${(k)made}; do
      # followed by a space or the end, so .../work never matches .../work2
      [[ "$cmd " == *" --user-data-dir=$d "* ]] && name=$made[$d]
    done
  fi
  pids+=$p names[$p]=$name folders[$p]=$folder
  (( ++seen[${(L)name}] ))
done

for p in $pids; do
  name=$names[$p]
  (( seen[${(L)name}] > 1 )) && [[ -n $folders[$p] ]] && name=$folders[$p]
  print -r -- "$p"$'\t'"$name"$'\t'"${folders[$p]:-$(scl_main_data)}"
done
exit 0
