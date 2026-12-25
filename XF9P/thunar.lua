-- Thunar: the file manager.
--	p9ui thunar.lua [DIR | trash: | --properties FILE | --bulk-rename FILE...]
--	ctrl-l the place, ctrl-n a folder, ctrl-1 icons, ctrl-2 list, ctrl-3 compact, ctrl-h hidden ones, ctrl-f find
--	ctrl-t a tab, ctrl-w close it, f2 rename, delete to the trash, backspace up
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local kinds = dofile(xf.dir .. "/kinds.lua")(xf)
local quote, floor, max, min = xf.quote, math.floor, math.max, math.min
local trash = xf.datadir .. "/Trash/files"

local function when(t)
	local d = os.date("*t", floor(t))
	local n = os.date("*t")
	if d.year == n.year and d.month == n.month and d.day == n.day then return os.date("Today at %H:%M", floor(t)) end
	return os.date("%Y-%m-%d %H:%M", floor(t))
end

local function modeword(m)
	m = tonumber(m or "0", 8) or 0
	local s = ""
	for i = 8, 0, -1 do s = s .. (floor(m / 2 ^ i) % 2 == 1 and ("rwx"):sub(3 - i % 3, 3 - i % 3) or "-") end
	return s
end

-- ---- properties ----

local function properties(path)
	local name = path:match("([^/]+)/?$") or path
	local dir = path:match("^(.*)/[^/]+/?$") or "/"
	if dir == "" then dir = "/" end
	if path == "trash:" then path, name = trash, "Trash" end
	local f
	local q = quote(path)
	local s = xf.sh("export LC_ALL=C; stat -c '%s|%Y|%X|%a|%U|%G' " .. q .. " && { stat -Lc %F " .. q .. " || echo; readlink " .. q .. "; }")
	local size, time, read, mode, user, group, what, link = s:match("^(%d+)|(%d+)|(%d+)|(%d+)|([^|\n]*)|([^\n]*)\n([^\n]*)\n(.*)$")
	if not size then return xf.error("Failed to show the properties", path .. ": no such file.") end
	f = { name = name, path = path, dir = what == "directory", size = tonumber(size), time = tonumber(time), read = tonumber(read), mode = mode, user = user, group = group, link = link ~= "" and link:gsub("\n$", "") or nil }
	local kind = kinds.type(f)
	local e = xf.entry(name)
	local tab, a = 1, nil
	local size = f.dir and "..." or xf.bytes(f.size) .. " (" .. f.size .. " bytes)"
	local own = f.user == xf.trim(xf.sh("id -un"))
	local space = xf.sh("df -P -B1 " .. quote(path) .. " | tail -n 1")
	local total, used, free = space:match("%s(%d+)%s+(%d+)%s+(%d+)%s")
	local function chmod(bits)
		xf.sh("chmod " .. bits .. " " .. quote(path))
		f.mode = xf.trim(xf.sh("stat -Lc %a " .. quote(path)))
	end
	local function has(who, bit) return floor((tonumber(f.mode, 8) or 0) / 8 ^ who / bit) % 2 == 1 end
	a = xf.app{ title = name .. " - Properties", size = { 440, 400 }, escape = function() a:close() end, draw = function(u)
		local y = u:tabs(0, 6, u.w, { "General", "Permissions" }, tab, function(i) tab = i end) + 16
		u.c:rect(0, 34, u.w, u.h - 84, { color = theme.base })
		local function row(k, s2, color)
			u:text(120, y, k .. ":", { align = "right", bold = true })
			u:text(132, y, s2, { width = u.w - 144, color = color })
			y = y + 24
		end
		if tab == 1 then
			u:icon(kind[1], 34, y, 44)
			u:entry(130, y + 6, u.w - 146, 28, e, { enter = function(t)
				if t ~= name and kinds.rename(path, t) then a:close() properties(dir .. "/" .. t) end end })
			y = y + 62
			row("Kind", kind[3])
			if f.link then row("Link Target", f.link) end
			row("Location", dir)
			if not f.dir then row("Open With", (kinds.appsfor(kind[2])[1] or { name = "its default" }).name) end
			y = y + 8
			row("Modified", when(f.time))
			row("Accessed", when(f.read))
			y = y + 8
			row("Size", size)
			if total then
				row("Usage", xf.bytes(used) .. " of " .. xf.bytes(total) .. " used, " .. xf.bytes(free) .. " free")
				u:progress(132, y - 4, u.w - 150, 10, tonumber(used) / tonumber(total))
			end
		else
			row("Owner", f.user)
			row("Group", f.group)
			y = y + 6
			for i, who in ipairs{ "Owner", "Group", "Others" } do
				u:text(120, y, who .. " access:", { align = "right", bold = true })
				local w, r = 3 - i, 132
				for _, b in ipairs{ { "Read", 4, "r" }, { "Write", 2, "w" }, { f.dir and "Enter" or "Execute", 1, "x" } } do
					r = r + u:check(r, y, b[1], has(w, b[2]), function(on) chmod(({ "u", "g", "o" })[i] .. (on and "+" or "-") .. b[3]) end, { off = not own }) + 14
				end
				y = y + 28
			end
			y = y + 8
			row("As text", modeword(f.mode) .. "  (" .. f.mode .. ")")
			if not own then u:text(24, y + 14, "Only the owner can change these.", { color = theme.dim }) end
		end
		u:button(u.w - 100, u.h - 39, 88, 28, "Close", function() a:close() end, { primary = true })
	end }
	if f.dir then
		after(50, function()
			local n = xf.trim(xf.sh("n=$(timeout 10 du -sb " .. quote(path) .. " | cut -f1); [ -n \"$n\" ] || n=$(timeout 10 du -sk " .. quote(path) .. " | awk '{ printf \"%.0f\", $1 * 1024 }'); echo $n"))
			local c = xf.trim(xf.sh("timeout 10 find " .. quote(path) .. " -mindepth 1 | wc -l"))
			size = n ~= "" and c .. " items, totalling " .. xf.bytes(n) or "unknown"
			a:redraw()
		end)
	end
end

-- ---- bulk rename ----

