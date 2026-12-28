#!/bin/zsh
# Makes or updates ~/Applications/Claude <Name>.app: a second Claude with its own account, data and Dock icon.
# Unofficial: not made or supported by Anthropic. See README.md and docs/design.md.
emulate -R zsh
setopt no_unset pipe_fail
export LC_ALL=C

HERE=${0:A:h}
source "$HERE/lib/common.zsh"
source "$HERE/lib/find.zsh"
source "$HERE/lib/setup.zsh"

usage() {
  cat <<'EOF'
Usage: ./install.sh [options] <Name>

Makes ~/Applications/Claude <Name>.app, a second Claude with its own account, data and Dock icon.
Run it again to update the app; its data is never touched. Name: 1 to 30 letters and digits, such as Work.

Options (on a reinstall, those left out keep their earlier value):
  --badge TEXT       badge text on the icon, 1 to 3 letters or digits (default C2)
  --color #RRGGBB    badge color (default #009E94)
  --base claude      put the badge on Claude's icon as macOS shows it now (default)
  --base orange      put it on the icon in Claude.app's own file, white on orange
  --picture FILE     put it on a picture of yours, cropped to a square; the app keeps a copy
  --data FOLDER      its folder, inside your home folder (default ~/.claude-instances/<name in lowercase>)
  --no-icon          make no icon (the app shows the generic app icon); --icon makes one again
  --no-command       make no terminal command (claude-<name in lowercase>); --command makes it again
  --no-dock-restart  don't restart the Dock when an existing app's icon changes
  --copy-setup       copy your main Claude's CLAUDE.md, rules, skills, agents, commands and output styles for the Code tab, once;
                     what is there already stays, and chats, sign-in, settings and plugins are never copied
  -h, --help         this help

For programs that run this without a terminal:
  --accept-files-in FOLDER  use the data folder although it already has files; FOLDER must name that same folder
  --no-path-check           say nothing of your PATH, which a program may not know
EOF
}

badge= color= base= picture= data= icon= command= dock_restart=1 accept= path_check=1 copy_setup=0
names=()
while (( $# )); do
  case $1 in
    --badge|--color|--base|--picture|--data|--accept-files-in)
      (( $# >= 2 )) || die_with $E_USAGE "$1 needs a value (see --help)."
      case $1 in
        --badge) badge=$2 ;;
        --color) color=$2 ;;
        # The last of these two counts
        --base) [[ $2 != picture ]] || die_with $E_USAGE "--base must be claude or orange. For a picture of yours, use --picture."
          base=$2 picture= ;;
        --picture) base=picture picture=${2:a} ;;
        --data) data=$2 ;;
        --accept-files-in) accept=$2 ;;
      esac
      shift 2 ;;
    --no-icon) icon=false; shift ;;
    --icon) icon=true; shift ;;
    --no-command) command=false; shift ;;
    --command) command=true; shift ;;
    --no-dock-restart) dock_restart=0; shift ;;
    --no-path-check) path_check=0; shift ;;
    --copy-setup) copy_setup=1; shift ;;
    -h|--help) usage; exit 0 ;;
    --) shift; names+=("$@"); break ;;
    -*) die_with $E_USAGE "Unknown option: $1 (see --help)." ;;
    *) names+=("$1"); shift ;;
  esac
