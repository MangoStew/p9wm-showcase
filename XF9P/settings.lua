-- xfce4-settings: the Settings Manager and all its dialogs.
--	p9ui settings.lua [PAGE]	appearance, desktop, panel, wm, ... (pages in defaults.lua)
--	p9ui settings.lua launcher DIR	a new launcher there
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local quote, floor, max, min = xf.quote, math.floor, math.max, math.min
local page, a = arg[1], nil
local byname = {}
for _, p in ipairs(xf.defaults.pages) do byname[p[1]] = p end
local C = xf.conf
local function set(k) return function(v) xf.save(k, v) end end
local titled = {}	-- each page's things: size, draw
local state = {}	-- what a page keeps while it is shown

-- a row: words at the left, then what draw makes of the rest
local function row(u, y, words, x) u:text(x or 24, y + 14, words) end

-- a slider that saves only when it is let go
local held = {}
local function slide(u, x, y, w, key, lo, hi, step, format)
	local v = held[key] or C[key]
	u:slider(x, y, w, (v - lo) / (hi - lo), function(n, last)
		v = floor((lo + n * (hi - lo)) / step + 0.5) * step
		held[key] = v
		if last then held[key] = nil if v ~= C[key] then xf.save(key, v) end end
	end)
	u:text(x + w + 10, y, (format or "%g"):format(v))
end

-- ---- appearance ----

