-- Does the copy of Claude with this data folder have this session (design D28)? It looks only at file names: Claude
-- keeps each session in a file named after it, two folders down in one of these. The file is never opened.
on scl_folder_has(dataFolder, sid)
	set disk to current application's NSFileManager's defaultManager()
	repeat with kind in {"claude-code-sessions", "local-agent-mode-sessions"}
		set top to dataFolder & "/" & kind
		repeat with a in my scl_names_in(disk, top)
			repeat with b in my scl_names_in(disk, top & "/" & a)
				if (disk's fileExistsAtPath:(top & "/" & a & "/" & b & "/" & sid & ".json")) as boolean then return true
			end repeat
		end repeat
	end repeat
	return false
end scl_folder_has

on scl_names_in(disk, folder)
	set found to disk's contentsOfDirectoryAtPath:folder |error|:(missing value)
	if found is missing value then return {}
	return found as list
end scl_names_in
