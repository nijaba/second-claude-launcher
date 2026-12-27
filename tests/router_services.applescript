-- Stand-ins for what lib/route.applescript asks of the router. A test puts before it: property SVC : "<folder>".
-- They answer from files in that folder and note each call in calls. Then: osascript <file> route|keep [link]
on run argv
	if item 1 of argv is "keep" then
		my scl_keep()
	else
		my scl_route(item 2 of argv)
	end if
end run
on said(t)
	do shell script "printf '%s\\n' " & quoted form of t & " >> " & quoted form of (SVC & "/calls")
end said
on answer(f)
	return do shell script "cat " & quoted form of (SVC & "/" & f) & " 2>/dev/null || true"
end answer
on svcCopies()
	-- copies.next, if there, is what the second look finds
	set t to do shell script "cd " & quoted form of SVC & " && [ ! -f copies.fail ] && cat copies && if [ -f copies.next ]; then mv copies.next copies; fi" without altering line endings
	return my scl_parse_copies(t)
end svcCopies
on svcLast()
	return (my answer("last")) as text
end svcLast
-- signin: the sign-in setting; not there: ask
on svcSignIn()
	set t to my answer("signin")
	if t is "" then return "ask"
	return t
end svcSignIn
on svcFront(pids)
	return (my answer("front")) as text
end svcFront
-- has: the process IDs, one per line, of the copies that have the session; mainhas: there if the main copy has it
on svcHas(sid, p)
	my said("look for " & sid & " in " & p)
	return p is in paragraphs of (my answer("has"))
end svcHas
on svcMainHas(sid)
	return my answer("mainhas") is not ""
end svcMainHas
on svcAsk(what, theNames, theDefault)
	set AppleScript's text item delimiters to "|"
	set t to theNames as text
	set AppleScript's text item delimiters to ""
	my said("ask [" & t & "] default [" & theDefault & "] about " & what)
	return my answer("choice")
end svcAsk
on svcSend(p, u)
	my said("send " & p & " " & u)
	if my answer("send.fail") is not "" then error "could not send " & u
end svcSend
-- noted apart from the calls, with how many there were before it
on svcShow(p)
	do shell script "cd " & quoted form of SVC & " && printf '%s\\n' \"show " & p & " after $(tail -1 calls | cut -d ' ' -f 1,2)\" >> shown"
	if my answer("show.fail") is not "" then error "could not show"
end svcShow
on svcOpenMain(u)
	my said("openmain " & u)
end svcOpenMain
on svcAlert(t)
	my said("alert " & t)
end svcAlert
on svcHandler()
	return my answer("handler")
end svcHandler
on svcTake()
	my said("take")
end svcTake