local function bulkrename(files, done)
	local how, find, with, a = 1, xf.entry(), xf.entry(), nil
	local start = 1
	local s = {}
	local hows = { "Search & Replace", "Insert Before", "Insert After", "Numbering", "Uppercase", "Lowercase" }
	local function new(path, i)
		local n = path:match("[^/]*$")
		local stem, ext = n:match("^(.+)(%.[^.]*)$")
		if not stem then stem, ext = n, "" end
		if how == 1 then
			if find.text == "" then return n end
			local out, at = "", 1
			while true do
				local x, y = n:find(find.text, at, true)
				if not x then return out .. n:sub(at) end
				out, at = out .. n:sub(at, x - 1) .. with.text, y + 1
			end
		elseif how == 2 then return find.text .. n
		elseif how == 3 then return stem .. find.text .. ext
		elseif how == 4 then return find.text .. ("%0" .. #tostring(#files + start - 1) .. "d"):format(i + start - 1) .. ext
		elseif how == 5 then return stem:upper() .. ext
		else return n:lower() end
	end
	local function clash()
		local seen = {}
		for i, f in ipairs(files) do
			local n = f:match("^(.*/)") .. new(f, i)
			if seen[n] or n:match("/$") or new(f, i):find("/", 1, true) then return true end
			seen[n] = true
		end
	end
	local function go()
		if clash() then return end
		-- by names nobody has, or one could be in another's way
		local one, two = {}, {}
		for i, f in ipairs(files) do
			local d, n = f:match("^(.*/)"), new(f, i)
			if d .. n ~= f then
				local mid = d .. ".xf9p-" .. os.time() .. "-" .. i
				one[#one + 1] = "mv -n -- " .. quote(f) .. " " .. quote(mid)
				two[#two + 1] = "if [ -e " .. quote(d .. n) .. " ]; then echo " .. quote(n .. ": there is one already") .. "; mv -n -- " .. quote(mid) .. " " .. quote(f) .. "; r=1; else mv -n -- " .. quote(mid) .. " " .. quote(d .. n) .. "; fi"
			end
		end
		if #one > 0 then kinds.job("r=0\n" .. table.concat(one, "\n") .. "\n" .. table.concat(two, "\n") .. "\n(exit $r)", done, "Failed to rename all of them") end
		a:close()
	end
	a = xf.app{ title = "Rename Multiple Files - Bulk Rename", size = { 620, 440 }, escape = function() a:close() end, draw = function(u)
		u:rows(10, 10, u.w - 20, u.h - 140, s, { n = #files, row = 24, draw = function(i, x, y, w, h, on)
			local n = files[i]:match("[^/]*$")
			local to = new(files[i], i)
			u:text(x + 8, y + 12, n, { width = w / 2 - 12, color = on and theme.ink or nil })
			u:text(x + w / 2, y + 12, to, { width = w / 2 - 8, bold = to ~= n, color = on and theme.ink or nil })
		end })
		local y = u.h - 120
		u:combo(10, y, 170, 28, how, { { 1, hows[1] }, { 2, hows[2] }, { 3, hows[3] }, { 4, hows[4] }, { 5, hows[5] }, { 6, hows[6] } }, function(v) how = v end)
		if how <= 4 then u:entry(190, y, 200, 28, find, { hint = how == 1 and "Search for" or "Text" }) end
		if how == 1 then u:entry(400, y, u.w - 410, 28, with, { hint = "Replace with" }) end
		if how == 4 then u:spin(400, y, 130, 28, start, 0, 9999, 1, function(v) start = v end, "from %d") end
		if clash() then u:text(12, u.h - 66, "Two files would have the same name.", { color = theme.urgent }) end
		u:button(u.w - 210, u.h - 40, 94, 28, "Cancel", function() a:close() end)
		u:button(u.w - 106, u.h - 40, 96, 28, "Rename", go, { primary = true, off = clash() })
	end }
end

if arg[1] == "--properties" then return properties(arg[2] or xf.home) end
if arg[1] == "--bulk-rename" then return bulkrename({ unpack(arg, 2) }) end

-- ---- the window ----

local tabs, tab, a = {}, 1, nil	-- each: dir, files, sel = { path -> true }, cur, back, forward, s (the list's)
local place, finding, search, editing = xf.entry(), xf.entry(), nil, false
local cutnow = {}
local marksfile = xf.confdir:gsub("/xf9p$", "") .. "/gtk-3.0/bookmarks"
local devices = {}

local function T() return tabs[tab] end
local function intrash(t) return (t or T()).dir == trash end

local function title()
	local d = T().dir
	return (intrash() and "Trash" or d == "/" and "File System" or d:match("[^/]*$")) .. " - Thunar"
end

local function sortfiles(t)
	local key = xf.conf["files.sort"]
	local down = key:sub(1, 1) == "-"
	key = key:gsub("^-", "")
	table.sort(t.files, function(x, y)
		if x.dir ~= y.dir then return x.dir end
		local p, q
		if key == "size" then p, q = x.size, y.size elseif key == "time" then p, q = x.time, y.time
		elseif key == "type" then p, q = kinds.type(x)[3], kinds.type(y)[3] end
		if p == q then p, q = x.name:lower(), y.name:lower() end
		if p == q then return x.name < y.name end
		if down then return p > q end
		return p < q
	end)
end

local function stamp(d) return xf.sh("stat -Lc '%Y %Z %i' " .. quote(d)) end

local function load(t, keep)
	local d = t.dir
	t.stamp = stamp(d)
	if search and t == T() then
		local out = xf.sh("timeout 15 find " .. quote(d) .. " -mindepth 1 " .. (xf.conf["files.hidden"] and "" or "! -path '*/.*' ") .. "-iname " .. quote("*" .. search:gsub("[%[%]*?\\]", "\\%0") .. "*") .. " | head -n 500")
		t.files = {}
		for _, p in ipairs(xf.lines(out)) do
			t.files[#t.files + 1] = { name = p:match("[^/]*$"), path = p, dir = false, size = 0, time = 0 }
		end
		-- what each is, all at once
		local q = {}
		for i, f in ipairs(t.files) do q[i] = quote(f.path) end
		if #q > 0 then
			for i, l in ipairs(xf.lines(xf.sh("LC_ALL=C stat -Lc '%F|%s|%Y|%a|%U|%G' " .. table.concat(q, " ")))) do
				local k, z, m, o, us, g = l:match("^(.-)|(%d+)|(%d+)|(%d+)|(.-)|(.*)$")
				local f = t.files[i]
				if f and k then f.dir, f.size, f.time, f.mode, f.user, f.group = k == "directory", tonumber(z), tonumber(m), o, us, g end
			end
		end
	else
		t.files = kinds.list(d, xf.conf["files.hidden"])
	end
	sortfiles(t)
	if not keep then t.sel, t.cur, t.s, t.from = {}, nil, {}, nil end
	cutnow = kinds.cutfiles()
	if a then a:set{ title = title() } a:redraw() end
end

local function reload() for _, t in ipairs(tabs) do load(t, true) end if a then a:redraw() end end

local function go(dir, how)
	local t = T()
	if dir == "trash:" then os.execute("mkdir -p " .. quote(trash)) dir = trash end
	if dir:sub(1, 1) == "~" then dir = xf.home .. dir:sub(2) end
	if #dir > 1 then dir = dir:gsub("/+$", "") end
	if dir == "" then dir = "/" end
	if xf.sh("[ -d " .. quote(dir) .. " ] && echo y") == "" then
		if xf.exists(dir) then return kinds.open(dir) end
		return xf.error('Failed to open "' .. dir .. '"', "No such directory.")
	end
	if xf.sh("[ -r " .. quote(dir) .. " ] && [ -x " .. quote(dir) .. " ] && echo y") == "" then return xf.error('Failed to open "' .. dir:match("[^/]*$") .. '"', "Permission denied.") end
	local from = t.dir
	if how ~= "back" and from then t.back[#t.back + 1] = from end
	if not how then t.forward = {} end
	search, editing = nil, false
	t.dir = dir
	load(t)
	if from and from:match("^(.*)/[^/]*$") == (dir == "/" and "" or dir) then	-- where one came from is marked
		for i, f in ipairs(t.files) do if f.path == from then t.sel, t.cur, t.s.show = { [from] = true }, i, i end end
	end
end
local function back() local t = T() local d = table.remove(t.back) if d then t.forward[#t.forward + 1] = t.dir go(d, "back") end end
local function forward() local t = T() local d = table.remove(t.forward) if d then go(d, "forward") end end
local function up() local d = T().dir if d ~= "/" then go((d:match("^(.*)/[^/]*$"))) end end

local function newtab(dir)
	table.insert(tabs, tab + (#tabs > 0 and 1 or 0), { back = {}, forward = {}, sel = {}, s = {}, files = {} })
	if #tabs > 1 then tab = tab + 1 end
	go(dir)
end
local function closetab(i)
	if #tabs == 1 then quit() end
	table.remove(tabs, i or tab)
	tab = min(tab, #tabs)
	search = nil
	a:set{ title = title() }
end

local function chosen()
	local t, l = T(), {}
	for _, f in ipairs(t.files) do if t.sel[f.path] then l[#l + 1] = f end end
	return l
end
local function paths() local l = {} for i, f in ipairs(chosen()) do l[i] = f.path end return l end

local function open(f)
	if f.dir then
		if intrash() then return end
		go(f.path)
	elseif intrash() then xf.ask{ title = "Trash", icon = "trash", head = "Restore it first", text = "A file in the trash can't be opened.", buttons = { { "Cancel" }, { "Restore", function() kinds.restore({ f.path }, reload) end, primary = true } } }
	else kinds.open(f.path) end
end
local function openall() for i, f in ipairs(chosen()) do if f.dir and i > 1 then newtab(f.path) else open(f) end end end

local function rename()
	local l = chosen()
	if #l == 0 then return end
	if #l > 1 then return bulkrename(paths(), reload) end
	local f = l[1]
	xf.ask{ title = 'Rename "' .. f.name .. '"', icon = kinds.icon(f), head = "Enter the new name:", entry = f.name, buttons = { { "Cancel" }, { "Rename", function(s)
		if kinds.rename(f.path, s) then T().sel = { [f.path:match("^(.*/)") .. s] = true } reload() end end, primary = true } } }
end

local function create(folder, from)
	xf.ask{ title = folder and "Create New Folder" or "New Document", icon = folder and "folder" or "text", head = "Enter the name:", entry = folder and "New Folder" or from and from:match("[^/]*$") or "New File", buttons = { { "Cancel" }, { "Create", function(s)
		if s == "" or s:find("/", 1, true) then return xf.error("Failed to create it", "A name can't be empty or have a / in it.") end
		local p = T().dir .. "/" .. s
		local err = xf.trim(xf.sh(folder and "mkdir -- " .. quote(p) or "if [ -e " .. quote(p) .. " ]; then echo 'There is already a file of that name.'; elif " .. (from and "cp -- " .. quote(from) .. " " or ": >") .. quote(p) .. "; then :; fi", true))
		if err ~= "" then return xf.error("Failed to create it", err) end
		T().sel = { [p] = true }
		reload()
		xf.tell("xf9p desktop")
	end, primary = true } } }
end

local function remove(forever)
	local l = paths()
	if #l == 0 then return end
	if forever or intrash() then kinds.delete(l, reload) else kinds.trash(l, reload) end
end

local function selectall() for _, f in ipairs(T().files) do T().sel[f.path] = true end end
local function invert() for _, f in ipairs(T().files) do T().sel[f.path] = not T().sel[f.path] or nil end end
local function pattern()
	xf.ask{ title = "Select by Pattern", icon = "search", head = "Pattern, such as *.png:", entry = "*", buttons = { { "Cancel" }, { "Select", function(s)
		local p = "^" .. s:gsub("[%^%$%(%)%%%.%[%]%+%-]", "%%%0"):gsub("%*", ".*"):gsub("%?", ".") .. "$"
		T().sel = {}
		for _, f in ipairs(T().files) do if f.name:match(p) then T().sel[f.path] = true end end
		a:redraw()
	end, primary = true } } }
end

local function marks()
	local t = {}
	for l in (xf.readfile(marksfile) or ""):gmatch("[^\n]+") do
		local p, n = l:match("^file://(%S+) ?(.*)$")
		if p then
			p = p:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
			t[#t + 1] = { p, n ~= "" and n or p:match("[^/]*$"), l }
		end
	end
	return t
end
local function addmark(p, drop)
	local t = {}
	for _, m in ipairs(marks()) do if m[1] ~= p then t[#t + 1] = m[3] end end
	if not drop then t[#t + 1] = "file://" .. p:gsub("[^%w/%._~-]", function(ch) return ("%%%02X"):format(ch:byte()) end) end
	os.execute("mkdir -p " .. quote(marksfile:match("^(.*)/")))
	xf.writefile(marksfile, #t > 0 and table.concat(t, "\n") .. "\n" or "")
end

local function finddevices()
	devices = { { "/", "File System", "drive", true } }
	for l in (xf.readfile("/proc/mounts") or ""):gmatch("[^\n]+") do
		local dev, at = l:match("^(%S+) (%S+)")
		at = at:gsub("\\040", " ")
		if at:match("^/media/") or at:match("^/run/media/") or at:match("^/mnt/") then devices[#devices + 1] = { at, at:match("[^/]*$"), "usb", true, dev } end
	end
	if xf.has("lsblk") and xf.has("udisksctl") then	-- those that could be mounted
		for l in xf.sh("lsblk -nrpo NAME,RM,FSTYPE,MOUNTPOINT,LABEL"):gmatch("[^\n]+") do
			local dev, rm, fs, at, label = l:match("^(%S+) (%d) (%S*) (%S*) ?(.*)$")
			if dev and rm == "1" and fs ~= "" and at == "" then devices[#devices + 1] = { dev, label ~= "" and label or dev:match("[^/]*$"), "usb", false, dev } end
		end
	end
end

local function filemenu(x, y)
	local l, t = chosen(), T()
	if #l == 0 then
		local here = t.dir
		return {
			{ "Create Folder...", function() create(true) end, icon = "folder", key = "Ctrl+N", off = intrash() },
			{ "Create Document", icon = "text", off = intrash(), sub = function()
				local s = {}
				for _, f in ipairs(kinds.list(xf.home .. "/Templates", false)) do if not f.dir then s[#s + 1] = { f.name, function() create(false, f.path) end, icon = kinds.icon(f) } end end
				if #s > 0 then s[#s + 1] = "-" end
				s[#s + 1] = { "Empty File...", function() create(false) end, icon = "file" }
				return s
			end }, "-",
			{ "Paste", function() kinds.paste(here, reload) end, icon = "paste", key = "Ctrl+V", off = not kinds.canpaste() or intrash() }, "-",
			intrash() and { "Empty Trash", function() kinds.emptytrash(true, reload) end, icon = "trash", off = #t.files == 0 }
				or { "Open Terminal Here", function() spawn("cd " .. quote(here) .. "; " .. xf.terminal()) end, icon = "terminal" }, "-",
			{ "Zoom In", function() xf.save("files.zoom", min(128, xf.conf["files.zoom"] + 16)) end, icon = "zoom-in", key = "Ctrl++" }, { "Zoom Out", function() xf.save("files.zoom", max(16, xf.conf["files.zoom"] - 16)) end, icon = "zoom-out", key = "Ctrl+-" }, "-",
			{ "Properties...", function() properties(here) end, icon = "about" },
		}
	end
	local f = l[1]
	if intrash() then
		return { { "Restore", function() kinds.restore(paths(), reload) end, icon = "undo", bold = true }, "-", { "Delete", function() remove(true) end, icon = "close" }, "-", { "Properties...", function() properties(f.path) end, icon = "about" } }
	end
	local m = { { #l > 1 and "Open " .. #l .. " Items" or "Open", openall, icon = "open", bold = true } }
	if f.dir then
		m[#m + 1] = { "Open in New Tab", function() newtab(f.path) end }
		m[#m + 1] = { "Open in New Window", function() xf.run("thunar " .. quote(f.path)) end }
		m[#m + 1] = { "Open Terminal Here", function() spawn("cd " .. quote(f.path) .. "; " .. xf.terminal()) end, icon = "terminal" }
	else m[#m + 1] = { "Open With", sub = function() return kinds.openwith(f.path) end } end
	local arch = kinds.type(f)[1] == "archive"
	for _, i in ipairs{ "-", { "Cut", function() kinds.copy(paths(), true) cutnow = kinds.cutfiles() a:redraw() end, icon = "cut", key = "Ctrl+X" }, { "Copy", function() kinds.copy(paths()) cutnow = {} a:redraw() end, icon = "copy", key = "Ctrl+C" },
		{ "Paste Into Folder", function() kinds.paste(f.path, reload) end, icon = "paste", off = not f.dir or #l > 1 or not kinds.canpaste() }, "-",
		{ "Move to Trash", function() remove() end, icon = "trash", key = "Delete" }, { "Delete", function() remove(true) end, icon = "close" }, "-",
		{ "Rename...", rename, key = "F2" }, { "Create Link", function() kinds.link(paths(), t.dir, reload) end },
		{ "Duplicate", function() kinds.copyto(paths(), t.dir, reload) end }, "-",
		{ "Create Archive...", function()
			xf.ask{ title = "Create Archive", icon = "archive", head = "The archive's name:", entry = (#l == 1 and f.name or t.dir:match("[^/]*$")) .. ".tar.gz", buttons = { { "Cancel" }, { "Create", function(s)
				if s == "" or s:find("/", 1, true) then return end
				local q = {}
				for i, x2 in ipairs(paths()) do q[i] = quote("./" .. x2:sub(#t.dir + (t.dir == "/" and 1 or 2))) end
				local out = quote("./" .. s)
				kinds.job("cd " .. quote(t.dir) .. " && if [ -e " .. out .. " ]; then echo 'There is already a file of that name.'; false; else "
					.. (s:match("%.zip$") and "zip -qr " .. out .. " " or "tar -caf " .. out .. " ") .. table.concat(q, " ") .. "; fi", reload, "Failed to create the archive")
			end, primary = true } } } end, icon = "archive" } } do m[#m + 1] = i end
	if arch then
		m[#m + 1] = { "Extract Here", function()
			-- into a folder of its own, so that nothing is written over
			local stem = f.name:gsub("%.t?[gxz]z$", ""):gsub("%.[^.]*$", ""):gsub("%.tar$", "")
			kinds.job("cd " .. quote(t.dir) .. " && d=" .. quote(stem) .. " && n=1 && while [ -e \"$d\" ]; do d=" .. quote(stem) .. "\" ($n)\"; n=$((n+1)); done && mkdir -- \"$d\" && "
				.. (f.name:lower():match("%.zip$") and "unzip -q " .. quote(f.path) .. " -d \"$d\"" or "tar -xf " .. quote(f.path) .. " -C \"$d\""), reload, "Failed to extract it")
		end }
	end
	m[#m + 1] = "-"
	if f.dir then m[#m + 1] = { "Add to Bookmarks", function() addmark(f.path) a:redraw() end } end
	m[#m + 1] = { "Send to Desktop", function() os.execute("mkdir -p ~/Desktop") kinds.link(paths(), xf.home .. "/Desktop") end, icon = "folder-desktop" }
	if #l == 1 and (f.name:match("%.png$") or f.name:match("%.jpe?g$")) then m[#m + 1] = { "Set as Wallpaper", function() xf.save("desk.wallpaper", f.path) end, icon = "desktop" } end
	m[#m + 1] = "-"
	m[#m + 1] = { "Properties...", function() for _, z in ipairs(l) do properties(z.path) end end, icon = "about", key = "Ctrl+P" }
	return m
end

local function setsort(k) return function() xf.save("files.sort", xf.conf["files.sort"] == k and "-" .. k or k) end end
local function menus()
	local c = xf.conf
	local function sortitem(n, k) return { n, setsort(k), radio = c["files.sort"]:gsub("^-", "") == k } end
	return {
		{ "File", function() return { { "New Tab", function() newtab(T().dir) end, key = "Ctrl+T", icon = "new" }, { "New Window", function() xf.run("thunar " .. quote(T().dir)) end }, "-",
			{ "Create Folder...", function() create(true) end, icon = "folder", key = "Ctrl+N" }, { "Create Document...", function() create(false) end, icon = "text" }, "-",
			{ "Empty Trash", function() kinds.emptytrash(true, reload) end, icon = "trash" }, { "Properties...", function() local l = chosen() properties(l[1] and l[1].path or T().dir) end, key = "Ctrl+P", icon = "about" }, "-",
			{ "Close Tab", closetab, key = "Ctrl+W" }, { "Close Window", quit, key = "Ctrl+Q", icon = "close" } } end },
		{ "Edit", function() local n = #chosen() == 0 return { { "Cut", function() kinds.copy(paths(), true) cutnow = kinds.cutfiles() a:redraw() end, key = "Ctrl+X", icon = "cut", off = n }, { "Copy", function() kinds.copy(paths()) end, key = "Ctrl+C", icon = "copy", off = n },
			{ "Paste", function() kinds.paste(T().dir, reload) end, key = "Ctrl+V", icon = "paste", off = not kinds.canpaste() }, "-", { "Move to Trash", function() remove() end, key = "Delete", icon = "trash", off = n }, { "Delete", function() remove(true) end, off = n }, "-",
			{ "Select All Files", function() selectall() a:redraw() end, key = "Ctrl+A" }, { "Select by Pattern...", pattern, key = "Ctrl+S" }, { "Invert Selection", function() invert() a:redraw() end }, "-",
			{ "Rename...", rename, key = "F2", off = n }, { "Bulk Rename...", function() local l = paths() if #l == 0 then for i, f in ipairs(T().files) do l[i] = f.path end end bulkrename(l, reload) end } } end },
		{ "View", function() return { { "Reload", reload, key = "Ctrl+R", icon = "restart" }, "-", { "Side Pane", function() xf.save("files.side", c["files.side"] == "places" and "none" or "places") end, check = c["files.side"] == "places", key = "Ctrl+B" },
			{ "Show Hidden Files", function() xf.save("files.hidden", not c["files.hidden"]) reload() end, check = c["files.hidden"], key = "Ctrl+H" }, { "Show Thumbnails", function() xf.save("files.thumbs", not c["files.thumbs"]) end, check = c["files.thumbs"] }, "-",
			{ "Arrange Items", sub = { sortitem("By Name", "name"), sortitem("By Size", "size"), sortitem("By Type", "type"), sortitem("By Modification Date", "time") } }, "-",
			{ "View as Icons", function() xf.save("files.view", "icons") end, radio = c["files.view"] == "icons", key = "Ctrl+1" }, { "View as Detailed List", function() xf.save("files.view", "list") end, radio = c["files.view"] == "list", key = "Ctrl+2" },
			{ "View as Compact List", function() xf.save("files.view", "compact") end, radio = c["files.view"] == "compact", key = "Ctrl+3" }, "-",
			{ "Open With a Single Click", function() xf.save("files.single", not c["files.single"]) end, check = c["files.single"] } } end },
		{ "Go", function() local t = { { "Open Parent", up, icon = "up", off = T().dir == "/" }, { "Back", back, icon = "back", off = #T().back == 0 }, { "Forward", forward, icon = "forward", off = #T().forward == 0 }, "-", { "Computer", function() go("/") end, icon = "drive" }, { "Home", function() go(xf.home) end, icon = "folder-home" },
			{ "Desktop", function() os.execute("mkdir -p ~/Desktop") go(xf.home .. "/Desktop") end, icon = "folder-desktop" }, { "Trash", function() go("trash:") end, icon = "trash" }, "-", { "Open Location...", function() editing = true xf.setentry(place, T().dir) place.all = true a.entry = place a:redraw() end, key = "Ctrl+L" }, { "Search for Files...", function() finding.open = true a.entry = finding a:redraw() end, key = "Ctrl+F", icon = "find" } } return t end },
		{ "Bookmarks", function() local t = { { "Add Bookmark", function() addmark(T().dir) a:redraw() end, icon = "plus" }, "-" } for _, m in ipairs(marks()) do t[#t + 1] = { m[2], function() go(m[1]) end, icon = "folder" } end return t end },
		{ "Help", function() return { { "Keys...", function() xf.ask{ title = "Thunar", icon = "keyboard", head = "Keys", text = "ctrl-l the location, ctrl-f find, ctrl-t a tab, ctrl-w close it\nctrl-1, ctrl-2, ctrl-3 the view, ctrl-h hidden files\nbackspace up, f2 rename, f5 reload\nType a name to go to it; drag over empty space, or click with ctrl or shift, to mark several.\nDrag files to a folder, another window or the desktop: ctrl copies, shift moves, both link." } end }, { "About", function() xf.run("settings about") end, icon = "about" } } end },
	}
end

-- Which can be shown small: pictures that aren't large
local thumbs = {}
local function thumb(f)
	if not xf.conf["files.thumbs"] or f.dir or f.size > 8e6 or f.size == 0 then return nil end
	local k = f.path .. f.time
	if thumbs[k] == nil then
		thumbs[k] = false
		if f.name:lower():match("%.png$") or f.name:lower():match("%.jpe?g$") or f.name:lower():match("%.gif$") then
			local ok, w, h = xf.goodimage(f.path)
			thumbs[k] = ok and { w, h } or false
		end
	end
	return thumbs[k]
end
local shown = 0
local function fileicon(u, f, x, y, size)
	local t = thumb(f)
	if t and shown < 24 then	-- p9ui keeps 32 pictures; more would be read again each time
		shown = shown + 1
		local w, h = size, size
		if t[1] > t[2] then h = max(4, size * t[2] / t[1]) else w = max(4, size * t[1] / t[2]) end
		u.c:rect(x + (size - w) / 2 - 1, y + (size - h) / 2 - 1, w + 2, h + 2, { color = theme.border })
		u.c:image(x + (size - w) / 2, y + (size - h) / 2, w, h, f.path)
	else xf.icon(u.c, kinds.icon(f), x, y, size) end
	if f.link then xf.icon(u.c, "redo", x + size * 0.6, y + size * 0.6, max(9, size * 0.4), theme.fg) end
	if cutnow[f.path] then u.c:rect(x, y, size, size, { color = theme.base .. "90" }) end
end

local band
-- ctrl: that one too, or not; shift: all from the last one picked
local function pick(i, m)
	local t = T()
	local f = t.files[i]
	if m and m.shift and t.from then
		if not m.ctrl then t.sel = {} end
		for j = min(t.from, i), min(#t.files, max(t.from, i)) do t.sel[t.files[j].path] = true end
	elseif m and m.ctrl then t.sel[f.path], t.from = not t.sel[f.path] or nil, i
	else t.sel, t.from = { [f.path] = true }, i end
	t.cur = i
end
local function givefiles(i)	-- what is dragged from there
	local t = T()
	if not t.sel[t.files[i].path] then pick(i) end
	if intrash() then return end
	local l = paths()
	return { type = "files", data = l, label = #l == 1 and t.files[i].name or #l .. " files" }
end
local function dropinto(dir) return function(kind, data, m) if kind == "files" then kinds.drop(data, dir, m, reload) end end end

local function twolines(s, w, size)
	if textwidth(s, { size = size }) <= w then return s end
	local ch = xf.chars(s)
	local n = 1
	while n < #ch and textwidth(table.concat(ch, "", 1, n + 1), { size = size }) <= w do n = n + 1 end
	return table.concat(ch, "", 1, n), table.concat(ch, "", n + 1)
end

local cols, page = 1, 1
local function icons(u, x, y, w, h, compact)
	local t, c = T(), u.c
	local z = compact and max(16, floor(xf.conf["files.zoom"] / 3)) or xf.conf["files.zoom"]
	local cw, ch = max(96, z + 48), z + 44
	if compact then cw, ch = 210, max(24, z + 8) end
	c:rect(x, y, w, h, { color = theme.base })
	cols = max(1, floor((w - 16) / cw))
	local gap = floor((w - 16) / cols)
	local rows = max(1, floor((h - 4) / ch))
	local all = math.ceil(#t.files / cols)
	page = rows
	t.s.top = max(0, min(t.s.top or 0, all - rows))
	if t.s.show then
		local r = floor((t.s.show - 1) / cols)
		if r < t.s.top then t.s.top = r elseif r >= t.s.top + rows then t.s.top = r - rows + 1 end
		t.s.show = nil
	end
	local function wheel(d) t.s.top = max(0, min(all - rows, t.s.top + d)) a:redraw() end
	local function cell(i) local k = i - 1 - t.s.top * cols return x + 2 + (k % cols) * gap, y + 2 + floor(k / cols) * ch end
	u:at(x, y, w - 13, h, { wheel = wheel, drop = dropinto(t.dir), click = function(_, _, m) if (not band or band.small) and not m.ctrl and not m.shift then t.sel, t.cur = {}, nil end band = nil end,
		right = function(px, py) t.sel = {} xf.menu{ p = a, x = px, y = py, items = filemenu() } end,
		press = function(px, py, m) band = { px, py, px, py, small = true, had = m.ctrl and t.sel or {} } end, release = function() if band and not band.small then after(0, function() band = nil a:redraw() end) end end,
		drag = function(px, py)
			if not band then return end
			band[3], band[4] = px, py
			if math.abs(px - band[1]) + math.abs(py - band[2]) > 6 then band.small = nil end
			t.sel = {}
			for k in pairs(band.had) do t.sel[k] = true end
			for i = t.s.top * cols + 1, min(#t.files, (t.s.top + rows) * cols) do
				local ix, iy = cell(i)
				if ix + gap - 8 > min(band[1], px) and ix + 8 < max(band[1], px) and iy + ch - 6 > min(band[2], py) and iy + 6 < max(band[2], py) then t.sel[t.files[i].path] = true end
			end
			a:redraw()
		end }, "space")
	for i = t.s.top * cols + 1, min(#t.files, (t.s.top + rows) * cols) do
		local f = t.files[i]
		local ix, iy = cell(i)
		local on = t.sel[f.path]
		local over = u:at(ix, iy, gap - 2, ch - 2, {
			click = function(_, _, m) pick(i, m) if xf.conf["files.single"] and not m.ctrl and not m.shift then open(f) end end,
			carry = function() return givefiles(i) end, drop = f.dir and dropinto(f.path) or dropinto(t.dir), double = function() if not xf.conf["files.single"] then open(f) end end,
			middle = function() if f.dir then newtab(f.path) end end, wheel = wheel,
			right = function(px, py) if not on then pick(i) end xf.menu{ p = a, x = px, y = py, items = filemenu() } a:redraw() end })
		if on then c:rect(ix, iy, gap - 2, ch - 2, { radius = 4, color = theme.accent .. (compact and "" or "40") }) elseif over then c:rect(ix, iy, gap - 2, ch - 2, { radius = 4, color = theme.hover }) end
		if compact then
			fileicon(u, f, ix + 4, iy + (ch - z) / 2 - 1, z)
			u:text(ix + z + 10, iy + ch / 2 - 1, f.name, { width = gap - z - 16, color = on and theme.ink or nil })
		else
			fileicon(u, f, ix + (gap - 2 - z) / 2, iy + 4, z)
			local one, two = twolines(f.name, gap - 10, theme.size - 1)
			u:text(ix + gap / 2 - 1, iy + z + 14, one, { size = theme.size - 1, align = "center", width = gap - 6 })
			if two then u:text(ix + gap / 2 - 1, iy + z + 29, two, { size = theme.size - 1, align = "center", width = gap - 6 }) end
		end
	end
	if #t.files == 0 then u:text(x + w / 2, y + 40, search and "Nothing was found" or intrash() and "The trash is empty" or "This folder is empty", { align = "center", color = theme.dim }) end
	u:scroll(x + w - 13, y + 1, h - 2, all, rows, t.s.top, function(v) t.s.top = v end)
	if band and not band.small then
		local bx, by, bw, bh = min(band[1], band[3]), min(band[2], band[4]), math.abs(band[1] - band[3]), math.abs(band[2] - band[4])
		c:rect(bx, by, bw, bh, { color = theme.accent .. "38" }) c:rect(bx, by, bw, bh, { color = theme.accent, border = 1 })
	end
end

local function list(u, x, y, w, h)
	local t = T()
	page, cols = max(1, floor((h - 26) / 24)), 1
	local cw = { 0, 86, 150, 140 }
	if w < 520 then cw[3] = 0 end
	cw[1] = w - cw[2] - cw[3] - cw[4] - 16
	local heads, keys = { search and "Name and Place" or "Name", "Size", "Type", "Date Modified" }, { "name", "size", "type", "time" }
	local hx = x
	for i = 1, 4 do
		if cw[i] > 0 then
			local sorted = xf.conf["files.sort"]:gsub("^-", "") == keys[i]
			local over = u:at(hx, y, cw[i], 24, { click = setsort(keys[i]) })
			if over then u.c:rect(hx, y, cw[i], 24, { color = theme.hover }) end
			u:text(hx + 8, y + 12, heads[i], { bold = sorted, width = cw[i] - 24 })
			if sorted then xf.icon(u.c, xf.conf["files.sort"]:sub(1, 1) == "-" and "up" or "down", hx + cw[i] - 18, y + 6, 12) end
			u.c:line(hx + cw[i] - 0.5, y + 4, hx + cw[i] - 0.5, y + 20, { color = theme.border })
			hx = hx + cw[i]
		end
	end
	u:rows(x, y + 24, w, h - 24, t.s, { n = #t.files, row = 24, chosen = function(i) return t.sel[t.files[i].path] end,
		draw = function(i, rx, ry, rw, rh, on)
			local f, ink = t.files[i], on and theme.ink or nil
			fileicon(u, f, rx + 6, ry + 4, 16)
			u:text(rx + 28, ry + 12, search and xf.short(f.path) or f.name, { width = cw[1] - 34, color = ink })
			local x2 = rx + cw[1]
			u:text(x2 + cw[2] - 12, ry + 12, f.dir and "--" or xf.bytes(f.size), { align = "right", color = ink or theme.dim })
			if cw[3] > 0 then u:text(x2 + cw[2] + 8, ry + 12, f.link and "link to " .. kinds.type(f)[3] or kinds.type(f)[3], { width = cw[3] - 14, color = ink or theme.dim }) end
			u:text(x2 + cw[2] + cw[3] + 8, ry + 12, when(f.time), { width = cw[4] - 10, color = ink or theme.dim })
		end,
		pick = function(i, _, _, m)	-- without m: for its menu
			if m or not t.sel[t.files[i].path] then pick(i, m) end
			if m and not m.ctrl and not m.shift and xf.conf["files.single"] then open(t.files[i]) end
		end, carry = givefiles, drop = function(i, kind, data, m) dropinto(i and t.files[i].dir and t.files[i].path or t.dir)(kind, data, m) end, open = function(i) open(t.files[i]) end,
		menu = function(i, px, py) xf.menu{ p = a, x = px, y = py, items = filemenu() } end,
		none = function() t.sel, t.cur = {}, nil end, nonemenu = function(px, py) t.sel = {} xf.menu{ p = a, x = px, y = py, items = filemenu() } end })
end

local function side(u, x, y, w, h)
	local c = u.c
	c:rect(x, y, w, h, { color = theme.base })
	local yy, last = y + 4, y + h
	local function head(s) if yy + 24 < last then u:text(x + 10, yy + 12, s, { bold = true, color = theme.dim }) yy = yy + 24 end end
	local function item(name, icon, path, o)
		o = o or {}
		if yy + 25 > last then return end
		local on = path == T().dir or path == "trash:" and intrash()
		local over = u:at(x, yy, w, 25, { drop = path:sub(1, 1) == "/" and dropinto(path) or path == "trash:" and dropinto(trash) or nil, click = o.click or function() go(path) end, middle = function() newtab(path) end, right = function(px, py)
			xf.menu{ p = a, x = px, y = py, items = o.menu or { { "Open", function() go(path) end, icon = "open" }, { "Open in New Tab", function() newtab(path) end }, { "Open in New Window", function() xf.run("thunar " .. quote(path)) end } } } end })
		if on then c:rect(x, yy, w, 25, { color = theme.accent }) elseif over then c:rect(x, yy, w, 25, { color = theme.hover }) end
		xf.icon(c, icon, x + 14, yy + 4, 17)
		u:text(x + 38, yy + 13, name, { width = w - (o.eject and 62 or 42), color = on and theme.ink or nil })
		if o.eject then u:button(x + w - 24, yy + 3, 19, 19, "", o.eject, { icon = "up", flat = true, isize = 12 }) end
		yy = yy + 25
	end
	head("Places")
	item("Computer", "display", "/")
	item(xf.home:match("[^/]*$"), "folder-home", xf.home)
	for _, d in ipairs(T().places or {}) do item(d[1], d[2], d[3]) end
	item("Trash", "trash", "trash:", { menu = { { "Open", function() go("trash:") end, icon = "open" }, "-", { "Empty Trash", function() kinds.emptytrash(true, reload) end, icon = "trash" } } })
	local ms = marks()
	if #ms > 0 then yy = yy + 4 head("Bookmarks") end
	for _, m in ipairs(ms) do item(m[2], "folder", m[1], { menu = { { "Open", function() go(m[1]) end, icon = "open" }, { "Open in New Tab", function() newtab(m[1]) end }, "-", { "Remove Bookmark", function() addmark(m[1], true) a:redraw() end, icon = "close" } } }) end
	yy = yy + 4
	head("Devices")
	for _, d in ipairs(devices) do
		item(d[2], d[3], d[1], { eject = d[4] and d[5] and xf.has("udisksctl") and function() kinds.job("udisksctl unmount -b " .. quote(d[5]), function() finddevices() if T().dir:sub(1, #d[1]) == d[1] then go(xf.home) end a:redraw() end, "Failed to unmount") end,
			click = not d[4] and function()
				kinds.job("udisksctl mount -b " .. quote(d[5]), function() finddevices() for _, z in ipairs(devices) do if z[5] == d[5] and z[4] then go(z[1]) end end a:redraw() end, "Failed to mount")
			end or nil })
	end
	c:line(x + w - 0.5, y, x + w - 0.5, y + h, { color = theme.border })
end

local function draw(u)
	local t, c = T(), u.c
	shown = 0
	local y = u:menubar(menus())
	-- the toolbar, and the location as buttons
	local x = 6
	for _, b in ipairs{ { "back", back, #t.back == 0 }, { "forward", forward, #t.forward == 0 }, { "up", up, t.dir == "/" }, { "go-home", function() go(xf.home) end } } do
		u:button(x, y + 2, 30, 30, "", b[2], { icon = b[1], flat = true, off = b[3] })
		x = x + 32
	end
	x = x + 6
	if finding.open then
		u:entry(x, y + 3, u.w - x - 40, 28, finding, { icon = "find", hint = "Search in " .. xf.short(t.dir), enter = function(s) search = s ~= "" and s or nil load(t) end })
		u:button(u.w - 34, y + 3, 28, 28, "", function() finding.open = nil xf.setentry(finding, "") if search then search = nil load(t) end end, { icon = "close", flat = true })
	elseif editing then
		u:entry(x, y + 3, u.w - x - 40, 28, place, { icon = "folder", enter = function(s) editing = false go(s) end })
		u:button(u.w - 34, y + 3, 28, 28, "", function() editing = false end, { icon = "close", flat = true })
	else
		local parts, p = {}, t.dir
		if intrash() then parts = { { "Trash", trash, "trash" } } else
			while true do
				if p == xf.home then table.insert(parts, 1, { xf.home:match("[^/]*$"), p, "go-home" }) break end
				if p == "/" or p == "" then table.insert(parts, 1, { "", "/", "drive" }) break end
				table.insert(parts, 1, { p:match("[^/]*$"), p })
				p = p:match("^(.*)/[^/]*$")
			end
		end
		local function width(q) return q[1] == "" and 32 or min(170, textwidth(q[1], { size = theme.size }) + (q[3] and 40 or 22)) end
		local all = 0
		for _, q in ipairs(parts) do all = all + width(q) + 2 end
		while #parts > 1 and all > u.w - x - 76 do all = all - width(parts[1]) - 2 table.remove(parts, 1) end
		for i, q in ipairs(parts) do
			u:button(x, y + 3, width(q), 28, q[1], function() go(q[2]) end, { icon = q[3], on = i == #parts })
			x = x + width(q) + 2
		end
		u:button(u.w - 68, y + 2, 30, 30, "", function() editing = true xf.setentry(place, t.dir) place.all = true a.entry = place end, { icon = "editor", flat = true })
		u:button(u.w - 36, y + 2, 30, 30, "", function() finding.open = true a.entry = finding end, { icon = "find", flat = true })
	end
	y = y + 36
	c:line(0, y - 0.5, u.w, y - 0.5, { color = theme.border })
	local left, bottom = 0, u.h - 24
	if xf.conf["files.side"] == "places" and u.w > 420 then left = 170 side(u, 0, y, left, bottom - y) end
	if #tabs > 1 then
		local tw = min(180, (u.w - left) / #tabs)
		for i, q in ipairs(tabs) do
			local tx = left + (i - 1) * tw
			u:at(tx, y, tw, 26, { drop = dropinto(q.dir), click = function() tab, search = i, nil finding.open = nil a:set{ title = title() } end, middle = function() closetab(i) end })
			c:rect(tx, y, tw - 1, 26, { color = i == tab and theme.base or theme.bg })
			if i == tab then c:rect(tx, y, tw - 1, 2, { color = theme.accent }) end
			u:text(tx + 10, y + 14, q.dir == trash and "Trash" or q.dir == "/" and "File System" or q.dir:match("[^/]*$"), { width = tw - 36, color = i ~= tab and theme.dim or nil })
			u:button(tx + tw - 24, y + 4, 19, 19, "", function() closetab(i) end, { icon = "close", flat = true, isize = 11 })
		end
		y = y + 26
	end
	local view = xf.conf["files.view"]
	if intrash() then
		c:rect(left, y, u.w - left, 34, { color = theme.accent .. "30" })
		u:text(left + 12, y + 17, "The trash")
		u:button(u.w - 124, y + 4, 116, 26, "Empty Trash", function() kinds.emptytrash(true, reload) end, { off = #t.files == 0 })
		u:button(u.w - 232, y + 4, 102, 26, "Restore", function() kinds.restore(paths(), reload) end, { off = #chosen() == 0 })
		y = y + 34
	end
	if view == "list" or search then list(u, left, y, u.w - left, bottom - y) else icons(u, left, y, u.w - left, bottom - y, view == "compact") end
	-- what there is, in words
	c:line(0, bottom + 0.5, u.w, bottom + 0.5, { color = theme.border })
	local l, words = chosen(), nil
	if #l == 1 then
		local f = l[1]
		words = '"' .. f.name .. '" ' .. (f.link and "link to " .. f.link or kinds.type(f)[3] .. (f.dir and "" or " | " .. xf.bytes(f.size)))
	else
		local n, size, from = 0, 0, #l > 0 and l or t.files
		for _, f in ipairs(from) do n = n + 1 if not f.dir then size = size + f.size end end
		words = n .. (n == 1 and " item" or " items") .. (#l > 0 and " selected" or "") .. " (" .. xf.bytes(size) .. ")" .. (t.free and " | Free space: " .. t.free or "")
	end
	if kinds.busy() then words = words .. " | Working..." end
	u:text(10, bottom + 13, words, { width = u.w - 20 })
end

local typed, typedat = "", 0
local function key(k, m)
	local t = T()
	if k == "ctrl-l" then editing = true xf.setentry(place, t.dir) place.all = true a.entry = place return true end
	if k == "ctrl-f" then finding.open = true a.entry = finding return true end
	if a.entry then
		if k == "escape" then editing, finding.open = false, nil if search then search = nil load(t) end return true end
		return false
	end
	local n = #t.files
	local move = ({ left = -1, right = 1, up = -cols, down = cols, pageup = -cols * page, pagedown = cols * page, home = -1e6, ["end"] = 1e6 })[k]
	if move and n > 0 and not m.alt then
		if (k == "left" or k == "right") and cols == 1 then return true end
		local i = t.cur and max(1, min(n, t.cur + move)) or 1
		if m.shift and not t.from then t.from = t.cur or i end
		pick(i, { shift = m.shift })
		t.s.show = i
		return true
	end
	local does = {
		["return"] = openall, backspace = up, f2 = rename, f5 = reload, ["ctrl-r"] = reload, ["ctrl-t"] = function() newtab(t.dir) end, ["ctrl-w"] = function() closetab() end, ["ctrl-q"] = quit,
		["ctrl-n"] = function() create(true) end, ["ctrl-a"] = selectall, ["ctrl-s"] = pattern, ["ctrl-c"] = function() kinds.copy(paths()) cutnow = {} end, ["ctrl-x"] = function() kinds.copy(paths(), true) cutnow = kinds.cutfiles() end,
		["ctrl-v"] = function() if not intrash() then kinds.paste(t.dir, reload) end end, f9 = function() xf.save("files.hidden", not xf.conf["files.hidden"]) reload() end,
		["ctrl-b"] = function() xf.save("files.side", xf.conf["files.side"] == "places" and "none" or "places") end, ["ctrl-p"] = function() local l = chosen() properties(l[1] and l[1].path or t.dir) end,
		f6 = function() xf.save("files.view", "icons") end, f7 = function() xf.save("files.view", "list") end, f8 = function() xf.save("files.view", "compact") end,
		escape = function() t.sel, t.cur = {}, nil end, f4 = function() spawn("cd " .. quote(t.dir) .. "; " .. xf.terminal()) end,
	}
	does.delete = function() remove(m.shift) end
	does["ctrl-1"], does["ctrl-2"], does["ctrl-3"], does["ctrl-h"] = does.f6, does.f7, does.f8, does.f9
	does["ctrl-+"] = function() xf.save("files.zoom", min(128, xf.conf["files.zoom"] + 16)) end
	does["ctrl-="] = does["ctrl-+"]
	does["ctrl--"] = function() xf.save("files.zoom", max(16, xf.conf["files.zoom"] - 16)) end
	does["ctrl-0"] = function() xf.save("files.zoom", nil) end
	if m.alt then does = { left = back, right = forward, up = up, home = function() go(xf.home) end, ["return"] = function() local l = chosen() properties(l[1] and l[1].path or t.dir) end } end
	if does[k] then does[k]() return true end
	if k == "space" then k = " " end
	if k:match("^[\32-\126]$") or k:match("^[\194-\244][\128-\191]+$") then	-- to the name that begins so
		if os.clock() - typedat > 1 then typed = "" end
		typed, typedat = typed .. k:lower(), os.clock()
		for i, f in ipairs(t.files) do
			if f.name:lower():sub(1, #typed) == typed then pick(i) t.s.show = i break end
		end
		return true
	end
end

local start = arg[1] or xf.home
start = start:gsub("^file://", "")
if start:sub(1, 1) ~= "/" and start ~= "trash:" and start:sub(1, 1) ~= "~" then start = xf.trim(xf.sh("pwd")) .. "/" .. start end
if start ~= "trash:" and xf.sh("[ -d " .. quote(start) .. " ] && echo y") == "" then
	if xf.exists(start) then kinds.open(start) return end
	xf.error("Failed to open \"" .. start .. "\"", "No such file or directory.")
	return
end
local places = {}
for _, d in ipairs{ { "Desktop", "folder-desktop" }, { "Documents", "folder-documents" }, { "Downloads", "folder-download" }, { "Music", "folder-music" }, { "Pictures", "folder-pictures" }, { "Videos", "folder-videos" } } do
	if xf.sh("[ -d " .. quote(xf.home .. "/" .. d[1]) .. " ] && echo y") ~= "" then places[#places + 1] = { d[1], d[2], xf.home .. "/" .. d[1] } end
end
finddevices()
newtab(start)
tabs[1].places = places
local function free()
	for _, t in ipairs(tabs) do
		t.places = places
		local n = xf.sh("df -P -B1 " .. quote(t.dir) .. " | tail -n 1"):match("%s%d+%s+%d+%s+(%d+)%s")
		t.free = n and xf.bytes(n)
	end
end
free()
a = xf.app{ title = title(), size = { 760, 520 }, draw = draw, key = key, closed = function() quit() end }
xf.listen(function(what) if what == "config" then reload() elseif what == "desktop" then free() end end)
-- others change files too
every(2500, function()
	local t = T()
	t.places = places
	if not search and stamp(t.dir) ~= t.stamp then load(t, true) free() end
	local n = #devices
	finddevices()
	if #devices ~= n then a:redraw() end
end)
