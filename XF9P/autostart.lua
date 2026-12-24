-- What there is in the autostart directories: { id, name, comment, exec, on }; ours wins over the system's.
return function(xf)
	local t, seen = {}, {}
	local dirs = { (xf.confdir:gsub("/xf9p$", "/autostart")) }
	for d in ((os.getenv("XDG_CONFIG_DIRS") or "") ~= "" and os.getenv("XDG_CONFIG_DIRS") or "/etc/xdg"):gmatch("[^:]+") do dirs[#dirs + 1] = d .. "/autostart" end
	for _, d in ipairs(dirs) do
		for _, f in ipairs(xf.lines(xf.sh("find -L " .. xf.quote(d) .. " -maxdepth 1 -name '*.desktop' | sort"))) do
			local id, s = f:match("[^/]*$"), "\n" .. (xf.readfile(f) or "")
			local exec = s:match("\nExec=([^\n]*)")
			if not seen[id] and exec then
				seen[id] = true
				local only, never, try = s:match("\nOnlyShowIn=([^\n]*)"), s:match("\nNotShowIn=([^\n]*)") or "", s:match("\nTryExec=([^\n]*)")
				if s:find("\nHidden=true", 1, true) == nil then
					t[#t + 1] = { id = id, file = f, name = s:match("\nName=([^\n]*)") or id, comment = s:match("\nComment=([^\n]*)") or "", exec = exec, terminal = s:find("\nTerminal=true", 1, true) ~= nil,
						on = (not only or only:find("XFCE", 1, true) ~= nil) and not never:find("XFCE", 1, true) and (not try or try == "" or xf.has(try)) }
				end
			end
		end
	end
	return t
end
