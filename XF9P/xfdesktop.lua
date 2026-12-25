-- xfdesktop: the wallpaper, the icons on it, and the menus of a click there.
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
xf.stay = true
local quote = xf.quote
local walls, items = {}, {}	-- panels by monitor; { name, icon, path, kind }
local selected, band = {}, nil
local dir = xf.trim(xf.sh("xdg-user-dir DESKTOP"))
if dir == "" or dir == xf.home or dir == xf.home .. "/" then dir = xf.home .. "/Desktop" end
local trash = xf.datadir .. "/Trash"
local positions = {}	-- name -> column, row
local posfile = xf.confdir .. "/icons"

local kinds = dofile(xf.dir .. "/kinds.lua")(xf)

for x, y, n in (xf.readfile(posfile) or ""):gmatch("(%d+) (%d+) ([^\n]+)") do positions[n] = { tonumber(x), tonumber(y) } end
local function savepositions()
	local t = {}
	for n, p in pairs(positions) do t[#t + 1] = p[1] .. " " .. p[2] .. " " .. n .. "\n" end
	os.execute("mkdir -p " .. quote(xf.confdir))
	xf.writefile(posfile, table.concat(t))
end

local lastlist
local function look()
	local conf, t = xf.conf, {}
	local full = xf.sh("ls -A " .. quote(trash .. "/files") .. " | head -n 1") ~= ""
	if conf["desk.home"] then t[#t + 1] = { name = "Home", icon = "folder-home", path = xf.home, kind = "dir" } end
	if conf["desk.filesystem"] then t[#t + 1] = { name = "File System", icon = "drive", path = "/", kind = "dir" } end
	if conf["desk.trash"] then t[#t + 1] = { name = "Trash", icon = full and "trash-full" or "trash", path = "trash:", kind = "trash" } end
	if conf["desk.files"] then
		for _, f in ipairs(kinds.list(dir, false)) do
			local it = { name = f.name, icon = kinds.icon(f), path = f.path, kind = f.dir and "dir" or "file", file = f }
			if f.name:match("%.desktop$") then
				local s = xf.readfile(f.path) or ""
				it.exec = s:match("\nExec=([^\n]*)")
				it.name = s:match("\nName=([^\n]*)") or f.name
				it.terminal = s:match("\nTerminal=true") ~= nil
				it.icon = xf.appicon(s:match("\nIcon=([^\n]*)"))
			end
			t[#t + 1] = it
		end
	end
	local now = {}
	for i, it in ipairs(t) do now[i] = it.name .. "\1" .. it.icon .. "\1" .. it.path end
	now = table.concat(now, "\2")
	if now == lastlist then return end
	lastlist, items = now, t
	for _, p in pairs(walls) do p:redraw() end
end

local function open(it)
	if it.kind == "trash" then xf.run("thunar trash:")
	elseif it.kind == "dir" then xf.run("thunar " .. quote(it.path))
	elseif it.exec then xf.launch{ exec = it.exec, name = it.name, terminal = it.terminal }
	else kinds.open(it.path) end
end

local function cell() return math.max(84, xf.conf["desk.iconsize"] + 40), xf.conf["desk.iconsize"] + 44 end

-- Icons go down from the top left, but for those that were put somewhere.
local function layout(p)
	local cw, ch = cell()
	local top, bottom = p.top or 0, p.bottom or 0
	local rows, cols = math.max(1, math.floor((p.h - top - bottom - 12) / ch)), math.max(1, math.floor((p.w - 12) / cw))
	local taken = {}
	for _, it in ipairs(items) do
		local at = positions[it.name]
		it.col = nil
		if at and at[1] < cols and at[2] < rows and not taken[at[1] .. " " .. at[2]] then
			it.col, it.row = at[1], at[2]
			taken[at[1] .. " " .. at[2]] = true
		end
	end
	local c, r = 0, 0
	for _, it in ipairs(items) do
		if not it.col then
			while taken[c .. " " .. r] do
				r = r + 1
				if r >= rows then r = 0 c = c + 1 end
			end
			it.col, it.row = c, r
			taken[c .. " " .. r] = true
		end
		it.x, it.y = 6 + it.col * cw, top + 6 + it.row * ch
	end
end

local function wrap2(s, w, size)	-- in two lines at most
	if textwidth(s, { size = size }) <= w then return { s } end
	local t = xf.chars(s)
	local n = #t
	while n > 1 and textwidth(table.concat(t, "", 1, n), { size = size }) > w do n = n - 1 end
	local cut = n
	for i = n, math.max(1, n - 8), -1 do if t[i] == " " or t[i] == "-" or t[i] == "_" then cut = i break end end
	return { table.concat(t, "", 1, cut), table.concat(t, "", cut + 1) }
end

-- Xfce's own wallpaper is not ours to copy: this one is drawn, a blue with hills
local function ownwall(c, p)
	local w, h = p.w, p.h
	local n = 48
	for i = 0, n - 1 do
		local v = i / (n - 1)
		c:rect(0, math.floor(h * i / n), w, math.ceil(h / n) + 1, { color = ("%02x%02x%02x"):format(24 + 34 * v, 78 + 76 * v, 128 + 72 * v) })
	end
	c:circle(w * 0.78, h * 0.3, h * 0.42, { color = "ffffff0a" })
	c:circle(w * 0.78, h * 0.3, h * 0.27, { color = "ffffff0c" })
	c:circle(w * 0.78, h * 0.3, h * 0.13, { color = "ffffff12" })
	local function hill(y, a, k, shift)
		local d = { ("M 0 %g"):format(h) }
		for i = 0, 24 do
			local x = w * i / 24
			d[#d + 1] = ("L %.1f %.1f"):format(x, h * (y + a * math.sin(i / 24 * 6.3 + shift) + a * 0.4 * math.sin(i / 24 * 15 + shift * 2)))
		end
		d[#d + 1] = ("L %g %g Z"):format(w, h)
		c:path(table.concat(d, " "), { color = k })
	end
	hill(0.72, 0.05, "1d5c8c90", 0.4)
	hill(0.80, 0.045, "164a73b0", 2.1)
	hill(0.89, 0.035, "0f3553d0", 4.0)
	-- the mouse, large and faint
	xf.icon(c, "xfce", w / 2 - h * 0.13, h * 0.36, h * 0.26, "ffffff38", "2f7099")
end

local wallok, wallname
local function wallpaper()
	local f = xf.conf["desk.wallpaper"]
	if f ~= wallname then wallname, wallok = f, f:sub(1, 1) == ":" or xf.goodimage(f) end
	return wallok and f or nil
end

-- ---- menus ----

local clip	-- as Thunar has it: ~/.cache/xf9p/clipboard
local function newname(base)
	local name, n = base, 1
	while xf.sh("[ -e " .. quote(dir .. "/" .. name) .. " ] && echo y") ~= "" do n = n + 1 name = base .. " " .. n end
	return dir .. "/" .. name
end

local function appitems()
	local by, t = {}, {}
	for _, a in ipairs(xf.apps()) do
		local i = xf.category(a)
		by[i] = by[i] or {}
		table.insert(by[i], a)
	end
	for i, c in ipairs(xf.categories) do
		if by[i] then
			t[#t + 1] = { c[1], icon = c[2], sub = function()
				local s = {}
				for j, a in ipairs(by[i]) do s[j] = { a.name, function() xf.launch(a) end, icon = xf.iconof(a) } end
				return s
			end }
		end
	end
	return t
end

local function wallmenu()
	return {
		{ "Create Folder...", function() xf.ask{ title = "Create New Folder", icon = "folder", head = "Enter the name:", entry = "New Folder", stay = true, buttons = { { "Cancel" }, { "Create", function(s)
			if s ~= "" and not s:find("/", 1, true) then os.execute("mkdir -p " .. quote(dir) .. "; mkdir " .. quote(dir .. "/" .. s)) look() end end, primary = true } } } end, icon = "folder" },
		{ "Create Document", icon = "text", sub = { { "Empty File", function() os.execute("mkdir -p " .. quote(dir) .. "; : >" .. quote(newname("New File"))) look() end, icon = "file" } } },
		{ "Create Launcher...", function() xf.run("settings launcher " .. quote(dir)) end, icon = "exec" }, "-",
		{ "Paste", function() kinds.paste(dir, function() look() end) end, icon = "paste", off = not kinds.canpaste() }, "-",
		{ "Open Terminal Here", function() spawn("cd " .. quote(dir) .. " 2>/dev/null; " .. xf.terminal()) end, icon = "terminal" },
		{ "Open in File Manager", function() os.execute("mkdir -p " .. quote(dir)) xf.run("thunar " .. quote(dir)) end, icon = "folder-open" }, "-",
		{ "Arrange Desktop Icons", function() positions = {} savepositions() for _, p in pairs(walls) do p:redraw() end end },
		{ "Desktop Settings...", function() xf.run("settings desktop") end, icon = "desktop" }, "-",
		{ "Applications", icon = "apps", sub = appitems },
	}
end

local function iconmenu(p, it)
	local list = {}
	for _, o in ipairs(items) do if selected[o.path] and o.file then list[#list + 1] = o.path end end
	if it.kind == "trash" then
		return { { "Open", function() open(it) end, icon = "folder-open", bold = true }, "-", { "Empty Trash", function() kinds.emptytrash(true, look) end, icon = "trash", off = it.icon == "trash" } }
	end
	local t = { { it.exec and "Launch" or "Open", function() open(it) end, icon = it.icon, bold = true } }
	if it.kind == "file" and not it.exec then t[#t + 1] = { "Open With", sub = function() return kinds.openwith(it.path) end } end
	if it.kind == "dir" then t[#t + 1] = { "Open Terminal Here", function() spawn("cd " .. quote(it.path) .. "; " .. xf.terminal()) end, icon = "terminal" } end
	if it.file then
		for _, x in ipairs{ "-", { "Cut", function() kinds.copy(list, true) end, icon = "cut" }, { "Copy", function() kinds.copy(list) end, icon = "copy" }, "-",
			{ "Move to Trash", function() kinds.trash(list, look) end, icon = "trash" },
			{ "Rename...", function() xf.ask{ title = "Rename", icon = it.icon, head = 'Rename "' .. it.file.name .. '" to:', entry = it.file.name, stay = true, buttons = { { "Cancel" }, { "Rename", function(s)
				kinds.rename(it.path, s) look() end, primary = true } } } end } } do t[#t + 1] = x end
	end
	t[#t + 1] = "-"
	t[#t + 1] = { "Properties...", function() xf.run("thunar --properties " .. quote(it.path)) end, icon = "about" }
	return t
end

local function windowlist()
	local t = {}
	for i = 1, xf.conf["ws.count"] do
		t[#t + 1] = { xf.workspacename(i), function() xf.act("view " .. i) end, bold = i == xf.state.ws }
		for _, w in ipairs(xf.state.windows) do
			if w.ws == i then t[#t + 1] = { (w.min and "[%s]" or "%s"):format(w.label ~= "" and w.label or "Untitled"), function() xf.act("activate " .. w.id) end, icon = xf.windowicon(w.label) } end
		end
		t[#t + 1] = "-"
	end
	t[#t + 1] = { "Add Workspace", function() xf.save("ws.count", xf.conf["ws.count"] + 1) end, icon = "plus", off = xf.conf["ws.count"] >= 12 }
	t[#t + 1] = { "Remove Last Workspace", function() xf.save("ws.count", xf.conf["ws.count"] - 1) end, icon = "minus", off = xf.conf["ws.count"] < 2 }
	return t
end

-- ---- the panels ----

local lastclick, lastat = nil, 0
local function wall(o, first)
	-- the picture is a panel of its own, or each move of the pointer would draw it
	local back = panel{ size = { 0, 0 }, layer = "background", reserve = -1, input = "none", output = o.name }
	function back.draw(c)
		local style = xf.conf["desk.style"]
		c:rect(0, 0, back.w, back.h, { color = xf.conf["desk.color"] })
		local f = style ~= "none" and wallpaper()
		if f == ":xf9p" then ownwall(c, back)
		elseif f then c:image(0, 0, back.w, back.h, f, { cover = style == "zoomed" or nil, once = true }) end
	end
	local p = panel{ size = { 0, 0 }, layer = "bottom", reserve = -1, output = o.name, keyboard = "click" }
	p.back, p.scale, p.first = back, o.scale, first
	walls[o.name] = p
	function p.closed() if walls[o.name] == p then walls[o.name] = nil end back:close() end
	function p.draw(c)
		if not p.first then return end
		p.top = xf.conf["panel.position"] == "top" and xf.conf["panel.size"] or 0
		p.bottom = xf.conf["panel.position"] == "bottom" and xf.conf["panel.size"] or 0
		layout(p)
		local cw, ch = cell()
		local s = xf.conf["desk.iconsize"]
		for i, it in ipairs(items) do
			local x, y = it.x, it.y
			if p.dragging and selected[it.path] then x, y = x + p.dx, y + p.dy end
			if p.dropover == "i" .. i then c:rect(x + 2, y, cw - 4, ch - 4, { radius = 4, color = theme.accent .. "80" }) end
			if p.over == "i" .. i and not selected[it.path] then c:rect(x + 2, y, cw - 4, ch - 4, { radius = 4, color = "ffffff20" }) end
			xf.icon(c, it.icon, x + (cw - s) / 2, y + 4, s)
			for j, l in ipairs(wrap2(it.name, cw - 10, theme.size - 1)) do
				local ty = y + s + 14 + (j - 1) * 15
				local tw = math.min(cw - 6, textwidth(l, { size = theme.size - 1 }))
				if selected[it.path] then c:rect(x + (cw - tw) / 2 - 4, ty - 8, tw + 8, 16, { radius = 3, color = theme.accent }) end
				c:text(x + cw / 2 + 1, ty + 1, l, { size = theme.size - 1, align = "center", width = cw - 6, color = "000000a0" })
				c:text(x + cw / 2, ty, l, { size = theme.size - 1, align = "center", width = cw - 6, color = "ffffff" })
			end
			c:click(it.x, it.y, cw, ch, "i" .. i)
		end
		if band then
			local x, y, w, h = math.min(band[1], band[3]), math.min(band[2], band[4]), math.abs(band[1] - band[3]), math.abs(band[2] - band[4])
			c:rect(x, y, w, h, { color = theme.accent .. "40" })
			c:rect(x, y, w, h, { color = theme.accent, border = 1 })
		end
	end
	local function item(name) return items[tonumber(name:match("^i(%d+)$") or "")] end
	function p.press(name, x, y, b, m)
		local it = item(name)
		p.px, p.py, p.dx, p.dy = x, y, 0, 0
		if it then
			if m.ctrl and b == 1 then selected[it.path] = not selected[it.path] or nil
			elseif not selected[it.path] then selected = { [it.path] = true } end
		else
			if not m.ctrl then selected = {} end
			if b == 1 then band = { x, y, x, y } end
		end
		p:redraw()
	end
	function p.drag(name, x, y, b)
		if b ~= 1 then return end
		if band then
			band[3], band[4] = x, y
			local cw, ch = cell()
			selected = {}
			for _, i in ipairs(items) do
				if i.x and i.x + cw > math.min(band[1], x) and i.x < math.max(band[1], x) and i.y + ch > math.min(band[2], y) and i.y < math.max(band[2], y) then selected[i.path] = true end
			end
		elseif item(name) then
			p.dx, p.dy = x - p.px, y - p.py
			if not p.dragging and not p.gives and math.abs(p.dx) + math.abs(p.dy) > 8 then
				-- files can go to another window; the others only elsewhere here
				local l = {}
				for _, i in ipairs(items) do if selected[i.path] and i.file then l[#l + 1] = i.path end end
				if #l > 0 then
					p.gives = true
					p:carry{ type = "files", data = l, label = #l == 1 and item(name).name or #l .. " files" }
				else p.dragging = true end
			end
		end
		p:redraw()
	end
	local function rearrange()	-- what is selected goes by dx, dy
		local cw, ch = cell()
		local moved = {}
		for _, it in ipairs(items) do
			if selected[it.path] then moved[it.name] = { math.max(0, math.floor((it.x + p.dx - 6) / cw + 0.5)), math.max(0, math.floor((it.y + p.dy - 6 - p.top) / ch + 0.5)) } end
		end
		for _, it in ipairs(items) do positions[it.name] = moved[it.name] or { it.col, it.row } end	-- the others stay
		savepositions()
	end
	function p.release()
		band, p.gives = nil, nil
		if p.dragging then
			p.dragging, p.dragged = false, true
			rearrange()
		end
		p:redraw()
	end
	function p.dropped() p.gives, p.dropover = nil, nil p:redraw() end
	function p.dragover(name)
		local it = item(name)
		local on = it and (it.kind == "dir" or it.kind == "trash") and name or nil
		if on ~= p.dropover then p.dropover = on p:redraw() end
	end
	function p.dragout() p.dropover = nil p:redraw() end
	function p.drop(name, x, y, kind, data, m)
		p.dropover = nil
		p:redraw()
		if kind ~= "files" then return end
		local it = item(name)
		if it and it.kind == "trash" then return kinds.trash(data, look) end
		if it and it.kind == "dir" and not selected[it.path] then return kinds.drop(data, it.path, m, look) end
		if p.gives and not m.ctrl then
			p.dx, p.dy = x - p.px, y - p.py
			return rearrange()
		end
		os.execute("mkdir -p " .. quote(dir))
		kinds.drop(data, dir, m, look)
	end
	function p.click(name, x, y, b)
		if p.dragged then p.dragged = nil return end
		local it = item(name)
		local ox, oy = xf.output(o.name), nil
		if b == 3 then return xf.menu{ out = ox, x = x, y = y, items = it and iconmenu(p, it) or wallmenu() } end
		if b == 2 then
			xf.readstate()
			return xf.menu{ out = ox, x = x, y = y, items = windowlist() }
		end
		if not it then return end
		local now = os.clock()
		if xf.conf["desk.single"] or lastclick == it.path and now - lastat < 0.4 then lastclick = nil open(it) else lastclick, lastat = it.path, now end
	end
	function p.wheel(name, way) if name == "-" then xf.act(way == "up" and "prev" or "next") end end
	function p.enter() p:redraw() end
	function p.leave() p:redraw() end
	function p.key(k)
		local at
		for i, it in ipairs(items) do if selected[it.path] then at = i break end end
		if k == "return" and at then open(items[at])
		elseif k == "delete" then
			local list = {}
			for _, it in ipairs(items) do if selected[it.path] and it.file then list[#list + 1] = it.path end end
			if #list > 0 then kinds.trash(list, look) end
		elseif k == "ctrl-a" then for _, it in ipairs(items) do selected[it.path] = true end
		elseif (k == "down" or k == "up") and #items > 0 then
			at = math.max(1, math.min(#items, (at or 0) + (k == "down" and 1 or -1)))
			selected = { [items[at].path] = true }
		end
		p:redraw()
	end
end

local function monitors()
	local outs, there = xf.outputs(), {}
	for i, o in ipairs(outs) do
		there[o.name] = true
		if walls[o.name] and (walls[o.name].scale ~= o.scale or walls[o.name].first ~= (i == 1)) then walls[o.name]:close() end
		if not walls[o.name] then wall(o, i == 1) end
	end
	for n, p in pairs(walls) do if not there[n] then p:close() end end
end

local was = ""
local function wallkey() return table.concat({ xf.conf["desk.wallpaper"], xf.conf["desk.color"], xf.conf["desk.style"] }, "\1") end
xf.listen(function(what, rest)
	if what == "config" then
		lastlist = nil
		look()
		for _, p in pairs(walls) do p:redraw() if wallkey() ~= was then p.back:redraw() end end
		was = wallkey()
	elseif what == "desktop" then look()	-- Thunar changed something
	elseif what == "quit" then quit()
	elseif what == "event" and rest:sub(1, 7) == "output " then monitors()
	elseif what == "event" and rest:sub(1, 7) == "status " then xf.readstate() end
end)
was = wallkey()
xf.readstate()
monitors()
look()
every(4000, look)
