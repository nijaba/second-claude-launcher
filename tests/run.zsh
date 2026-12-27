#!/bin/zsh
# Runs every test, or those whose ID starts with $1. Each test gets a temporary HOME and stand-ins for Claude, ps,
# osascript, lsregister and killall, so nothing real is touched.
emulate -L zsh
setopt pipe_fail

ROOT=${0:A:h:h}
source "$ROOT/tests/helpers.zsh"
source "$ROOT/tests/launcher_tests.zsh"
source "$ROOT/tests/install_tests.zsh"
source "$ROOT/tests/uninstall_tests.zsh"
source "$ROOT/tests/router_tests.zsh"
source "$ROOT/tests/status_tests.zsh"
source "$ROOT/tests/background_tests.zsh"
source "$ROOT/tests/update_tests.zsh"
source "$ROOT/tests/repo_tests.zsh"

filter=${1:-}
pass=0 fail=0 nl=$'\n'
failed=()

# Every ID in the plan is used, and every used ID is in the plan
plan_ids=(${(f)"$(grep -oE '^\| [A-Z][0-9]+ \|' "$ROOT/docs/test-plan.md" | tr -d '| ')"})
test_names=(${(ok)functions[(I)test_*]})
used_ids=(${(u)${${test_names#test_}%%_*}})
missing=(${plan_ids:|used_ids})
unknown=(${used_ids:|plan_ids})
if (( ${#missing} || ${#unknown} )); then
  print -r -- "Plan check failed. In the plan without a test: ${missing[*]:-none}. Tests not in the plan: ${unknown[*]:-none}"
  exit 1
fi

for scl_test in $test_names; do
  id=${${scl_test#test_}%%_*}
  [[ -z $filter || $id == ${filter}* ]] || continue
  # resolved as install resolves the home folder: on macOS the temporary folder is under a link (/var)
  T=$(cd -- "$(mktemp -d "${TMPDIR:-/tmp}/scl-test.XXXXXX")" && pwd -P) || exit 1
  # err_return: a test stops at its first failed check
  if out=$( (setopt err_return; setup_env && $scl_test) 2>&1 ); then
    (( ++pass )); print -r -- "ok    $scl_test"
  else
    (( ++fail )); failed+=$scl_test; print -r -- "FAIL  $scl_test"; print -r -- "      ${out//$nl/$nl      }"
  fi
  rm -rf -- "$T"

done

print -r -- "$pass passed, $fail failed"
(( fail == 0 ))
