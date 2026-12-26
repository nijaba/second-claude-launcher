# Prints the running copies of Claude, one "process ID<tab>name" per line. Fails if ps does.
# With the argument folders, it prints each one's data folder instead of its name.
# router.sh puts before it: #!/bin/zsh and its settings (PS, APPS, MAIN_DATA). The name is Claude for the main copy, the app's
# name for one made by install.sh, or else the short name of its data folder. Copies that would share a name, ignoring
# case as AppleScript does, show their whole folder.
list=$("$PS" -xww -o pid=,comm=) || exit 1

typeset -A made    # desktop folder -> app name
for a in "$APPS"/*.app(N); do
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
  if [[ ${1:-} == folders ]]; then
    print -r -- "$p"$'\t'"${folders[$p]:-$MAIN_DATA}"
    continue
  fi
  name=$names[$p]
  (( seen[${(L)name}] > 1 )) && [[ -n $folders[$p] ]] && name=$folders[$p]
  print -r -- "$p"$'\t'"$name"
done
exit 0
