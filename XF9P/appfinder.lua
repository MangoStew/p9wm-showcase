-- xfce4-appfinder: every application, by category and by what you type.
--	p9ui appfinder.lua [--collapsed]	collapsed: only the line, to run a command
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local quote = xf.quote
local small = arg[1] == "--collapsed" or arg[1] == "-c"
local histfile = xf.cachedir .. "/history"
local history = xf.lines(xf.readfile(histfile) or "")	-- commands, the last first
local usedfile = xf.cachedir .. "/used"
local used = {}
for n, id in (xf.readfile(usedfile) or ""):gmatch("(%d+) ([^\n]+)") do used[id] = tonumber(n) end

local marks = {}	-- bookmarks
for id in (xf.readfile(xf.confdir .. "/bookmarks") or ""):gmatch("[^\n]+") do marks[id] = true end
local function mark(a)
	marks[a.id] = not marks[a.id] or nil
	local t = {}
	for id in pairs(marks) do t[#t + 1] = id .. "\n" end
	table.sort(t)
	os.execute("mkdir -p " .. quote(xf.confdir))
	xf.writefile(xf.confdir .. "/bookmarks", table.concat(t))
end

local cat, e, s, found = 1, xf.entry(), { sel = 1 }, {}
local cats = { { "All Applications", "apps" }, { "Bookmarks", "folder-home" }, { "Commonly Used", "session" } }
do
	local have = {}
	for _, a in ipairs(xf.apps()) do have[xf.category(a)] = true end
	for i, c in ipairs(xf.categories) do if have[i] then cats[#cats + 1] = { c[1], c[2], i } end end
end
local a

local function search()
	local q, t = e.text:lower(), {}
	for _, app in ipairs(xf.apps()) do
		local c = cats[cat]
		local inside = cat == 1 or cat == 2 and marks[app.id] or cat == 3 and used[app.id] or c[3] and xf.category(app) == c[3]
		if small then inside = true end
		if inside then
			local r = 0
			for w in q:gmatch("%S+") do
				local at = app.name:lower():find(w, 1, true)
				if at == 1 then r = r + 100 elseif at then r = r + 60
				elseif ((app.exec or app.own or "") .. " " .. app.generic .. " " .. app.keywords .. " " .. app.comment):lower():find(w, 1, true) then r = r + 20
				else r = nil break end
			end
			if r then t[#t + 1] = { app, r + math.min(30, used[app.id] or 0), #t } end
		end
	end
	table.sort(t, function(x, y) if x[2] ~= y[2] and (q ~= "" or cat == 3) then return x[2] > y[2] end return x[3] < y[3] end)
	found = {}
	for i, x in ipairs(t) do found[i] = x[1] end
	s.sel, s.top = 1, 0
end

local function launch(app)
	used[app.id] = (used[app.id] or 0) + 1
	local t = {}
	for id, n in pairs(used) do t[#t + 1] = n .. " " .. id .. "\n" end
	os.execute("mkdir -p " .. quote(xf.cachedir))
	xf.writefile(usedfile, table.concat(t))
	xf.launch(app)
	quit()
end

local function command(c)
	c = xf.trim(c)
	if c == "" then return end
	local t = { c }
	for _, h in ipairs(history) do if h ~= c and #t < 50 then t[#t + 1] = h end end
	os.execute("mkdir -p " .. quote(xf.cachedir))
	xf.writefile(histfile, table.concat(t, "\n") .. "\n")
	local first = c:match("^%S+")
	if c:match("^/") and xf.sh("[ -d " .. quote(c) .. " ] && echo y") ~= "" then xf.run("thunar " .. quote(c)) quit() end
	if c:match("^https?://") then xf.run("browser " .. quote(c)) quit() end
	if c:sub(1, 1) == "#" then spawn(xf.terminal() .. " man " .. quote(c:sub(2))) quit() end
	if not c:find("[=;|&<>$(){}]") and not xf.has(first) then return xf.error('Failed to execute "' .. first .. '"', "There is no such program.") end
	spawn(c)
	quit()
end

local function go()
	local q = xf.trim(e.text)
	if not small and found[s.sel] then return launch(found[s.sel]) end
	-- an application by its name, else a command
	if small and found[1] and q ~= "" and found[1].name:lower() == q:lower() then return launch(found[1]) end
	command(q)
end

local hist
local function guess()	-- what the command may be: from what was run
	if e.text == "" then return nil end
	for _, h in ipairs(history) do if h:sub(1, #e.text) == e.text and h ~= e.text then return h end end
end

local function menu(p, i, x, y)
	local app = found[i]
	xf.menu{ p = p, x = x, y = y, items = {
		{ app.name, off = true, bold = true }, "-", { marks[app.id] and "Remove From Bookmarks" or "Add to Bookmarks", function() mark(app) search() p:redraw() end }, "-",
		{ "Launch", function() launch(app) end, icon = "run" },
		{ "Add to Panel", function() xf.save("dock.items", xf.conf["dock.items"] .. " " .. app.id) end, icon = "panel", off = app.own ~= nil },
		{ "Add to Desktop", function() os.execute("mkdir -p ~/Desktop; cp -- " .. quote(app.file) .. " ~/Desktop/") xf.tell("xf9p desktop") end, icon = "desktop", off = not app.file },
		{ "Edit...", function() xf.run("mousepad " .. quote(app.file)) end, icon = "editor", off = not app.file } } }
end

a = xf.app{ title = "Application Finder", size = small and { 440, 104 } or { 640, 480 },
	draw = function(u)
		if small then
			u:icon("search", 14, 14, 32)
			u:entry(58, 16, u.w - 72, 30, e, { hint = "Run a command, an application or #manpage", change = search })
			local g = guess()
			if g then u:text(60, 58, "tab: " .. g, { color = theme.dim, width = u.w - 76 }) end
			u:button(14, 66, 34, 28, "", function() xf.run("appfinder") quit() end, { icon = "down" })
			u:button(u.w - 208, 66, 94, 28, "Close", quit)
			u:button(u.w - 108, 66, 94, 28, "Launch", go, { primary = true })
			return
		end
		u:icon("search", 12, 12, 32)
		u:entry(56, 14, u.w - 68, 30, e, { hint = "Search for an application", icon = "find", change = search })
		local top, bottom = 56, u.h - 48
		for i, c in ipairs(cats) do
			local y = top + (i - 1) * 27
			if y + 27 <= bottom then u:button(8, y, 164, 26, c[1], function() cat = i search() end, { flat = true, icon = c[2], align = "left", on = i == cat }) end
		end
		u:rows(180, top, u.w - 190, bottom - top, s, { n = #found, row = 42, draw = function(i, x, y, w, h, on)
			local app = found[i]
			xf.icon(u.c, xf.iconof(app), x + 8, y + 5, 32, on and theme.ink or nil)
			local about = app.comment ~= "" and app.comment or app.generic
			u:text(x + 50, y + (about ~= "" and 13 or 21), app.name, { bold = true, color = on and theme.ink or nil, width = w - 60 })
			if about ~= "" then u:text(x + 50, y + 30, about, { size = theme.size - 1, color = on and theme.ink or theme.dim, width = w - 60 }) end
		end, open = function(i) launch(found[i]) end, menu = function(i, x, y) menu(u.p, i, x, y) end })
		if #found == 0 then u:text(180 + (u.w - 190) / 2, (top + bottom) / 2, "Nothing found", { align = "center", color = theme.dim }) end
		u:button(12, u.h - 38, 34, 28, "", function() xf.run("appfinder --collapsed") quit() end, { icon = "up" })
		u:button(u.w - 204, u.h - 38, 94, 28, "Close", quit)
		u:button(u.w - 104, u.h - 38, 94, 28, "Launch", go, { primary = true, off = #found == 0 })
	end,
	key = function(k)
		if k == "escape" then quit()
		elseif k == "return" then go() return true
		elseif small and k == "tab" then local g = guess() if g then xf.setentry(e, g) end return true
		elseif small and (k == "up" or k == "down") and #history > 0 then
			hist = math.max(1, math.min(#history, (hist or 0) + (k == "up" and 1 or -1)))
			xf.setentry(e, history[hist])
			return true
		elseif not small and (k == "up" or k == "down" or k == "pageup" or k == "pagedown") then return xf.rowkey(s, #found, k) end
	end }
search()
