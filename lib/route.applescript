-- Which copy of Claude gets a claude:// link (design D25). lib/router.applescript has the handlers called svc...,
-- which do the real work; the tests have stand-ins for them. A link can hold a sign-in code: only svcSend and
-- svcOpenMain are given it (D26).

on scl_route(u)
	set signIn to my scl_is_sign_in(u)
	set what to "a link"
	if signIn then set what to "a sign-in link"
	try
		set copies to my svcCopies()
	on error
		my svcAlert("Couldn't check which copies of Claude are running, so " & what & " wasn't opened. Click it again.")
		return
	end try
	try
		if (count of copies) is 0 then
			my svcOpenMain(u)
			return
		end if
		set chosen to my scl_choose(copies, signIn, what)
		if chosen is missing value then return -- canceled
		-- Still that copy? It may have quit while the question was open
		if my scl_name_of(copyID of chosen, my svcCopies()) is not copyName of chosen then error "gone"
		my svcSend(copyID of chosen, u)
	on error
		my svcAlert("Couldn't open " & what & " in Claude. Click it again.")
	end try
end scl_route

-- The copy to use, or missing value if the user canceled
on scl_choose(copies, signIn, what)
	if (count of copies) is 1 then return item 1 of copies
	set recent to my svcLast()
	if my scl_name_of(recent, copies) is "" then
		set pids to {}
		repeat with c in copies
			set end of pids to copyID of c
		end repeat
		set recent to my svcFront(pids)
	end if
	set recentName to my scl_name_of(recent, copies)
	if recentName is not "" and not signIn then return {copyID:recent, copyName:recentName}
	set theNames to {}
	repeat with c in copies
		set end of theNames to copyName of c
	end repeat
	set picked to my svcAsk(what, theNames, recentName)
	repeat with c in copies
		if copyName of c is picked then return contents of c
	end repeat
	return missing value
end scl_choose

-- The name of the copy with that process ID, or "" if it isn't in the list
on scl_name_of(p, copies)
	repeat with c in copies
		if copyID of c is p then return copyName of c
	end repeat
	return ""
end scl_name_of

-- Lines of "process ID<tab>name", as lib/copies.zsh prints them. IDs stay text.
on scl_parse_copies(t)
	set found to {}
	repeat with l in paragraphs of t
		set tabAt to offset of tab in l
		if tabAt > 1 then set end of found to {copyID:text 1 thru (tabAt - 1) of l, copyName:text (tabAt + 1) thru -1 of l}
	end repeat
	return found
end scl_parse_copies

-- claude://login/..., and claude://claude.ai/ then magic-link, sso-callback or mcp-auth-callback.
-- AppleScript ignores case when it compares.
on scl_is_sign_in(u)
	set parts to {}
	set oldDelimiters to AppleScript's text item delimiters
	try
		set AppleScript's text item delimiters to {"?", "#"}
		set address to text item 1 of u
		set AppleScript's text item delimiters to "/"
		repeat with part in text items of address
			if (part as text) is not "" then set end of parts to part as text
		end repeat
	end try
	set AppleScript's text item delimiters to oldDelimiters
	if (count of parts) < 2 then return false -- parts: "claude:", the host, then the path
	if item 2 of parts is "login" then return true
	if item 2 of parts is not "claude.ai" or (count of parts) < 3 then return false
	return item 3 of parts is in {"magic-link", "sso-callback", "mcp-auth-callback"}
end scl_is_sign_in

-- Claude takes claude:// when its main window loads. Take it back from Claude, never from another app (D24)
on scl_keep()
	if my svcHandler() is "com.anthropic.claudefordesktop" then my svcTake()
end scl_keep
