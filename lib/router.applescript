-- The link router's applet. router.sh puts this after its "use" lines and settings (OSASCRIPT, ROUTER_ID, CLAUDE_APP,
-- MAIN_DATA, SIGN_IN) and adds lib/route.applescript, which chooses the copy, and lib/sessions.applescript. It keeps no log, and never shows a link or passes one to
-- another program: a link can hold a sign-in code (design D26).

property lastUsed : ""

on run
	set notices to current application's NSWorkspace's sharedWorkspace()'s notificationCenter()
	notices's addObserver:me selector:"appActivated:" |name|:(current application's NSWorkspaceDidActivateApplicationNotification) object:(missing value)
	my scl_keep_quietly()
end run

on appActivated:notification
	try
		set a to (notification's userInfo()'s objectForKey:(current application's NSWorkspaceApplicationKey))
		if (a's bundleIdentifier() as text) is "com.anthropic.claudefordesktop" then set lastUsed to (a's processIdentifier() as integer) as text
	end try
end appActivated:

on idle
	my scl_keep_quietly()
	return 2
end idle

on open location u
	try
		my scl_route(u)
	on error
		my svcAlert("Couldn't open a link in Claude. Click it again.")
	end try
end open location

on scl_keep_quietly()
	try
		my scl_keep()
	end try
end scl_keep_quietly

on resource(f)
	return quoted form of (POSIX path of (path to me) & "Contents/Resources/" & f)
end resource

on svcCopies()
	return my scl_parse_copies(do shell script "/bin/zsh -f " & my resource("copies.zsh"))
end svcCopies

-- Whether the copy with that process ID has that session
on svcHas(sid, p)
	set folders to my scl_parse_copies(do shell script "/bin/zsh -f " & my resource("copies.zsh") & " folders")
	return my scl_folder_has(my scl_name_of(p, folders), sid)
end svcHas

on svcMainHas(sid)
	return my scl_folder_has(MAIN_DATA, sid)
end svcMainHas

on svcLast()
	return lastUsed
end svcLast

on svcSignIn()
	return SIGN_IN
end svcSignIn

-- The one of these copies whose window is most in front, or ""
on svcFront(pids)
	set oldDelimiters to AppleScript's text item delimiters
	set AppleScript's text item delimiters to " "
	set t to pids as text
	set AppleScript's text item delimiters to oldDelimiters
	return do shell script quoted form of OSASCRIPT & " -l JavaScript " & my resource("router.js") & " front " & t
end svcFront

on svcAsk(what, theNames, theDefault)
	set preselected to {}
	if theDefault is not "" then set preselected to {theDefault}
	activate
	set chosen to choose from list theNames with title "Claude Link Router" with prompt "Which Claude is this for? You opened " & what & "." default items preselected OK button name "Open"
	if chosen is false then return ""
	return item 1 of chosen
end svcAsk

on svcSend(p, u)
	set D to current application's NSAppleEventDescriptor
	set target to D's descriptorWithProcessIdentifier:(p as integer)
	-- GURL/GURL, the event macOS itself sends for a link; the link is its direct object (----)
	set e to D's appleEventWithEventClass:1196773964 eventID:1196773964 targetDescriptor:target returnID:-1 transactionID:0
	e's setParamDescriptor:(D's descriptorWithString:u) forKeyword:757935405
	-- 1: no reply wanted; 131072: don't ask for permission in the middle of a link, fail instead
	set {r, problem} to e's sendEventWithOptions:131073 |timeout|:5 |error|:(reference)
	if problem is not missing value then error "not sent"
end svcSend

-- A link alone can leave the copy behind, if its window is closed or in another Space (D29)
on svcShow(p)
	set D to current application's NSAppleEventDescriptor
	set target to D's descriptorWithProcessIdentifier:(p as integer)
	-- aevt/rapp, the event macOS sends when the Dock icon of a running app is clicked
	set e to D's appleEventWithEventClass:1635083896 eventID:1918988400 targetDescriptor:target returnID:-1 transactionID:0
	e's sendEventWithOptions:131073 |timeout|:5 |error|:(missing value)
	set a to current application's NSRunningApplication's runningApplicationWithProcessIdentifier:(p as integer)
	-- 1 + 2: all its windows, and even if another app is in front
	if a is not missing value then a's activateWithOptions:3
end svcShow

on svcOpenMain(u)
	set link to current application's NSURL's URLWithString:u
	set app_ to current application's NSURL's fileURLWithPath:CLAUDE_APP
	set how to current application's NSWorkspaceOpenConfiguration's configuration()
	if link is missing value then error "not a link"
	current application's NSWorkspace's sharedWorkspace()'s openURLs:{link} withApplicationAtURL:app_ configuration:how completionHandler:(missing value)
end svcOpenMain

on svcAlert(t)
	activate
	display alert "Claude Link Router" message t giving up after 60
end svcAlert

-- The bundle ID of the app that has claude://, or ""
on svcHandler()
	set probe to current application's NSURL's URLWithString:"claude://x"
	set holder to current application's NSWorkspace's sharedWorkspace()'s URLForApplicationToOpenURL:probe
	if holder is missing value then return ""
	set b to current application's NSBundle's bundleWithURL:holder
	if b is missing value then return ""
	return b's bundleIdentifier() as text
end svcHandler

on svcTake()
	do shell script quoted form of OSASCRIPT & " -l JavaScript " & my resource("router.js") & " set " & quoted form of ROUTER_ID
end svcTake
