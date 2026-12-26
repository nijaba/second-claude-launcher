# Prints the running copies of Claude, one "process ID<tab>name" per line. Fails if ps does.
# router.sh puts before it: #!/bin/zsh and its settings (PS, APPS). The name is Claude for the main copy, the app's
# name for one made by install.sh, or else its data folder.
list=$("$PS" -xww -o pid=,comm=) || exit 1

typeset -A made    # desktop folder -> app name
for a in "$APPS"/*.app(N); do
  [[ ! -L $a && $(/usr/libexec/PlistBuddy -c 'Print :SecondClaudeLauncher' "$a/Contents/Info.plist" 2>/dev/null) == true ]] || continue
  data=$(/usr/libexec/PlistBuddy -c 'Print :SCLDataDir' "$a/Contents/Info.plist" 2>/dev/null) || continue
  made[$data/desktop]=${a:t:r}
done

# The app itself, not its helpers: only its program file is called Claude
for p in ${(f)"$(print -r -- "$list" | /usr/bin/awk '/\/Contents\/MacOS\/Claude$/ { print $1 }')"}; do
  cmd=$("$PS" -ww -o command= -p "$p") || continue    # it has just quit
  name=Claude
  if [[ $cmd == *" --user-data-dir="* ]]; then
    name=
    for d in ${(k)made}; do
      # followed by a space or the end, so .../work never matches .../work2
      [[ "$cmd " == *" --user-data-dir=$d "* ]] && name=$made[$d]
    done
    [[ -n $name ]] || { name=${cmd#* --user-data-dir=}; name=${name%% --*} }
  fi
  print -r -- "$p"$'\t'"$name"
done
exit 0
