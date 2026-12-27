-- Which copy of Claude gets a claude:// link (design D25). lib/router.applescript has the handlers called svc...,
-- which do the real work; the tests have stand-ins for them. A link can hold a sign-in code: only svcSend and
-- svcOpenMain are given it (D26).

on scl_route(u)
	set signIn to my scl_is_sign_in(u)
	set sid to ""
	if not signIn then set sid to my scl_session_in(u)
	set what to "a link"
	if signIn then set what to "a sign-in link"
	if sid is not "" then set what to "a link to a session"
	try
		set copies to my svcCopies()
	on error
		my svcAlert("Couldn't check which copies of Claude are running, so " & what & " wasn't opened. Click it again.")
		return
	end try
	try
		if (count of copies) is 0 then
			if signIn and my svcSignIn() is not in {"ask", "last", "Claude"} then
				my svcAlert("Sign-in links go to " & my svcSignIn() & ", which isn't running. Open it, then click the link again.")
			else if sid is not "" and not (my svcMainHas(sid)) then
				my svcAlert("This link is for a session that your main Claude doesn't have, and no other copy is running. Open the copy that has it, then click the link again.")
			else
				my svcOpenMain(u)
			end if
			return
		end if
		if signIn then
			set chosen to my scl_choose_for_sign_in(copies, what)
		else if sid is "" then
			set chosen to my scl_choose(copies, false, what)
		else
			set chosen to my scl_choose_for_session(copies, sid)
		end if
		if chosen is missing value then return -- canceled
		-- Still that copy? It may have quit while the question was open
		if my scl_name_of(copyID of chosen, my svcCopies()) is not copyName of chosen then error "gone"
		my svcSend(copyID of chosen, u)
	on error
		my svcAlert("Couldn't open " & what & " in Claude. Click it again.")
		return
	end try
	-- Not a reason to ask for another click: the link has arrived (D29)
	try
		my svcShow(copyID of chosen)
	end try
end scl_route

-- The copy to use, or missing value if the user canceled
on scl_choose(copies, asks, what)
	if (count of copies) is 1 then return item 1 of copies
	set recent to my scl_recent(copies)
	if recent is not missing value and not asks then return recent
	return my scl_ask(copies, recent, what)
end scl_choose

-- The sign-in setting (D31): ask, last, or the name of the copy that gets them
on scl_choose_for_sign_in(copies, what)
	set setting to my svcSignIn()
	if setting is in {"ask", "last"} then return my scl_choose(copies, setting is "ask", what)
	repeat with c in copies
		if copyName of c is setting then return contents of c
	end repeat
	return my scl_ask(copies, my scl_recent(copies), what & ". Those go to " & setting & ", which isn't running")
end scl_choose_for_sign_in

-- A session is in one copy only (D28): that one, or ask
on scl_choose_for_session(copies, sid)
	set having to {}
	repeat with c in copies
		if my svcHas(sid, copyID of c) then set end of having to contents of c
	end repeat
	if (count of having) > 0 then return my scl_choose(having, false, "a link to a session")
	return my scl_ask(copies, my scl_recent(copies), "a link to a session that no running copy has")
end scl_choose_for_session

-- The copy used last, or else the one whose window is most in front, or missing value
on scl_recent(copies)
	set recent to my svcLast()
	if my scl_name_of(recent, copies) is "" then
		set pids to {}
		repeat with c in copies
			set end of pids to copyID of c
		end repeat
		set recent to my svcFront(pids)
	end if
	set recentName to my scl_name_of(recent, copies)
	if recentName is "" then return missing value
	return {copyID:recent, copyName:recentName}
end scl_recent

on scl_ask(copies, recent, what)
	set recentName to ""
	if recent is not missing value then set recentName to copyName of recent
	set theNames to {}
	repeat with c in copies
		set end of theNames to copyName of c
	end repeat
	set picked to my svcAsk(what, theNames, recentName)
	repeat with c in copies
		if copyName of c is picked then return contents of c
	end repeat
	return missing value
end scl_ask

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

-- The session a link names, "local_" and an ID, or "": a part of its path, or session= in its query (D28)
on scl_session_in(u)
	set found to ""
	set oldDelimiters to AppleScript's text item delimiters
	try
		set AppleScript's text item delimiters to "#"
		set u to text item 1 of u
		set AppleScript's text item delimiters to "?"
		set address to text item 1 of u
		set query to ""
		if (count of text items of u) > 1 then set query to text item 2 of u
		set AppleScript's text item delimiters to "/"
		set parts to text items of address
		set AppleScript's text item delimiters to "&"
		repeat with part in text items of query
			if part starts with "session=" and (length of part) > 8 then set end of parts to text 9 thru -1 of part
		end repeat
		repeat with part in parts
			if found is "" and my scl_is_session_id(part as text) then set found to part as text
		end repeat
	end try
	set AppleScript's text item delimiters to oldDelimiters
	return found
end scl_session_in

-- "local_", then 8-4-4-4-12 hexadecimal digits. It becomes part of a file's path, so nothing else may pass.
on scl_is_session_id(t)
	if (length of t) is not 42 or t does not start with "local_" then return false
	repeat with i from 7 to 42
		set c to character i of t
		if i is in {15, 20, 25, 30} then
			if c is not "-" then return false
		else if c is not in "0123456789abcdef" then
			return false
		end if
	end repeat
	return true
end scl_is_session_id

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
