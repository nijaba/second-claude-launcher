# Checks on the repository itself

# P1: no personal details. Searches tracked files and commit authors for this Mac's user name, full name and
# computer name, plus any words listed, one per line, in tests/personal.local (git ignores it). The values come from
# the machine running the test, so none of them is written here.
test_P1_no_personal_details() {
  local -a words
  [[ -n ${CI:-} ]] || words+=("$(/usr/bin/id -un)" ${(s: :)"$(/usr/bin/id -F 2>/dev/null)"} \
                              "$(/usr/sbin/scutil --get LocalHostName 2>/dev/null)")
  [[ -f $ROOT/tests/personal.local ]] && words+=(${(f)"$(<"$ROOT/tests/personal.local")"})
  words=(${words:#})
  (( ${#words} )) || return 0
  local w hits authors
  for w in $words; do
    (( ${#w} >= 3 )) || continue
    hits=$(git -C "$ROOT" grep -il -F -- "$w" 2>/dev/null) && fail_test "'$w' found in: ${hits//$'\n'/, }"
    authors=$(git -C "$ROOT" log --format='%an %ae %cn %ce' 2>/dev/null | grep -i -F -- "$w") &&
      fail_test "'$w' found in a commit author"
  done
  return 0
}
