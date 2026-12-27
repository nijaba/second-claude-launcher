#!/bin/zsh
# Runs the Swift tests, and checks their IDs against docs/app-test-plan.md: each A row of phase 9 has a test, and each
# test an A row. Needs Xcode.
emulate -L zsh
setopt pipe_fail
here=${0:A:h}
plan=$here/../docs/app-test-plan.md

ids() { grep -oE '^\| A[0-9]+ \|' | tr -d '| ' }
now=(${(f)"$(sed -n '/^## Phase 9/,/^## Phase 11/p' "$plan" | ids)"})
all=(${(f)"$(ids < "$plan")"})
used=(${(fu)"$(grep -ohE 'func A[0-9]+_' "$here"/Tests/SetupCoreTests/*.swift | sed -E 's/func (A[0-9]+)_/\1/')"})
missing=(${now:|used}) unknown=(${used:|all}) later=(${${all:|now}:|used})
if (( ! ${#now} || ${#missing} || ${#unknown} )); then
  print -r -- "Plan check failed. Without a test: ${missing[*]:-none}. Tests not in the plan: ${unknown[*]:-none}"
  exit 1
fi
print -r -- "Left for phase 11: ${later[*]:-none}"
cd "$here" && xcrun swift test "$@"
