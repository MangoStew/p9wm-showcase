-- What xfwm4 draws, for init.lua, which decides: the windows' title bars, their menus,
-- the list of windows while you press alt-tab, and the name of a workspace.
-- A title bar is a window of ours under each window; init.lua keeps it there.
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local bars = {}	-- our window's number -> the panel, with .of, the window it is for
local byid = {}	-- what init.lua says of each window

local function key(p)	-- what a title bar shows, as words
	local w = byid[p.of]
	if not w then return "" end
	return table.concat({ w.label, tostring(xf.state.active == p.of), tostring(w.max), tostring(w.shade), tostring(w.stick) }, "\1")
end

local function draw(p, c)
	local w, conf = byid[p.of], xf.conf
	local h = w and w.shade and p.h or conf["wm.title"]
	local on = w and xf.state.active == p.of
	local ink = on and theme.titlefg or theme.titleofffg
	c:rect(0, 0, p.w, p.h, { color = theme.title })	-- as the frame is
	c:rect(0, 0, p.w, h, { color = on and theme.title or theme.titleoff })
	if on then c:line(0, 0.5, p.w, 0.5, { color = "ffffff28" }) end
	if not w then return end
	local cell = conf["wm.title"]
	local left, right = conf["wm.buttons"]:match("^([^|]*)|?(.*)$")
	local function button(k, x)
		local name = "b" .. k
		if p.held == name and p.over == name then c:rect(x + 1, 1, cell - 2, h - 2, { radius = 3, color = "00000040" })
		elseif p.over == name then c:rect(x + 1, 1, cell - 2, h - 2, { radius = 3, color = k == "C" and "d9534fc0" or "ffffff28" }) end
		if k == "O" then
			xf.icon(c, xf.windowicon(w.label), x + cell / 2 - 8, h / 2 - 8, 16)
		else
			local icon = ({ T = w.stick and "stick" or "unstick", S = w.shade and "unshade" or "shade", H = "minimize", M = w.max and "restore" or "maximize", C = "close" })[k]
			if icon then xf.icon(c, icon, x + cell / 2 - 7, h / 2 - 7, 14, ink) end
		end
		c:click(x, 0, cell, h, name)
	end
	for i = 1, #left do button(left:sub(i, i), (i - 1) * cell) end
	for i = 1, #right do button(right:sub(i, i), p.w - (#right - i + 1) * cell) end
	local x0, x1 = #left * cell + 6, p.w - #right * cell - 6
	local label = w.label ~= "" and w.label or "Untitled window"
	local tw = math.min(textwidth(label, { size = theme.size, font = theme.bold }), x1 - x0)
	local x = x0
	if conf["wm.titlealign"] == "center" then x = math.max(x0, math.min(x1 - tw, (p.w - tw) / 2)) elseif conf["wm.titlealign"] == "right" then x = x1 - tw end
	if x1 > x0 + 10 then c:text(x, h / 2, label, { size = theme.size, font = theme.bold, color = ink, width = x1 - x + 1 }) end
end

local function winmenu(id, px, py)	-- at a place on the screen, in pixels
	local w = byid[id]
	if not w then return end
	local out = xf.output()
	for _, o in ipairs(xf.outputs()) do
		if px >= o.x0 and px < o.x1 and py >= o.y0 and py < o.y1 then out = o end
	end
	xf.menu{ out = out, x = (px - out.x0) / out.scale, y = (py - out.y0) / out.scale, items = xf.windowmenu(w) }
end

local function frame(id)
	local ok, p = pcall(window, { title = "xf9p-frame", color = false })
	if not ok then return xf.act("frame 0 " .. id) end
	p.of = id
	bars[p.id] = p
	function p.draw(c) p.was = key(p) draw(p, c) end
	function p.press(name) p.held = name p:redraw() end
	function p.release(name, x, y)
		p.held = nil
		p:redraw()
		if p.over ~= name then xf.act("refocus") end	-- let go elsewhere
	end
	function p.click(name)
		local k = name:match("^b(%u)$")
		local what = ({ T = "stick ", S = "shade ", H = "min ", M = "max ", C = "close " })[k]
		xf.act("refocus")
		if what then xf.act(what .. id)
		elseif k == "O" then
			local out, x, y = xf.where(p)
			winmenu(id, out.x0 + x * out.scale, out.y0 + (y + xf.conf["wm.title"]) * out.scale)
		end
	end
	function p.enter() p:redraw() end
	function p.leave() p:redraw() end
	function p.key() xf.act("refocus") end
	function p.closed() bars[p.id] = nil end
	xf.act("frame " .. p.id .. " " .. id)
end

-- ---- alt-tab ----