done
(( ${#names} == 1 )) || die_with $E_USAGE "Give one name, such as: ./install.sh Work (see --help)."
name=$names[1]
why=$(scl_check_name "$name") || die_with $E_USAGE "$why"
slug=${(L)name}

scl_tools
scl_real_home
need_claude
version=$(scl_version) || exit 1

apps=$REAL_HOME/Applications
app="$apps/Claude $name.app"
label="Claude $name"

# --- Its own app, or none (design: "Only its own apps") ---------------------------------------------------------
existing=0 rec_data= rec_badge= rec_color= rec_base= rec_icon= rec_command=
if [[ -e $app || -L $app ]]; then
  scl_is_ours "$app" ||
    die_with $E_NOT_OURS "$app exists and wasn't made by this installer, so it was left alone. Rename it or pick another name."
  rec_name=$(scl_plist_get "$app" SCLName)
  [[ $rec_name == $name ]] ||
    die "Claude $rec_name already uses that name, ignoring case. Use the name $rec_name to update it, or pick another."
  existing=1
  rec_data=$(scl_plist_get "$app" SCLDataDir)
  rec_badge=$(scl_plist_get "$app" SCLBadge)
  rec_color=$(scl_plist_get "$app" SCLColor)
  rec_base=$(scl_plist_get "$app" SCLBase)
  rec_icon=$(scl_plist_get "$app" SCLIcon)
  rec_command=$(scl_plist_get "$app" SCLCommand)
fi

# Other apps made by install: their slug and their folder
others=()
for a in ${(f)"$(scl_our_apps)"}; do
  (( existing )) && scl_same "$a" "$app" && continue
  [[ $(scl_plist_get "$a" SCLSlug) == $slug ]] &&
    die "${a:t:r} already uses the name $name, ignoring case. Pick another name."
  others+=("${a:t:r}"$'\t'"$(scl_plist_get "$a" SCLDataDir)")
done

# --- Settings: given, recorded, or the default (D14) -------------------------------------------------------------
badge=${badge:-${rec_badge:-$SCL_BADGE}}
color=${color:-${rec_color:-$SCL_COLOR}}
icon=${icon:-${rec_icon:-true}}
command=${command:-${rec_command:-true}}
scl_check_look "$badge" "$color"
base=${base:-${rec_base:-claude}}
if [[ $base == picture && -z $picture ]]; then
  picture=$app/Contents/Resources/Base.png
  [[ -f $picture ]] || die "The picture for its icon is missing from $app. Give it again with --picture FILE, or use --base claude."
fi
scl_check_base "$base" "$picture"

if [[ -n $data ]]; then
  real_data=$(scl_resolve_data "$data") || die "$real_data"
elif [[ -n $rec_data ]]; then
  real_data=$(scl_resolve_data "$rec_data") || die "Its recorded folder can't be used any more: $real_data"
else
  real_data=$(scl_resolve_data "$REAL_HOME/.claude-instances/$slug") || die "$real_data"
fi

# --- Folders it must not overlap (D11, D18) ----------------------------------------------------------------------
scl_inside "$REAL_HOME" "$real_data" && die "The data folder can't be your home folder or contain it: $real_data"
for p in "$REAL_HOME/.claude" "$REAL_HOME/Library/Application Support/Claude"; do
  scl_overlap "$real_data" "$p" && die "The data folder can't be, contain or be inside $p, which the main Claude uses."
done
for o in $others; do
  scl_overlap "$real_data" "${o#*$'\t'}" &&
    die "The data folder can't be, contain or be inside ${o#*$'\t'}, which ${o%%$'\t'*} uses."
done

# --- Can we mark it as ours? (D10) -------------------------------------------------------------------------------
marker=$real_data/$SCL_MARKER
mark=0 unmarked_note=0
if [[ ! -e $real_data ]]; then
  mark=1
elif [[ -f $marker ]]; then
  [[ "$(<"$marker")" == "slug=$slug" ]] ||
    die "$real_data belongs to another copy ($(<"$marker")). Pick another folder."
elif [[ -z "$(/bin/ls -A -- "$real_data")" ]]; then
  mark=1
elif [[ -n $rec_data ]] && scl_same "$real_data" "$rec_data"; then
  unmarked_note=0    # already in use by this app, as the user confirmed then
elif [[ -n $accept ]] && accepted=$(scl_resolve_data "$accept") && scl_same "$accepted" "$real_data"; then
  unmarked_note=1    # confirmed by naming that very folder again (D39)
else
  [[ -t 0 && -t 1 ]] ||
    die_with $E_FILES "$real_data already has files in it. To use it anyway, run this in Terminal and confirm."
  print -r -- "$real_data already has files in it. $label would use it as it is."
  print -r -- "uninstall.sh --delete-data will never remove that folder."
  print -rn -- "Type yes to use it: "
  read -r answer || answer=
  [[ $answer == yes ]] || die "Nothing was changed."
  unmarked_note=1
fi

# --- Is it running? (D13) ----------------------------------------------------------------------------------------
scl_find_running "${rec_data:-$real_data}/desktop" >/dev/null
running=$?

# --- Build the new app next to the target (D12) ------------------------------------------------------------------
/bin/mkdir -p -- "$apps" || die "Could not create $apps."
stage=$(/usr/bin/mktemp -d "$apps/.second-claude-launcher.XXXXXX") || die "Could not create a temporary folder in $apps."
keep_stage=0
cleanup() { (( keep_stage )) || /bin/rm -rf -- "$stage" }
trap cleanup EXIT
trap 'exit 1' INT TERM HUP

new="$stage/new/Claude $name.app"
/bin/mkdir -p -- "$new/Contents/MacOS" "$new/Contents/Resources" || die "Could not build the app."

program="$new/Contents/MacOS/claude-$slug"
{
  print -r -- '#!/bin/zsh'
  print -r -- "# $label: made by second-claude-launcher's install.sh. To change it, run install.sh again."
  print
  scl_launcher_settings "$name" "$slug" "$real_data"
  print
  cat -- "$HERE/lib/find.zsh"
  print
  cat -- "$HERE/launcher.zsh"
} > "$program" && /bin/chmod 755 "$program" || die "Could not write the app's program."
/bin/zsh -n "$program" || die "The app's program has a syntax error; nothing was changed."

bool() { [[ $1 == true ]] && print '<true/>' || print '<false/>' }
cat > "$new/Contents/Info.plist" <<EOF || die "Could not write the app's Info.plist."
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleName</key><string>$label</string>
	<key>CFBundleDisplayName</key><string>$label</string>
	<key>CFBundleIdentifier</key><string>$SCL_BUNDLE_PREFIX.$slug</string>
	<key>CFBundleExecutable</key><string>claude-$slug</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>CFBundleShortVersionString</key><string>1.0</string>
	<key>LSMinimumSystemVersion</key><string>13.0</string>
	<key>NSHighResolutionCapable</key><true/>
	<key>SecondClaudeLauncher</key><true/>
	<key>SCLVersion</key><string>$version</string>
	<key>SCLName</key><string>$name</string>
	<key>SCLSlug</key><string>$slug</string>
	<key>SCLDataDir</key><string>$(scl_xml "$real_data")</string>
	<key>SCLBadge</key><string>$badge</string>
	<key>SCLColor</key><string>$color</string>
	<key>SCLBase</key><string>$base</string>
	<key>SCLIcon</key>$(bool $icon)
	<key>SCLCommand</key>$(bool $command)
</dict>
</plist>
EOF

# The app keeps the picture even without an icon, for when the icon is turned on again
kept=
if [[ $base == picture ]]; then
  kept=$new/Contents/Resources/Base.png
  if [[ $picture == $app/Contents/Resources/Base.png ]]; then
    /bin/cp -- "$picture" "$kept" || die "Could not copy the picture for its icon."
  else
    "$OSASCRIPT" -l JavaScript "$HERE/lib/picture.js" "$picture" "$kept" >/dev/null 2>&1 && [[ -s $kept ]] ||
      die "macOS can't read this as a picture: $picture"
  fi
fi

if [[ $icon == true ]]; then
  png=$stage/icon.png set=$stage/AppIcon.iconset
  "$OSASCRIPT" -l JavaScript "$HERE/lib/icon.js" "$CLAUDE_APP" "$png" "$badge" "$color" "$base" "$kept" >/dev/null ||
    die "Could not draw the icon. Try again, or use --no-icon."
  [[ -s $png ]] || die "Could not draw the icon (no picture came out). Try again, or use --no-icon."
  /bin/mkdir -p -- "$set"
  for s in 16 32 128 256 512; do
    /usr/bin/sips -z $s $s "$png" --out "$set/icon_${s}x${s}.png" >/dev/null &&
      /usr/bin/sips -z $((s * 2)) $((s * 2)) "$png" --out "$set/icon_${s}x${s}@2x.png" >/dev/null ||
      die "Could not resize the icon. Try again, or use --no-icon."
  done
  /usr/bin/iconutil -c icns "$set" -o "$new/Contents/Resources/AppIcon.icns" ||
    die "Could not make the icon file. Try again, or use --no-icon."
fi

# --- Its folders --------------------------------------------------------------------------------------------------
/bin/mkdir -p -- "$real_data" || die "Could not create $real_data."
if (( mark )); then
  print -r -- "slug=$slug" > "$marker" || die "Could not write $marker."
fi
/bin/mkdir -p -- "$real_data/desktop" "$real_data/code" || die "Could not create the folders in $real_data."

# Did the icon change? Compared byte for byte with the old app's (D21)
icon_changed=0
if (( existing )) && [[ $icon == true ]] &&
   ! /usr/bin/cmp -s -- "$app/Contents/Resources/AppIcon.icns" "$new/Contents/Resources/AppIcon.icns"; then
  icon_changed=1
fi

# --- Swap: old aside, new in, old back if that fails (D12) -------------------------------------------------------
if (( existing )); then
  "$MV" -- "$app" "$stage/old.app" || die "Could not move the old app aside. Nothing was changed."
fi
[[ ! -e $app && ! -L $app ]] || die "$app is in the way. Nothing was changed."
if ! "$MV" -- "$new" "$app"; then
  if (( existing )); then
    if [[ ! -e $app ]] && "$MV" -- "$stage/old.app" "$app"; then
      die "Could not put the new app in place. The old one is back, unchanged."
    fi
    keep_stage=1
    die "Could not put the new app in place, nor the old one back. The old app is in $stage/old.app: move it back to $apps yourself."
  fi
  die "Could not put the new app in $apps."
fi

"$LSREGISTER" -f "$app" || print -u2 -r -- "Note: macOS didn't take note of the app yet; it will when it's opened."

# --- The terminal command (D30). The app is in place and works without it, so a problem here is only told ----------
command_file=$(scl_command_path "$slug") command_note=
if [[ $command == false ]]; then
  if scl_command_is_ours "$slug"; then
    /bin/rm -f -- "$command_file" && command_note="Removed its terminal command, $command_file." ||
      command_note="Could not remove its terminal command, $command_file."
  fi
else
  bin=${command_file:h} on_path=0 elsewhere=
  (( path_check )) && for p in $path; do
    scl_same "$p" "$bin" && { on_path=1; continue }
    [[ -z $elsewhere && -f $p/claude-$slug && -x $p/claude-$slug ]] && elsewhere=$p/claude-$slug
  done
  if [[ -e $command_file || -L $command_file ]] && ! scl_command_is_ours "$slug"; then
    command_note="No terminal command was made: $command_file isn't ours, so it was left alone."
  elif [[ -n $elsewhere && ! -e $command_file ]]; then
    command_note="No terminal command was made: you already have a command with that name, $elsewhere."
  elif scl_command_text "$name" "$slug" "$real_data" > "$stage/command" && /bin/chmod 755 "$stage/command" &&
       /bin/mkdir -p -- "$bin" && /bin/mv -f -- "$stage/command" "$command_file"; then
    command_note="In Terminal, claude-$slug runs Claude Code with this account. Sign in there once."
    if (( ! path_check )); then
      command_note+=$'\n'"If Terminal doesn't find it, add this line to ~/.zshrc, then open a new Terminal window:"
    elif (( ! on_path )); then
      command_note+=$'\n'"To use it, add this line to ~/.zshrc, then open a new Terminal window:"
    fi
    (( path_check && on_path )) || command_note+=$'\n'"  export PATH=\"\$HOME/.local/bin:\$PATH\""
  else
    command_note="Could not make its terminal command, $command_file. The app works without it."
  fi
fi

# --- The main Claude's instructions and skills (D65). As above, a problem here is only told ------------------------------
setup_note=
(( ! copy_setup )) || setup_note=$(scl_copy_setup "$real_data/code")

# --- Tell the user -------------------------------------------------------------------------------------------------
(( existing )) && print -r -- "Updated $app." || print -r -- "Made $app."
print -r -- "Its data: $real_data"
if [[ -n $rec_data ]] && ! scl_same "$real_data" "$rec_data"; then
  print -r -- "The old data is still in $rec_data. It wasn't moved or deleted."
fi
(( unmarked_note )) && print -r -- "That folder already had files, so uninstall.sh --delete-data will never remove it."

if (( icon_changed )); then
  if (( dock_restart )); then
    print -r -- "Restarting the Dock so it shows the new icon."
    "$KILLALL" Dock || true
  else
    print -r -- "The Dock may show the old icon until it restarts (or you log in again)."
  fi
fi

case $running in
  0) print -r -- "$label is running. Quit $label and reopen it from its icon for the change to apply." ;;
  2) print -r -- "Couldn't check whether $label is running. If it is, quit it and reopen it from its icon." ;;
esac
(( existing )) || print -r -- "Open it from $apps, sign in, and keep it in the Dock if you like."
[[ -z $command_note ]] || print -r -- "$command_note"
[[ -z $setup_note ]] || print -r -- "$setup_note"
exit 0