titled.appearance = { 540, 470, function(u, y)
	state.tab = state.tab or 1
	y = u:tabs(0, y + 6, u.w, { "Style", "Fonts" }, state.tab, function(i) state.tab = i end) + 14
	if state.tab == 1 then
		for i, n in ipairs(xf.themenames) do
			local t = xf.themes[n]
			local x, ty = 20 + ((i - 1) % 2) * 254, y + floor((i - 1) / 2) * 128
			local over = u:at(x, ty, 244, 118, { click = function() xf.save("theme", n) end })
			local c = u.c
			c:rect(x, ty, 244, 118, { radius = 4, color = theme.base })
			c:rect(x, ty, 244, 118, { radius = 4, color = n == C.theme and theme.accent or over and theme.dim or theme.border, border = n == C.theme and 2 or 1 })
			-- a small window in it
			c:rect(x + 12, ty + 12, 220, 74, { color = t.bg }) c:rect(x + 12, ty + 12, 220, 16, { color = t.title })
			c:text(x + 122, ty + 20, "Window", { size = 10, align = "center", color = t.titlefg })
			c:rect(x + 20, ty + 36, 120, 18, { radius = 2, color = t.base }) c:rect(x + 20, ty + 36, 120, 18, { radius = 2, color = t.border, border = 1 })
			c:text(x + 26, ty + 45, "Text", { size = 10, color = t.fg })
			c:rect(x + 20, ty + 60, 56, 18, { radius = 2, color = t.accent }) c:text(x + 48, ty + 69, "OK", { size = 10, align = "center", color = t.ink })
			c:rect(x + 150, ty + 36, 74, 42, { color = t.panel }) c:text(x + 187, ty + 57, "Panel", { size = 10, align = "center", color = t.panelfg })
			u:text(x + 122, ty + 103, n, { align = "center", bold = n == C.theme })
		end
		y = y + 268
		u:text(24, y, "Accent colour:")
		local x = 134
		for _, k in ipairs{ "", "398ee7", "2e9e6b", "d97b29", "c4453d", "8a5bb5", "5b6b7a", "c2478e" } do
			local ink = k ~= "" and k or (xf.themes[C.theme] or xf.themes.Greybird).accent
			u:at(x - 13, y - 13, 26, 26, { click = function() xf.save("accent", k ~= "" and k or nil) end })
			u.c:circle(x, y, 10, { color = ink })
			if k == "" then u:text(x, y, "A", { align = "center", bold = true, color = theme.ink }) end
			if C.accent == k then u.c:circle(x, y, 13, { color = theme.fg, border = 1.6 }) end
			x = x + 34
		end
	else
		state.fonts = state.fonts or { sel = nil }
		if not state.families then
			state.families = {}
			for l in xf.sh("fc-list : family | sed 's/,.*//' | sort -u"):gmatch("[^\n]+") do state.families[#state.families + 1] = l end
			for i, f in ipairs(state.families) do if f == C.font then state.fonts.sel, state.fonts.show = i, i end end
		end
		u:text(20, y + 8, "Default Font: " .. C.font, { bold = true })
		u:rows(20, y + 24, 300, 252, state.fonts, { n = #state.families, row = 25, draw = function(i, x, ry, w, h, on) u:text(x + 8, ry + 13, state.families[i], { width = w - 14, color = on and theme.ink or nil }) end })
		local f = state.families[state.fonts.sel]
		u:button(334, y + 24, 180, 28, "Use This Font", function() xf.save("font", f) end, { off = not f, primary = true })
		u:button(334, y + 58, 180, 28, "Use for Terminals, Code", function() xf.save("monofont", f) end, { off = not f })
		u:button(334, y + 92, 180, 28, "As It Was", function() xf.save("font", nil) xf.save("monofont", nil) xf.save("fontsize", nil) end)
		u:text(334, y + 146, "Size")
		u:spin(390, y + 132, 124, 28, C.fontsize, 9, 22, 1, set("fontsize"))
		u.c:rect(334, y + 176, 180, 100, { radius = 3, color = theme.base })
		if f then u.c:text(344, y + 206, "The quick brown", { size = 17, font = f, width = 164 }) u.c:text(344, y + 234, "fox jumps 0123", { size = 17, font = f, width = 164 }) end
		u:text(20, y + 296, "Fixed width: " .. C.monofont, { color = theme.dim })
	end
end }

-- ---- desktop ----

local function pictures()
	local dirs = { xf.home .. "/Pictures", xf.home .. "/Pictures/Wallpapers", xf.home .. "/.local/share/backgrounds" }
	for d in (os.getenv("XDG_DATA_DIRS") or "/usr/share"):gmatch("[^:]+") do dirs[#dirs + 1] = d .. "/backgrounds" end
	if state.dir then dirs = { state.dir } end
	local q = {}
	for i, d in ipairs(dirs) do q[i] = quote(d) end
	local t = { { ":xf9p", "XF9P" }, { ":pines", "Pines" } }
	for f in xf.sh("find -L " .. table.concat(q, " ") .. " -maxdepth 2 -type f \\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' \\) -size -20971520c | awk '!s[$0]++' | head -n 200"):gmatch("[^\n]+") do t[#t + 1] = { f, f:match("[^/]*$") } end
	return t
end
local goods = {}
titled.desktop = { 620, 540, function(u, y)
	state.tab = state.tab or 1
	y = u:tabs(0, y + 6, u.w, { "Background", "Icons" }, state.tab, function(i) state.tab = i end) + 12
	if state.tab == 1 then
		state.pics = state.pics or pictures()
		local pics, s = state.pics, state
		local cw, ch, cols, rows = 142, 104, 4, 3
		s.top = max(0, min(s.top or 0, math.ceil(#pics / cols) - rows))
		u.c:rect(14, y, u.w - 28, rows * ch + 8, { color = theme.base })
		local wheel = function(d) s.top = max(0, min(math.ceil(#pics / cols) - rows, s.top + d)) a:redraw() end
		for i = s.top * cols + 1, min(#pics, (s.top + rows) * cols) do
			local p, k = pics[i], i - 1 - s.top * cols
			local x, py = 20 + (k % cols) * cw, y + 6 + floor(k / cols) * ch
			local on = C["desk.wallpaper"] == p[1]
			local over = u:at(x, py, cw - 6, ch - 6, { click = function() if goods[p[1]] then xf.save("desk.wallpaper", p[1]) end end, wheel = wheel })
			if on or over then u.c:rect(x, py, cw - 6, ch - 6, { radius = 4, color = on and theme.accent or theme.hover }) end
			if goods[p[1]] == nil then goods[p[1]] = p[1]:sub(1, 1) == ":" or xf.goodimage(p[1]) or false end
			if p[1] == ":xf9p" then u.c:rect(x + 6, py + 6, cw - 18, 72, { color = "2a76a5" }) xf.icon(u.c, "xfce", x + (cw - 6) / 2 - 20, py + 22, 40, "ffffff90", "2a76a5")
			elseif goods[p[1]] then u.c:image(x + 6, py + 6, cw - 18, 72, p[1], { cover = true })
			else u:icon("image", x + 48, py + 20, 36) end
			u:text(x + (cw - 6) / 2, py + 88, p[2], { size = theme.size - 2, align = "center", width = cw - 16, color = on and theme.ink or nil })
		end
		u:scroll(u.w - 28, y + 1, rows * ch + 6, math.ceil(#pics / cols), rows, s.top, function(v) s.top = v end)
		y = y + rows * ch + 18
		s.entry = s.entry or xf.entry(xf.short(state.dir or xf.home .. "/Pictures"))
		u:text(20, y + 14, "Folder:")
		u:entry(76, y, 250, 28, s.entry, { icon = "folder", focus = false, enter = function(t)
			if t:sub(1, 1) == "~" then t = xf.home .. t:sub(2) end
			state.dir, state.pics, state.top = t, nil, 0
		end })
		u:text(344, y + 14, "Style:")
		u:combo(388, y, 212, 28, C["desk.style"], { { "none", "None" }, { "stretched", "Stretched" }, { "zoomed", "Zoomed" } }, set("desk.style"))
		y = y + 38
		u:text(20, y + 14, "Colour:")
		for i, k in ipairs{ "2a5f8f", "1d1f21", "3b3f4a", "4b6a58", "7a4a4a", "5b4a78", "8a7a50", "777777", "55aaaa" } do
			local x = 76 + (i - 1) * 30
			u:at(x, y + 2, 24, 24, { click = function() xf.save("desk.color", k) end })
			u.c:rect(x, y + 2, 24, 24, { radius = 3, color = k })
			if C["desk.color"] == k then u.c:rect(x - 2, y, 28, 28, { radius = 4, color = theme.fg, border = 1.6 }) end
		end
	else
		u:frame(16, y, u.w - 32, 96, "Appearance")
		u:text(32, y + 46, "Icon size")
		slide(u, 140, y + 46, 300, "desk.iconsize", 24, 128, 8, "%d pixels")
		u:check(32, y + 76, "Single click to activate items", C["desk.single"], set("desk.single"))
		y = y + 114
		u:frame(16, y, u.w - 32, 134, "Default Icons")
		for i, q in ipairs{ { "Home", "desk.home" }, { "File System", "desk.filesystem" }, { "Trash", "desk.trash" }, { "Files of ~/Desktop", "desk.files" } } do u:check(32, y + 12 + 25 * i, q[1], C[q[2]], set(q[2])) end
	end
end }

-- ---- panel ----

titled.panel = { 540, 560, function(u, y)
	y = y + 12
	u:frame(16, y, u.w - 32, 246, "Panel")
	row(u, y + 28, "Position", 32)
	u:combo(190, y + 28, 200, 28, C["panel.position"], { { "top", "Top" }, { "bottom", "Bottom" } }, set("panel.position"))
	row(u, y + 62, "Row size", 32) slide(u, 190, y + 76, 200, "panel.size", 22, 56, 1, "%d pixels")
	row(u, y + 96, "Clock", 32)
	u:combo(190, y + 96, 200, 28, C["panel.clock"], { { "%d %b, %H:%M", os.date("%d %b, %H:%M") }, { "%H:%M", os.date("%H:%M") }, { "%H:%M:%S", os.date("%H:%M:%S") }, { "%a %d %b, %H:%M", os.date("%a %d %b, %H:%M") }, { "%I:%M %p", os.date("%I:%M %p") }, { "%Y-%m-%d %H:%M", os.date("%Y-%m-%d %H:%M") } }, set("panel.clock"))
	u:check(32, y + 144, "Show button labels", C["panel.labels"], set("panel.labels"))
	u:check(270, y + 144, "Windows from all workspaces", C["panel.allworkspaces"], set("panel.allworkspaces"))
	u:check(32, y + 172, "Show the menu's title", C["panel.menu"] ~= "", function(v) xf.save("panel.menu", v and "Applications" or "") end)
	for i, q in ipairs{ { "Volume", "panel.volume" }, { "Network", "panel.network" }, { "Battery", "panel.battery" }, { "Clipman", "panel.clipman" }, { "Tray", "panel.tray" } } do u:check(32 + (i - 1) * 94, y + 212, q[1], C[q[2]], set(q[2])) end
	y = y + 262
	u:frame(16, y, u.w - 32, 178, "Dock")
	u:check(32, y + 42, "Show it", C.dock, set("dock"))
	row(u, y + 58, "Automatically hide", 32)
	u:combo(190, y + 58, 200, 28, C["dock.hide"], { { "never", "Never" }, { "intelligently", "Intelligently" }, { "always", "Always" } }, set("dock.hide"))
	row(u, y + 92, "Row size", 32) slide(u, 190, y + 106, 200, "dock.size", 32, 80, 2, "%d pixels")
	state.items = state.items or xf.entry(C["dock.items"])
	row(u, y + 126, "Items", 32)
	u:entry(190, y + 126, u.w - 222, 28, state.items, { focus = false, enter = function(t) xf.save("dock.items", t) end })
	u:text(190, y + 166, "return saves; | is a line; firefox.desktop, say, an application", { size = theme.size - 2, color = theme.dim })
end }

-- ---- windows ----

local buttonnames = { O = "Menu", T = "Stick", S = "Shade", H = "Minimize", M = "Maximize", C = "Close" }
local shortcuts = {
	{ "Cycle windows", "alt-tab" }, { "Cycle windows (reverse)", "alt-shift-tab" }, { "Close window", "alt-f4" }, { "Stick window", "alt-f6" }, { "Move window", "alt-f7, or alt and drag" }, { "Resize window", "alt-f8, or alt and drag with button 3" },
	{ "Hide window", "alt-f9" }, { "Maximize window", "alt-f10" }, { "Fullscreen window", "alt-f11" }, { "Window always on top", "alt-f12" }, { "Window operations menu", "alt-space" }, { "Raise window", "alt-pgup" }, { "Lower window", "alt-pgdown" },
	{ "Show desktop", "ctl-alt-d, super-d" }, { "Tile window to the left, right, top, bottom", "super-arrows" }, { "Tile window to a corner", "super-home, pgup, end, pgdown" },
	{ "Workspace 1 to 12", "ctl-f1 to ctl-f12" }, { "Left, right workspace", "ctl-alt-left, ctl-alt-right" }, { "Move window to left, right workspace", "ctl-alt-home, ctl-alt-end" }, { "Move window to workspace 1 to 9", "ctl-alt-1 to ctl-alt-9" },
}
titled.wm = { 560, 500, function(u, y)
	state.tab = state.tab or 1
	y = u:tabs(0, y + 6, u.w, { "Style", "Keyboard", "Focus", "Advanced" }, state.tab, function(i) state.tab = i end) + 14
	if state.tab == 1 then
		u:text(20, y + 8, "The colours are the theme's: see Appearance.", { color = theme.dim })
		y = y + 26
		row(u, y, "Title alignment")
		u:combo(190, y, 200, 28, C["wm.titlealign"], { { "left", "Left" }, { "center", "Center" }, { "right", "Right" } }, set("wm.titlealign"))
		row(u, y + 36, "Title height") slide(u, 190, y + 50, 200, "wm.title", 20, 40, 1, "%d pixels")
		row(u, y + 70, "Border") slide(u, 190, y + 84, 200, "wm.border", 1, 10, 1, "%d pixels")
		y = y + 116
		u:text(24, y, "Button layout", { bold = true })
		u:text(24, y + 22, "Click one to move it to the other side; what is hidden is below.", { color = theme.dim })
		local left, right = C["wm.buttons"]:match("^([^|]*)|?(.*)$")
		u.c:rect(24, y + 40, u.w - 48, 34, { radius = 3, color = theme.title })
		u:text(u.w / 2, y + 57, "Title", { align = "center", bold = true, color = theme.titlefg })
		local icons = { O = "windows", T = "stick", S = "shade", H = "minimize", M = "maximize", C = "close" }
		local function button(k, x, fn, ink) if u:at(x, y + 42, 30, 30, { click = fn }) then u.c:rect(x, y + 42, 30, 30, { radius = 3, color = "ffffff30" }) end xf.icon(u.c, icons[k], x + 8, y + 50, 14, ink) end
		for i = 1, #left do local k = left:sub(i, i) button(k, 26 + (i - 1) * 32, function() xf.save("wm.buttons", left:gsub(k, "") .. "|" .. k .. right) end, theme.titlefg) end
		for i = 1, #right do local k = right:sub(i, i) button(k, u.w - 26 - (#right - i + 1) * 32, function() xf.save("wm.buttons", left .. k .. "|" .. (right:gsub(k, ""))) end, theme.titlefg) end
		y = y + 98
		local x = 24
		for _, k in ipairs{ "O", "T", "S", "H", "M", "C" } do
			local on = C["wm.buttons"]:find(k, 1, true) ~= nil
			x = x + u:check(x, y, buttonnames[k], on, function(v)
				if v then xf.save("wm.buttons", k == "O" and k .. C["wm.buttons"] or left .. "|" .. k .. right) else xf.save("wm.buttons", (C["wm.buttons"]:gsub(k, ""))) end
			end) + 14
		end
	elseif state.tab == 2 then
		state.keys = state.keys or {}
		u:rows(16, y, u.w - 32, u.h - y - 92, state.keys, { n = #shortcuts, row = 26, draw = function(i, x, ry, w, h, on)
			u:text(x + 8, ry + 13, shortcuts[i][1], { width = w * 0.52, color = on and theme.ink or nil }) u:text(x + w * 0.56, ry + 13, shortcuts[i][2], { width = w * 0.42, color = on and theme.ink or theme.dim }) end })
		u:text(18, u.h - 72, "To change these, edit init.lua's keys(). Those that start programs: Keyboard.", { color = theme.dim })
	elseif state.tab == 3 then
		u:frame(16, y, u.w - 32, 82, "Focus model")
		u:radio(32, y + 40, "Click to focus", C["wm.focus"] ~= "follow", function() xf.save("wm.focus", "click") end)
		u:radio(32, y + 64, "Focus follows mouse", C["wm.focus"] == "follow", function() xf.save("wm.focus", "follow") end)
		y = y + 98
		u:frame(16, y, u.w - 32, 90, "Raise on focus")
		u:text(32, y + 44, "Delay before raising")
		slide(u, 200, y + 44, 200, "wm.raise", 0, 2000, 50, "%d ms")
		u:text(32, y + 72, "Where the focus follows the mouse. 0: only a click raises a window.", { color = theme.dim })
	else
		row(u, y, "Double click on a title")
		u:combo(230, y, 200, 28, C["wm.double"], { { "maximize", "Maximize window" }, { "shade", "Shade window" }, { "hide", "Hide window" }, { "nothing", "Nothing" } }, set("wm.double"))
		u:check(24, y + 60, "Wrap workspaces around at the last one", C["wm.wrap"], set("wm.wrap"))
		u:check(24, y + 88, "Tile windows when moving toward the screen edge", C["wm.tilemove"], set("wm.tilemove"))
	end
end }

titled.tweaks = { 520, 430, function(u, y)
	y = y + 14
	u:frame(16, y, u.w - 32, 90, "Cycling")
	u:check(32, y + 42, "Include hidden (i.e. iconified) windows", C["wm.cyclehidden"], set("wm.cyclehidden"))
	u:check(32, y + 68, "Cycle through windows on all workspaces", C["wm.cycleall"], set("wm.cycleall"))
	y = y + 106
	u:frame(16, y, u.w - 32, 72, "Placement")
	u:text(32, y + 46, "By default, place windows")
	u:combo(220, y + 32, 240, 28, C["wm.placement"], { { "smart", "Where there is room" }, { "center", "At the center of the screen" } }, set("wm.placement"))
	y = y + 88
	u:frame(16, y, u.w - 32, 104, "Compositor")
	u:text(32, y + 44, "Opacity of inactive windows") slide(u, 230, y + 44, 170, "wm.opacity", 30, 100, 5, "%d%%")
	u:text(32, y + 76, "Animations") slide(u, 230, y + 76, 170, "wm.anim", 0, 300, 20, "%d ms")
	u:text(32, y + 94, "Both need a GPU.", { size = theme.size - 2, color = theme.dim })
end }

titled.workspaces = { 460, 450, function(u, y)
	y = y + 14
	row(u, y, "Number of workspaces") u:spin(240, y, 130, 28, C["ws.count"], 1, 12, 1, set("ws.count"))
	y = y + 44
	u:text(24, y, "Names", { bold = true })
	state.ws = state.ws or { sel = 1 }
	u:rows(20, y + 14, u.w - 40, 208, state.ws, { n = C["ws.count"], row = 26, draw = function(i, x, ry, w, h, on) u:text(x + 10, ry + 13, i, { color = on and theme.ink or theme.dim }) u:text(x + 40, ry + 13, xf.workspacename(i), { color = on and theme.ink or nil }) end,
		open = function(i) xf.ask{ title = "Change Name", icon = "workspaces", head = "Name of workspace " .. i, entry = xf.workspacename(i), buttons = { { "Cancel" }, { "Apply", function(s)
			local t = {}
			for j = 1, 12 do t[j] = "" end
			local n = 0
			for name in (C["ws.names"] .. ","):gmatch("([^,]*),") do n = n + 1 if n <= 12 then t[n] = name end end
			t[i] = s:gsub(",", " ")
			xf.save("ws.names", (table.concat(t, ","):gsub(",+$", "")))
			a:redraw()
		end, primary = true } } } end })
	u:text(24, y + 238, "Click one twice to give it another name.", { color = theme.dim })
end }

-- ---- devices ----

titled.display = { 540, 430, function(u, y)
	local outs = xf.outputs()
	state.out = min(state.out or 1, #outs)
	y = y + 12
	-- where they are, small
	local X0, Y0, X1, Y1 = 1e9, 1e9, -1e9, -1e9
	for _, o in ipairs(outs) do X0, Y0, X1, Y1 = min(X0, o.x0), min(Y0, o.y0), max(X1, o.x1), max(Y1, o.y1) end
	u.c:rect(16, y, u.w - 32, 160, { radius = 3, color = "3b4046" })
	local k = min((u.w - 80) / (X1 - X0), 120 / (Y1 - Y0))
	local ox, oy = u.w / 2 - (X1 - X0) * k / 2, y + 80 - (Y1 - Y0) * k / 2
	for i, o in ipairs(outs) do
		local x, oy2, w, h = ox + (o.x0 - X0) * k, oy + (o.y0 - Y0) * k, (o.x1 - o.x0) * k, (o.y1 - o.y0) * k
		u:at(x, oy2, w, h, { click = function() state.out = i end })
		u.c:rect(x + 1, oy2 + 1, w - 2, h - 2, { radius = 3, color = i == state.out and theme.accent or "6b737b" })
		u:text(x + w / 2, oy2 + h / 2, o.name, { align = "center", bold = true, color = "ffffff", width = w - 8 })
	end
	y = y + 176
	local o = outs[state.out]
	if not o then return end
	u:text(24, y + 8, o.name, { bold = true })
	row(u, y + 22, "Resolution") u:text(200, y + 36, ("%d x %d"):format(o.x1 - o.x0, o.y1 - o.y0))
	row(u, y + 48, "Position") u:text(200, y + 62, ("%d, %d"):format(o.x0, o.y0))
	row(u, y + 78, "Scale")
	u:combo(200, y + 78, 150, 28, o.scale, { { 0.75, "0.75x" }, { 1, "1x" }, { 1.25, "1.25x" }, { 1.5, "1.5x" }, { 1.75, "1.75x" }, { 2, "2x" }, { 3, "3x" } }, function(v)
		local t = {}
		for _, q in ipairs(xf.outputs()) do t[#t + 1] = q.name .. " " .. (q.name == o.name and v or q.scale) end
		xf.save("display.scale", table.concat(t, " "))
	end)
	u:text(24, y + 128, "p9wm chooses the mode. Places: wm.arrange in init.lua.", { color = theme.dim })
end }

titled.mouse = { 500, 430, function(u, y)
	state.tab = state.tab or 1
	y = u:tabs(0, y + 6, u.w, { "Mouse", "Touchpad" }, state.tab, function(i) state.tab = i end) + 18
	local k = state.tab == 1 and "mouse." or "touchpad."
	u:text(24, y, "Pointer speed") slide(u, 190, y, 210, k .. "speed", -1, 1, 0.1, "%.1f")
	u:text(24, y + 36, "Scrolling speed") slide(u, 190, y + 36, 210, k .. "scroll", 0.1, 5, 0.1, "%.1f")
	u:check(24, y + 74, "Reverse scroll direction", C[k .. "natural"], set(k .. "natural"))
	if state.tab == 2 then u:check(24, y + 102, "Tap touchpad to click", C["touchpad.tap"], set("touchpad.tap")) end
	u:text(24, y + 150, "Three fingers to the left and right: the next workspace, the one before.", { color = theme.dim })
end }

local function commands()
	local t = {}
	for item in C["keys.commands"]:gmatch("[^;]+") do local k, c = item:match("^%s*(%S+)%s+(.-)%s*$") if k then t[#t + 1] = { k, c } end end
	return t
end
local function savecommands(t)
	local l = {}
	for i, q in ipairs(t) do l[i] = q[1] .. " " .. q[2]:gsub(";", " ") end
	xf.save("keys.commands", table.concat(l, ";"))
end
local function askkey(i)
	local t = commands()
	local q = t[i] or { "super-", "" }
	local ke, ce, w = xf.entry(q[1]), xf.entry(q[2]), nil
	local function ok()
		if not ke.text:match("%S") or not ce.text:match("%S") or ke.text:find("%s") then return end
		for j = #t, 1, -1 do if t[j][1] == ke.text and j ~= i then table.remove(t, j) if i and j < i then i = i - 1 end end end
		t[i or #t + 1] = { ke.text, ce.text }
		savecommands(t)
		w:close()
		a:redraw()
	end
	w = xf.app{ title = "Shortcut Command", size = { 460, 190 }, draw = function(u)
		u:text(16, 30, "Command:") u:entry(110, 16, u.w - 126, 28, ce, { enter = ok })
		u:text(16, 68, "Shortcut:") u:entry(110, 54, u.w - 126, 28, ke, { enter = ok })
		u:text(110, 98, "such as super-b, ctl-alt-m, alt-f2, super-shift-return", { size = theme.size - 2, color = theme.dim })
		u:text(110, 114, "Ours by name: thunar, appfinder, terminal, menu, lock...", { size = theme.size - 2, color = theme.dim })
		u:button(u.w - 204, u.h - 40, 94, 28, "Cancel", function() w:close() end) u:button(u.w - 104, u.h - 40, 92, 28, "OK", ok, { primary = true })
	end, escape = function() w:close() end }
end
titled.keyboard = { 560, 500, function(u, y)
	state.cmds = state.cmds or {}
	local t = commands()
	u:rows(16, y + 14, u.w - 32, u.h - y - 114, state.cmds, { n = #t, row = 26, draw = function(i, x, ry, w, h, on)
		u:text(x + 8, ry + 13, t[i][2], { width = w * 0.58, color = on and theme.ink or nil }) u:text(x + w * 0.62, ry + 13, t[i][1], { width = w * 0.36, color = on and theme.ink or theme.dim }) end, open = askkey })
	local by, i = u.h - 88, state.cmds.sel
	u:button(16, by, 90, 28, "Add", function() askkey() end, { icon = "plus" }) u:button(112, by, 90, 28, "Edit", function() askkey(i) end, { off = not t[i], icon = "editor" })
	u:button(208, by, 100, 28, "Remove", function() table.remove(t, i) savecommands(t) end, { off = not t[i], icon = "minus" })
	u:button(u.w - 156, by, 140, 28, "Reset to Defaults", function() xf.save("keys.commands", nil) end)
end }

-- ---- the session ----

titled.notifications = { 520, 460, function(u, y)
	y = y + 24
	u:check(24, y, "Do not disturb", C["notify.dnd"], set("notify.dnd"))
	u:text(46, y + 22, "Only urgent ones are shown.", { size = theme.size - 1, color = theme.dim })
	u:button(u.w - 176, y - 14, 156, 28, "Test Notification", function() pcall(wm.write, "notify/send", "Notification Preview\nThis is what notifications will look like") end)
	y = y + 48
	u:text(24, y, "Log", { bold = true })
	local ok, s = pcall(wm.read, "notify/log")
	local l = xf.lines(ok and s or "")
	state.log = state.log or {}
	u:rows(16, y + 14, u.w - 32, u.h - y - 74, state.log, { n = #l, row = 25, draw = function(i, x, ry, w, h, on) u:text(x + 8, ry + 13, l[#l + 1 - i], { width = w - 14, color = on and theme.ink or nil }) end })
	if #l == 0 then u:text(u.w / 2, y + 60, "Empty log", { align = "center", color = theme.dim }) end
end }

titled.power = { 500, 450, function(u, y)
	y = y + 16
	local d = xf.lines(xf.sh("ls -d /sys/class/power_supply/BAT*"))
	local function get(f) return xf.trim(xf.readfile(d[1] .. "/" .. f) or "") end
	u:frame(16, y, u.w - 32, d[1] and 116 or 60, "Battery")
	if d[1] then
		local cap = tonumber(get("capacity")) or 0
		u:progress(32, y + 36, u.w - 64, 18, cap / 100, cap < 15 and theme.urgent or "5fa84c")
		u:text(32, y + 74, cap .. "%, " .. get("status"):lower())
		local full, design = tonumber(get("energy_full")) or tonumber(get("charge_full")), tonumber(get("energy_full_design")) or tonumber(get("charge_full_design"))
		u:text(32, y + 96, xf.trim(get("manufacturer") .. " " .. get("model_name")) .. (full and design and design > 0 and ("  -  health %.0f%%"):format(full / design * 100) or ""), { color = theme.dim })
		y = y + 132
	else u:text(32, y + 40, "There is none.", { color = theme.dim }) y = y + 76 end
	u:frame(16, y, u.w - 32, 136, "Screen and lock")
	u:text(32, y + 44, "Lock when idle for")
	local k = "power.lock"
	local v = held[k] or C[k]
	u:slider(170, y + 44, 200, v / 60, function(n, last)
		held[k] = floor(n * 60 + 0.5)
		if last then local m = held[k] held[k] = nil xf.save(k, m) pcall(wm.write, "session/ctl", "idle " .. m) end
	end)
	u:text(382, y + 44, v == 0 and "Never" or v .. " min")
	u:text(32, y + 80, "Brightness")
	if state.bright == nil then state.bright = tonumber(xf.sh("brightnessctl -m -c backlight info"):match(",(%d+)%%,")) or false end
	if state.bright then
		u:slider(170, y + 80, 200, state.bright / 100, function(n, last) state.bright = max(1, floor(n * 100 + 0.5)) if last then xf.sh("brightnessctl -q -c backlight set " .. state.bright .. "%") end end)
		u:text(382, y + 80, state.bright .. "%")
	else u:text(170, y + 80, "no backlight that can be set", { color = theme.dim }) end
	u:text(32, y + 112, "It also locks before the machine sleeps.", { color = theme.dim })
end }

titled.session = { 540, 470, function(u, y)
	y = y + 20
	u:check(24, y, "Start programs when the session begins", C["session.autostart"], set("session.autostart"))
	state.auto = state.auto or dofile(xf.dir .. "/autostart.lua")(xf)
	state.autos = state.autos or {}
	local off = ";" .. C["session.off"] .. ";"
	u:rows(16, y + 20, u.w - 32, u.h - y - 118, state.autos, { n = #state.auto, row = 40, draw = function(i, x, ry, w, h, on)
		local q, ink = state.auto[i], on and theme.ink or nil
		local runs = q.on and not off:find(";" .. q.id .. ";", 1, true)
		u.c:rect(x + 10, ry + 12, 15, 15, { radius = 2, color = runs and theme.accent or theme.base }) u.c:rect(x + 10, ry + 12, 15, 15, { radius = 2, color = ink or theme.border, border = 1 })
		if runs then xf.icon(u.c, "check", x + 11, ry + 13, 13, theme.ink) end
		u:text(x + 36, ry + 13, q.name .. (q.on and "" or " (not for this desktop)"), { width = w - 44, color = ink or not q.on and theme.dim or nil }) u:text(x + 36, ry + 29, q.comment ~= "" and q.comment or q.exec, { size = theme.size - 2, width = w - 44, color = ink or theme.dim })
	end, pick = function(i, px)
		local q = state.auto[i]
		if not px or px > 50 or not q.on then return end
		if off:find(";" .. q.id .. ";", 1, true) then xf.save("session.off", (C["session.off"]:gsub(q.id:gsub("%p", "%%%0") .. ";?", ""))) else xf.save("session.off", C["session.off"] .. q.id .. ";") end
	end })
	if #state.auto == 0 then u:text(u.w / 2, y + 60, "No programs in the autostart directories", { align = "center", color = theme.dim }) end
	local by, dir = u.h - 86, xf.confdir:gsub("/xf9p$", "/autostart")
	u:button(16, by, 90, 28, "Add", function() xf.run("settings launcher " .. quote(dir)) end, { icon = "plus" })
	local q = state.auto[state.autos.sel]
	u:button(112, by, 100, 28, "Remove", function() xf.ask{ title = "Remove", icon = "warning", head = 'Remove "' .. q.name .. '"?', text = q.file, buttons = { { "Cancel" }, { "Remove", function() os.remove(q.file) state.auto = nil a:redraw() end, primary = true } } } end, { icon = "minus", off = not q or q.file:sub(1, #dir) ~= dir })
	u:button(218, by, 90, 28, "Reload", function() state.auto = nil end)
	u:button(u.w - 124, by, 108, 28, "Log Out...", function() xf.run("logout") end)
end }

titled.defaults = { 500, 380, function(u, y)
	y = y + 18
	local found = state.found
	if not found then
		found = { browser = {}, terminal = {}, files = {}, editor = {} }
		state.found = found
		for _, p in ipairs{ { "browser", "firefox librewolf icecat brave chromium google-chrome epiphany qutebrowser falkon" }, { "terminal", "kitty foot alacritty xterm 9term xfce4-terminal" }, { "files", "thunar pcmanfm nautilus dolphin" }, { "editor", "mousepad gedit emacs gvim kate geany acme" } } do
			for c in p[2]:gmatch("%S+") do if xf.has(c) then table.insert(found[p[1]], c) end end
		end
	end
	for i, q in ipairs{ { "Web Browser", "browser", "web", "The first that is found" }, { "File Manager", "files", "folder-home", "Thunar (XF9P)" }, { "Terminal Emulator", "terminal", "terminal", "The first that is found" }, { "Text Editor", "editor", "editor", "Mousepad (XF9P)" } } do
		local ry = y + (i - 1) * 52
		u:icon(q[3], 24, ry, 28)
		u:text(64, ry + 14, q[1])
		local items = { { "", q[4] } }
		for _, c in ipairs(found[q[2]]) do items[#items + 1] = { c, c } end
		local now = C["app." .. q[2]]
		if now ~= "" then local there for _, it in ipairs(items) do there = there or it[1] == now end if not there then items[#items + 1] = { now, now } end end
		items[#items + 1] = { "\1", "Other..." }
		u:combo(210, ry, 260, 28, now, items, function(v)
			if v == "\1" then return xf.ask{ title = q[1], icon = q[3], head = "Command:", entry = now, buttons = { { "Cancel" }, { "OK", function(s) xf.save("app." .. q[2], s) a:redraw() end, primary = true } } } end
			xf.save("app." .. q[2], v)
		end)
	end
end }

titled.editor = { 620, 520, function(u, y)
	state.filter = state.filter or xf.entry()
	state.props = state.props or {}
	u:entry(16, y + 12, u.w - 32, 28, state.filter, { icon = "find", hint = "Search for a property" })
	local t = {}
	for k in pairs(xf.defaults) do if k ~= "pages" and k:lower():find(state.filter.text:lower(), 1, true) then t[#t + 1] = k end end
	table.sort(t)
	local function edit(i)
		local k = t[i]
		if type(xf.defaults[k]) == "boolean" then return xf.save(k, not C[k]) end
		xf.ask{ title = "Edit Property", icon = "registry", head = k, text = "By default: " .. tostring(xf.defaults[k]), entry = tostring(C[k]), buttons = { { "Cancel" }, { "Save", function(s)
			if type(xf.defaults[k]) == "number" and not tonumber(s) then return xf.error("Failed to save it", k .. " is a number.") end
			xf.save(k, s) a:redraw() end, primary = true } } }
	end
	local w = u.w - 32
	u:text(24, y + 56, "Property", { bold = true }) u:text(16 + w * 0.36, y + 56, "Type", { bold = true }) u:text(16 + w * 0.48, y + 56, "Value", { bold = true })
	u:rows(16, y + 70, w, u.h - y - 164, state.props, { n = #t, row = 24, draw = function(i, x, ry, rw, h, on)
		local k, ink = t[i], on and theme.ink or nil
		u:text(x + 8, ry + 12, k, { width = w * 0.34, bold = xf.own[k] ~= nil, color = ink }) u:text(x + w * 0.36, ry + 12, type(xf.defaults[k]) == "boolean" and "Boolean" or type(xf.defaults[k]) == "number" and "Number" or "String", { color = ink or theme.dim })
		u:text(x + w * 0.48, ry + 12, tostring(C[k]), { width = w * 0.48, color = ink })
	end, open = edit })
	local i = state.props.sel
	u:button(16, u.h - 84, 90, 28, "Edit", function() edit(i) end, { off = not t[i], icon = "editor" })
	u:button(112, u.h - 84, 100, 28, "Reset", function() xf.save(t[i], nil) end, { off = not t[i] or xf.own[t[i]] == nil, icon = "restart" })
	u:text(224, u.h - 70, "In bold: those you changed (~/.config/xf9p/rc)", { color = theme.dim, width = u.w - 240 })
end }

titled.about = { 500, 420, function(u, y)
	u:icon("xfce", u.w / 2 - 44, y + 14, 88, theme.accent)
	u:text(u.w / 2, y + 122, "XF9P", { align = "center", bold = true, size = theme.size + 10 })
	u:text(u.w / 2, y + 146, "Xfce " .. xf.version .. " as files and Lua, on p9wm", { align = "center", color = theme.dim })
	if not state.about then
		local os1 = (xf.readfile("/etc/os-release") or xf.readfile("/run/current-system/profile/etc/os-release") or ""):match('PRETTY_NAME="?([^"\n]*)') or xf.trim(xf.sh("uname -o"))
		local cpu = (xf.readfile("/proc/cpuinfo") or ""):match("model name%s*:%s*([^\n]*)") or xf.trim(xf.sh("uname -m"))
		local mem = (xf.readfile("/proc/meminfo") or ""):match("MemTotal:%s+(%d+)")
		state.about = { { "Device", xf.trim(xf.readfile("/sys/class/dmi/id/product_name") or xf.sh("uname -n")) }, { "OS", os1 }, { "Kernel", xf.trim(xf.sh("uname -sr")) }, { "CPU", cpu }, { "Memory", xf.bytes((tonumber(mem) or 0) * 1024) } }
	end
	for i, q in ipairs(state.about) do u:text(150, y + 162 + i * 22, q[1] .. ":", { align = "right", bold = true }) u:text(162, y + 162 + i * 22, q[2], { width = u.w - 180 }) end
	u:text(u.w / 2, y + 300, "The looks and the names follow Xfce's; none of its code or pictures is here.", { align = "center", size = theme.size - 2, color = theme.dim })
end }

-- ---- a new launcher ----

if page == "launcher" then
	local dir, w = arg[2] or xf.home .. "/Desktop", nil
	local n, c, k, term = xf.entry(), xf.entry(), xf.entry(), false
	local function ok()
		if n.text == "" or c.text == "" then return end
		local f = dir .. "/" .. n.text:gsub("[^%w%-_]", "-") .. ".desktop"
		if xf.exists(f) then return xf.error("Failed to create it", "There is already one of that name.") end
		os.execute("mkdir -p " .. quote(dir))
		local good, e = xf.writefile(f, ("[Desktop Entry]\nVersion=1.0\nType=Application\nName=%s\nComment=%s\nExec=%s\nTerminal=%s\n"):format(n.text, k.text, c.text, tostring(term)))
		if not good then return xf.error("Failed to create it", tostring(e)) end
		xf.tell("xf9p desktop")
		w:close()
	end
	w = xf.app{ title = "Create Launcher", size = { 440, 232 }, draw = function(u)
		for i, q in ipairs{ { "Name:", n }, { "Comment:", k }, { "Command:", c } } do u:text(100, 8 + i * 36, q[1], { align = "right" }) u:entry(112, i * 36 - 6, u.w - 128, 28, q[2], { enter = ok }) end
		u:check(112, 158, "Run in terminal", term, function(v) term = v end)
		u:button(u.w - 204, u.h - 40, 94, 28, "Cancel", function() w:close() end) u:button(u.w - 104, u.h - 40, 92, 28, "Create", ok, { primary = true, off = n.text == "" or c.text == "" })
	end, escape = function() w:close() end }
	return
end

-- ---- the manager ----

local groups = { { "Personal", { "appearance", "desktop", "panel", "wm", "tweaks", "workspaces", "notifications" } }, { "Hardware", { "display", "keyboard", "mouse", "power" } }, { "System", { "defaults", "session", "editor", "about" } } }
local filter = xf.entry()
if page and not titled[page] then io.stderr:write("settings.lua: no page ", page, "\n") page = nil end

local function manager(u)
	u:entry(12, 12, u.w - 24, 30, filter, { icon = "find", hint = "Search", enter = function()
		for _, p in ipairs(xf.defaults.pages) do if (p[2] .. " " .. p[4]):lower():find(filter.text:lower(), 1, true) then return xf.run("settings " .. p[1]) end end end })
	local y = 54
	for _, g in ipairs(groups) do
		local l = {}
		for _, n in ipairs(g[2]) do if (byname[n][2] .. " " .. byname[n][4]):lower():find(filter.text:lower(), 1, true) then l[#l + 1] = byname[n] end end
		if #l > 0 then
			u:text(16, y + 8, g[1], { bold = true })
			y = y + 22
			local cols = max(1, floor((u.w - 20) / 112))
			for i, p in ipairs(l) do
				local x, py = 10 + ((i - 1) % cols) * 112, y + floor((i - 1) / cols) * 88
				if u:at(x, py, 108, 84, { click = function() xf.run("settings " .. p[1]) end }) then u.c:rect(x, py, 108, 84, { radius = 4, color = theme.hover }) end
				xf.icon(u.c, p[3], x + 36, py + 8, 36)
				local s = p[2]
				if textwidth(s, { size = theme.size - 1 }) > 102 then
					local one, two = s:match("^(.*) (%S+)$")
					if one then u:text(x + 54, py + 56, one, { size = theme.size - 1, align = "center", width = 106 }) s = two u:text(x + 54, py + 71, s, { size = theme.size - 1, align = "center", width = 106 }) s = nil end
				end
				if s then u:text(x + 54, py + 58, s, { size = theme.size - 1, align = "center", width = 106 }) end
			end
			y = y + math.ceil(#l / cols) * 88 + 8
		end
	end
	u:button(u.w - 104, u.h - 38, 92, 28, "Close", function() a:close() end)
end

local t = titled[page]
a = xf.app{ title = page and byname[page][2] or "Settings", size = page and { t[1], t[2] } or { 700, 580 }, escape = function() a:close() end, closed = function() quit() end, draw = function(u)
	if not page then return manager(u) end
	local y = u:head(byname[page][3], byname[page][2], byname[page][4])
	t[3](u, y)
	u:button(12, u.h - 40, 126, 28, "All Settings", function() xf.run("settings") quit() end, { icon = "settings" })
	u:button(u.w - 104, u.h - 40, 92, 28, "Close", function() a:close() end, { primary = true })
end }
xf.listen(function(what, rest)
	if what == "config" or what == "event" and (rest:sub(1, 7) == "output " or rest:sub(1, 6) == "scale ") then a:redraw()
	elseif what == "desktop" and page == "session" then state.auto = nil a:redraw() end
end)
if page == "power" or page == "notifications" then every(5000, function() a:redraw() end) end