local tab, tabwait, tabids, tabat
local function endtab(id)
	if tabwait then cancel(tabwait) tabwait = nil end
	if tab then local t = tab tab = nil t:close() end
	if tabids then
		tabids = nil
		xf.act("tabbed" .. (id and " " .. id or ""))
	end
end

local function showtab(at, ids)
	tabids, tabat = ids, at
	if tabwait then cancel(tabwait) end
	tabwait = after(900, function() tabwait = nil endtab() end)
	if tab then return tab:redraw() end
	local cell = 104
	local out = xf.output()
	local cols = math.min(#ids, math.max(1, math.floor((out.w - 60) / cell)))
	local rows = math.ceil(#ids / cols)
	local w, h = math.max(cols * cell, 300) + 24, rows * cell + 52
	-- it has the keyboard, but for the keys that init.lua has bound: tab again gets there
	tab = panel{ size = { w, h }, output = out.name, reserve = -1, keyboard = true }
	function tab.draw(c)
		if not tabids then return end
		c:rect(0, 0, w, h, { radius = 6, color = theme.panel .. "f0" })
		c:rect(0, 0, w, h, { radius = 6, color = theme.border .. "60", border = 1 })
		local x0 = (w - cols * cell) / 2
		for i, id in ipairs(tabids) do
			local b = byid[tonumber(id)]
			if b then
				local x, y = x0 + ((i - 1) % cols) * cell, 12 + math.floor((i - 1) / cols) * cell
				if i == tabat then c:rect(x + 2, y, cell - 4, cell - 4, { radius = 4, color = theme.accent }) end
				xf.icon(c, xf.windowicon(b.label), x + cell / 2 - 24, y + 14, 48)
				c:text(x + cell / 2, y + 80, b.label, { size = theme.size - 2, align = "center", width = cell - 14, color = i == tabat and theme.ink or theme.panelfg })
				if b.min then c:text(x + cell - 12, y + 12, "–", { size = 14, color = theme.panelfg, align = "right" }) end
				c:click(x, y, cell, cell, "w" .. i)
			end
		end
		local b = byid[tonumber(tabids[tabat])]
		if b then c:text(w / 2, h - 20, b.label, { size = theme.size, font = theme.bold, align = "center", color = theme.panelfg, width = w - 30 }) end
	end
	function tab.key(k)
		if k == "escape" then endtab(xf.state.active) return end
		if k == "right" or k == "left" then showtab((tabat - 1 + (k == "right" and 1 or -1)) % #tabids + 1, tabids) return end
		endtab(tabids[tabat])
	end
	function tab.click(name) local i = tonumber(name:match("^w(%d+)$")) if i and tabids then endtab(tabids[i]) end end
	function tab.away() endtab() end
	function tab.closed() tab = nil end
end

-- ---- a workspace's name, for a moment ----

local name, namewait
local function shownname(n)
	if namewait then cancel(namewait) end
	namewait = after(700, function() namewait = nil if name then name:close() end end)
	local s = xf.workspacename(n)
	if name then name.s = s return name:redraw() end
	name = panel{ size = { 260, 60 }, output = xf.output().name, input = "none" }
	name.s = s
	function name.draw(c)
		c:rect(0, 0, 260, 60, { radius = 6, color = theme.panel .. "e0" })
		c:text(130, 30, name.s, { size = theme.size + 7, align = "center", color = theme.panelfg, width = 240 })
	end
	function name.closed() name = nil end
end

local function state()
	if not xf.readstate() then return end
	byid = {}
	for _, w in ipairs(xf.state.windows) do byid[w.id] = w end
	for _, p in pairs(bars) do if key(p) ~= p.was then p:redraw() end end
end

xf.listen(function(what, rest)
	if what == "frame" then
		local id = tonumber(rest)
		for _, p in pairs(bars) do if p.of == id then return end end
		if id then frame(id) end
	elseif what == "unframe" then
		local p = bars[tonumber(rest)]
		if p then p:close() end
	elseif what == "winmenu" then
		local id, x, y = rest:match("^(%d+) (%-?%d+) (%-?%d+)")
		winmenu(tonumber(id), tonumber(x), tonumber(y))
	elseif what == "tab" then
		local at, ids = rest:match("^(%d+) (.*)$")
		local t = {}
		for id in ids:gmatch("%d+") do t[#t + 1] = id end
		showtab(tonumber(at), t)
	elseif what == "workspace" then shownname(tonumber(rest))
	elseif what == "config" then for _, p in pairs(bars) do p:redraw() end
	elseif what == "quit" then quit()
	elseif what == "event" and rest:sub(1, 7) == "status " then state() end
end)
state()
xf.act("shell")
