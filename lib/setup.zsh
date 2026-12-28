# The main Claude's instructions and skills for the Code tab, and their copy into a second one (docs/design.md, D65). Only what
# is named here is ever copied. Needs lib/common.zsh. It never shows what is in a file.

SCL_SETUP_FOLDERS=(skills rules agents commands output-styles)

# Prints what the main Claude has to copy, one per line: CLAUDE.md, skills/mine... Names only. None that starts with a dot, nor
# skills/synced, which holds the skills of the account that is signed in.
scl_setup_list() {
  local main=$REAL_HOME/.claude f e
  [[ ! -f $main/CLAUDE.md ]] || print -r -- CLAUDE.md
  for f in $SCL_SETUP_FOLDERS; do
    for e in "$main/$f"/*(N:t); do
      # A name on two lines couldn't be told from two names
      [[ $e != *$'\n'* && ! ( $f == skills && ${(L)e} == synced ) ]] && print -r -- "$f/$e"
    done
  done
  return 0
}

# Copies one entry to a new place, with links that lead to the same places as before. Returns 1 if it can't. Sets
# setup_links=1 if a link leads out of it.
scl_copy_entry() {
  local from=$1 to=$2 l target whole
  if [[ -L $from ]]; then
    [[ -e $from ]] || return 1
    setup_links=1
    /bin/ln -s -- "${from:A}" "$to"
    return
  fi
  /bin/cp -Rp -- "$from" "$to" 2>/dev/null || return 1
  for l in "$from"/**/*(ND@); do
    target=$(/usr/bin/readlink -- "$l") || return 1
    whole=$target
    [[ $target == /* ]] || whole=${l:h:A}/$target
    whole=${whole:a}
    [[ $whole != ${from:A} && $whole != ${from:A}/* ]] || continue
    setup_links=1
    [[ $target == /* ]] || /bin/ln -sfhn -- "$whole" "$to/${l#$from/}" || return 1
  done
}

# True if CLAUDE.md loads a file next to it (@notes.md) that isn't in the new folder
scl_misses_import() {
  local main=$REAL_HOME/.claude name
  for name in ${(f)"$(/usr/bin/grep -oE '(^|[[:space:]])@[^[:space:]~/][^[:space:]]*' "$1/CLAUDE.md" 2>/dev/null)"}; do
    name=${${name#*@}%%[.,;:)]#}
    [[ -f $main/$name && ! -e $1/$name ]] && return 0
  done
  return 1
}

# scl_copy_setup <code folder>: copies what isn't there yet, and prints what it did
scl_copy_setup() {
  setopt local_options extended_glob
  local code=$1 main=$REAL_HOME/.claude e f stage setup_links s
  local -a all failed linked said
  local -aU kept
  local -A count one
  one=(skills skill rules rule agents agent commands command output-styles 'output style')
  all=(${(f)"$(scl_setup_list)"})
  (( ${#all} )) || { print -r -- "Your main Claude has no instructions or skills to copy."; return }
  [[ ! -L $code ]] || { print -r -- "Could not copy your instructions and skills into $code."; return }
  for e in $all; do
    f=${e%%/*}
    # Something of that name is there, or its folder is a link or a file: it stays as it is
    if [[ $f != $e && ( -L $code/$f || ( -e $code/$f && ! -d $code/$f ) ) ]]; then
      kept+=$f
    elif [[ -e $code/$e || -L $code/$e ]]; then
      kept+=$e
    else
      # Only now: with nothing to copy, the folder isn't touched
      if [[ -z $stage ]] && ! stage=$(/usr/bin/mktemp -d "$code/.copying.XXXXXX" 2>/dev/null); then
        print -r -- "Could not copy your instructions and skills into $code."
        return
      fi
      setup_links=0
      if scl_copy_entry "$main/$e" "$stage/new" && { [[ $f == $e ]] || /bin/mkdir -p -- "$code/$f" } &&
         /bin/mv -n -- "$stage/new" "$code/$e" && [[ ! -e $stage/new && ! -L $stage/new ]]; then
        (( ++count[$f] ))
        (( ! setup_links )) || linked+=$e
      else
        failed+=$e
        # What it holds may be read-only
        [[ -L $stage/new ]] || /bin/chmod -R u+rwX "$stage/new" 2>/dev/null
        /bin/rm -rf -- "$stage/new"
      fi
    fi
  done
  [[ -z $stage ]] || /bin/rm -rf -- "$stage"

  (( ! ${count[CLAUDE.md]:-0} )) || said+=CLAUDE.md
  for f in $SCL_SETUP_FOLDERS; do
    s=; (( ${count[$f]:-0} == 1 )) || s=s
    (( ! ${count[$f]:-0} )) || said+="$count[$f] $one[$f]$s"
  done
  (( ! ${#said} )) || print -r -- "Copied from your main Claude, for the Code tab: ${(j:, :)said}."
  (( ! ${#kept} )) || print -r -- "Kept what was already there: ${(Vj:, :)kept}."
  (( ! ${#linked} )) || print -r -- "With a link to a file or folder that both Claudes now use: ${(Vj:, :)linked}."
  (( ! ${#failed} )) || print -r -- "Could not copy: ${(Vj:, :)failed}."
  if (( ${count[CLAUDE.md]:-0} )) && scl_misses_import "$code"; then
    print -r -- "Your CLAUDE.md loads a file next to it that wasn't copied. Copy it yourself, or the new Claude won't find it."
  fi
}
