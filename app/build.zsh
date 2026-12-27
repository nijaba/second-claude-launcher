#!/bin/zsh
# Builds app/.build/SecundOh.app from the last commit, and checks it (docs/app-test-plan.md, "The build"). Needs Xcode.
#   app/build.zsh              tests, builds and checks
#   app/build.zsh --install    builds and checks, then puts it in ~/Applications and opens it, for people who use it:
#                              no tests, and no search for personal details, as the app stays on this Mac
#   app/build.zsh --check APP  only checks an app that is already built
# It is signed for this Mac only: signing for other Macs comes with phase 10.
emulate -L zsh
setopt pipe_fail extended_glob null_glob

root=${0:A:h:h}
here=$root/app
app=$here/.build/SecundOh.app
scripts=(install.sh uninstall.sh router.sh borders.sh status.sh open-main.sh update.sh reminder.sh preview.sh launcher.zsh VERSION lib)

die() { print -ru2 -- "build: $1"; exit 1 }

# The words that P1 searches for: this Mac's user and computer names, and the private list
personal_words() {
  local -a words
  words=("$(/usr/bin/id -un)" ${(s: :)"$(/usr/bin/id -F 2>/dev/null)"} "$(/usr/sbin/scutil --get LocalHostName 2>/dev/null)")
  [[ -f $root/tests/personal.local ]] && words+=(${(f)"$(<"$root/tests/personal.local")"})
  print -rl -- ${(M)words:#???*}
}

check_app() {
  local a=$1 bad=0 w f version bin=$1/Contents/MacOS/SecundOh helper=$1/Contents/Helpers/SecundOhBorders.app
  local -a words expected found
  problem() { print -ru2 -- "  $1: $2"; bad=1 }
  [[ -f $bin ]] || die "there is no app at $a."

  # B1: the word itself isn't printed, only where it was found
  words=(${(f)"$(personal_words)"} "$root")
  (( install )) && words=()
  (( install || ${#words} > 1 )) || problem B1 "there is no list of personal details to search for"
  for w in $words; do
    for f in ${(f)"$(LC_ALL=C grep -rlia -F -- "$w" "$a")"}; do
      # The privacy policy's address is allowed, whole (D52)
      [[ -z $(LC_ALL=C sed 's|https://nijalabs.com/privacy/secundoh||g' "$f" | LC_ALL=C grep -lia -F -- "$w") ]] ||
        problem B1 "a personal detail or the build folder is in ${f#$a/}"
    done
  done

  # B2: the scripts are those of the last commit
  local want
  want=$(mktemp -d "${TMPDIR:-/tmp}/secundoh-check.XXXXXX") || die "couldn't make a temporary folder."
  git -C "$root" archive HEAD -- $scripts | tar -x -C "$want" || problem B2 "couldn't read the last commit"
  diff -r "$want" "$a/Contents/Resources/scripts" >&2 || problem B2 "the scripts differ from the last commit"
  version=$(<"$want/VERSION")
  # B4, B5: nothing but these files, so no library, and no icon but the one app/icon.js draws
  expected=(Info.plist MacOS/SecundOh Helpers/SecundOhBorders.app/Contents/{Info.plist,MacOS/SecundOhBorders,_CodeSignature/CodeResources}
            Resources/AppIcon.icns _CodeSignature/CodeResources Resources/scripts/${^${(@)$(print -rl -- $want/**/*(.D))#$want/}})
  rm -rf -- "$want"
  found=(${(@)$(print -rl -- $a/**/*(.D,@D))#$a/Contents/})
  words=(${found:|expected}); (( ! ${#words} )) || problem B4 "unexpected files: $words"
  words=(${expected:|found}); (( ! ${#words} )) || problem B4 "missing files: $words"

  # B3
  [[ $(/usr/bin/plutil -extract CFBundleShortVersionString raw -o - "$a/Contents/Info.plist") == $version ]] ||
    problem B3 "the app's version isn't $version"
  # B5
  for w in "$bin" "$helper/Contents/MacOS/SecundOhBorders"; do
    f=$(xcrun otool -L "$w" | grep '^[[:space:]]' | grep -vE '^[[:space:]]+(/usr/lib/|/System/Library/)')
    [[ -z $f ]] || problem B5 "${w:t} links a library that isn't part of macOS: $f"
    [[ " $(xcrun lipo -archs "$w") " == *' arm64 '* && " $(xcrun lipo -archs "$w") " == *' x86_64 '* ]] ||
      problem B5 "${w:t} isn't built for both processors"
  done
  # B6
  for w in "$a" "$helper"; do
    f=$(/usr/bin/codesign -dvv "$w" 2>&1)
    [[ $f == *'Signature=adhoc'* && $f == *'TeamIdentifier=not set'* ]] || problem B6 "${w:t} isn't signed for this Mac only"
  done
  /usr/bin/codesign --verify --deep --strict "$a" || problem B6 "its signature is broken"
  return $bad
}

# B8: puts the built app in ~/Applications, never over an app that isn't SecundOh, nor one that is open
target=$HOME/Applications/SecundOh.app
can_install() {
  [[ ! -L $target ]] || die "$target is a link, so it wasn't replaced."
  [[ ! -e $target ]] || [[ $(/usr/bin/plutil -extract CFBundleIdentifier raw -o - "$target/Contents/Info.plist" 2>/dev/null) == io.github.nijaba.secundoh ]] ||
    die "$target is another app, so it wasn't replaced. Move or rename it first."
  local -a running
  running=(${(f)"$(/bin/ps -axww -o comm=)"}) && (( ${#running} )) || die "couldn't check whether SecundOh is open."
  (( ! ${running[(Ie)$target/Contents/MacOS/SecundOh]} )) || die "SecundOh is open. Quit it, then run this again."
}

install=0
[[ ${1:-} == --install && $# == 1 ]] && { install=1; shift }
(( install )) && can_install

logs=$(mktemp -d "${TMPDIR:-/tmp}/secundoh-build.XXXXXX") || die "couldn't make a temporary folder."
trap 'rm -rf -- "$logs"' EXIT

if [[ ${1:-} == --check && $# == 2 ]]; then
  # A copy without the tags that Finder and iCloud put on files, which a strict signature check refuses
  /usr/bin/ditto --norsrc --noextattr "${2:A}" "$logs/SecundOh.app" || die "couldn't read $2."
  check_app "$logs/SecundOh.app" || exit 1
  print -r -- "All checks passed."
  exit 0
fi
(( $# == 0 )) || die "usage: app/build.zsh [--install | --check APP]"

[[ -z $(git -C "$root" status --porcelain) ]] || die "there are uncommitted changes. Commit them first."

xcrun --find swift > /dev/null 2>&1 || die "it needs Xcode, free in the App Store. Open it once after installing it."

typeset -A jobs_of
integer last
if (( ! install )); then
print -r -- "Running the tests…"
# Each kind of test at the same time as the others
for kind in ${(fu)"$(grep -oE '^\| [A-Z][0-9]+ \|' "$root/docs/test-plan.md" | tr -d '| 0-9')"}; do
  zsh "$root/tests/run.zsh" $kind > "$logs/$kind" 2>&1 &
  last=$!; jobs_of[$kind]=$last
done
zsh "$here/test.zsh" > "$logs/app" 2>&1 &
last=$!; jobs_of[app]=$last
failed=()
for kind in ${(k)jobs_of}; do wait $jobs_of[$kind] || failed+=$kind; done
if (( ${#failed} )); then
  for kind in $failed; do cat "$logs/$kind" >&2; done
  die "tests failed: $failed."
fi
fi

print -r -- "Building… (this can take a minute or two)"
cd "$here" || exit 1
# A Swift program holds the full path of its source folder, user name included: it is replaced
flags=(-c release -Xswiftc -gnone
       -Xswiftc -file-prefix-map -Xswiftc "$root=/secundoh" -Xcc "-ffile-prefix-map=$root=/secundoh")
build_for() { xcrun swift build $flags --triple $1-apple-macosx14.0 --scratch-path "$here/.build/$1" ${@:2} }
build_both() { build_for $1 --product SecundOh && build_for $1 --product SecundOhBorders }
for arch in arm64 x86_64; do
  build_both $arch > "$logs/$arch" 2>&1 &
  last=$!; jobs_of[$arch]=$last
done
built=()
for arch in arm64 x86_64; do
  wait $jobs_of[$arch] || { cat "$logs/$arch" >&2; die "the build for $arch failed." }
  built+=("$(build_for $arch --show-bin-path)")
done

new=$logs/SecundOh.app
version=$(<"$root/VERSION")
helper=$new/Contents/Helpers/SecundOhBorders.app
mkdir -p "$new/Contents/MacOS" "$new/Contents/Resources/scripts" "$helper/Contents/MacOS" || exit 1
for bin in "$new/Contents/MacOS/SecundOh" "$helper/Contents/MacOS/SecundOhBorders"; do
  xcrun lipo -create ${^built}/${bin:t} -output "$bin" && xcrun strip -Sx "$bin" 2>/dev/null || die "couldn't join the two builds."
done
git -C "$root" archive HEAD -- $scripts | tar -x -C "$new/Contents/Resources/scripts" || die "couldn't copy the scripts."
icons=$logs/AppIcon.iconset
mkdir "$icons" && /usr/bin/osascript -l JavaScript "$here/icon.js" "$logs/icon.png" > /dev/null || die "couldn't draw the icon."
for s in 16 32 128 256 512; do
  /usr/bin/sips -z $s $s "$logs/icon.png" --out "$icons/icon_${s}x$s.png" > /dev/null &&
    /usr/bin/sips -z $((s * 2)) $((s * 2)) "$logs/icon.png" --out "$icons/icon_${s}x$s@2x.png" > /dev/null ||
    die "couldn't size the icon."
done
/usr/bin/iconutil -c icns "$icons" -o "$new/Contents/Resources/AppIcon.icns" || die "couldn't make the icon."
cat > "$new/Contents/Info.plist" <<END
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleExecutable</key><string>SecundOh</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIdentifier</key><string>io.github.nijaba.secundoh</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>SecundOh</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Unofficial: not made or supported by Anthropic.</string>
</dict>
</plist>
END
# Its own app, so that macOS never takes the helper for an open SecundOh
cat > "$helper/Contents/Info.plist" <<END
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>SecundOhBorders</string>
  <key>CFBundleIdentifier</key><string>io.github.nijaba.secundoh.borders</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>SecundOh Borders</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
END
# The inner one first: the outer signature covers it
/usr/bin/codesign --force --sign - "$helper" 2> "$logs/sign" || { cat "$logs/sign" >&2; die "couldn't sign the helper." }
/usr/bin/codesign --force --sign - "$new" 2> "$logs/sign" || { cat "$logs/sign" >&2; die "couldn't sign it." }

print -r -- "Checking…"
check_app "$new" || die "the app failed its checks, and wasn't kept."
rm -rf -- "$app"
mv "$new" "$app" || die "couldn't move it to app/.build."
print -r -- "Made $app (version $version, for this Mac only)."

if (( install )); then
  can_install    # again, as it may have been opened meanwhile
  mkdir -p "$HOME/Applications" && /usr/bin/ditto --norsrc --noextattr "$app" "$logs/SecundOh.app" && rm -rf -- "$target" &&
    mv "$logs/SecundOh.app" "$target" || die "couldn't put it in $HOME/Applications. The built app is in $app."
  print -r -- "Installed $target."
  /usr/bin/open "$target" || die "couldn't open it. Open it from $HOME/Applications."
fi
