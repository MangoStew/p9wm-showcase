-- What xfwm4 draws, for init.lua, which decides: the windows' title bars, their menus,
-- the list of windows while you press alt-tab, and the name of a workspace.
-- A title bar is a panel that p9wm keeps in its window, in the room init.lua made for it.
-- A shaded window is hidden, as p9wm has none so low: a strip is there instead.
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local bars, strips = {}, {}	-- a window's number -> the panel, with .of, that number
local byid = {}	-- what init.lua says of each window

local function key(p)	-- what a title bar shows, as words
	local w = byid[p.of]
	if not w then return "" end
	return table.concat({ w.label, tostring(xf.state.active == p.of), tostring(w.max), tostring(w.shade), tostring(w.stick) }, "\1")
end

local function draw(p, c)
	local w, conf = byid[p.of], xf.conf
	local h = p.h
	local on = w and xf.state.active == p.of
	local ink = on and theme.titlefg or theme.titleofffg
	c:rect(0, 0, p.w, p.h, { color = theme.title })	-- as the frame is
	c:rect(0, 0, p.w, h, { color = on and theme.title or theme.titleoff })
	if on then c:line(0, 0.5, p.w, 0.5, { color = "ffffff28" }) end
	c:click(0, 0, p.w, h, "bar")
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

local lastid, lastat = nil, 0
local function setup(p, id)
	p.of = id
	function p.draw(c) p.was = key(p) draw(p, c) end
	function p.enter() p:redraw() end
	function p.leave() p:redraw() end
	function p.press(name, x, y)
		p.held, p.px, p.py, p.gone = name, x, y, nil
		p:redraw()
	end
	function p.release()
		p.held = nil
		if p.strip and p.gone then xf.act(("place %d %d %d"):format(id, p.at[1], p.at[2])) end
		p:redraw()
	end
	function p.drag(name, x, y, b)
		local w = byid[id]
		if name ~= "bar" or b ~= 1 or not w then return end
		if not p.gone and math.abs(x - p.px) + math.abs(y - p.py) < 4 then return end
		if not p.strip then
			if p.gone or w.full then return end
			p.gone = true
			local out, px = xf.where(p)
			xf.act(("lift %d %d"):format(id, math.floor(out.x0 + (px + x) * out.scale)))
			return p:movewindow()
		end
		p.gone = true
		local sx, sy = wm.read("pointer"):match("%S+ %S+ %S+ (%S+) (%S+)")
		local o = p.out
		sx, sy = (tonumber(sx) - o.x0) / o.scale - p.px, (tonumber(sy) - o.y0) / o.scale - p.py
		sx, sy = math.floor(math.max(40 - p.w, math.min(o.w - 40, sx))), math.floor(math.max(0, math.min(o.h - p.h, sy)))
		p.at = { math.floor(o.x0 + sx * o.scale), math.floor(o.y0 + sy * o.scale) }
		p:set{ margin = { sy, 0, 0, sx } }
	end
	function p.click(name, x, y, b)
		local out, px, py = xf.where(p)
		if p.gone then return end
		if p.strip and xf.state.active ~= id then xf.act("activate " .. id) end
		if b == 3 then return winmenu(id, out.x0 + (px + x) * out.scale, out.y0 + (py + y) * out.scale) end
		if b == 2 then return xf.act("lower " .. id) end
		if b ~= 1 then return end
		if name == "bar" then
			local now = os.clock()
			local twice = lastid == id and now - lastat < 0.4
			lastid, lastat = not twice and id or nil, now
			local does = ({ maximize = "max ", shade = "shade ", hide = "min " })[xf.conf["wm.double"]]
			if twice and does then xf.act(does .. id) end
			return
		end
		local k = name:match("^b(%u)$")
		local what = ({ T = "stick ", S = "shade ", H = "min ", M = "max ", C = "close " })[k]
		if what then xf.act(what .. id)
		elseif k == "O" then winmenu(id, out.x0 + px * out.scale, out.y0 + (py + p.h) * out.scale) end
	end
	function p.wheel(_, way)	-- up: roll it up
		local w = byid[id]
		if w and (way == "up") == not w.shade then xf.act("shade " .. id) end
	end
end

local function bar(id)
	local ok, p = pcall(panel, { window = id, size = { 0, xf.conf["wm.title"] } })
	if not ok then return end	-- the window has gone
	bars[id] = p
	setup(p, id)
	function p.closed() if bars[id] == p then bars[id] = nil end end
end

local function strip(w)
	local x, y = (w.x + w.x1) / 2, w.y
	local out = xf.outputs()[1]
	for _, o in ipairs(xf.outputs()) do if x >= o.x0 and x < o.x1 and y >= o.y0 and y < o.y1 then out = o end end
	local mx, my = math.floor((w.x - out.x0) / out.scale), math.max(0, math.floor((w.y - out.y0) / out.scale))
	local p = panel{ size = { math.floor((w.x1 - w.x) / out.scale), xf.conf["wm.title"] }, anchor = "top left", margin = { my, 0, 0, mx }, layer = "top", reserve = -1, output = out.name }
	p.strip, p.out, p.at = true, out, { w.x, w.y }
	strips[w.id] = p
	setup(p, w.id)
	function p.closed() if strips[w.id] == p then strips[w.id] = nil end end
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
	for _, w in ipairs(xf.state.windows) do
		if not bars[w.id] then bar(w.id) end
		local rolled = w.shade and not w.min and (w.stick or w.ws == xf.state.ws)
		if rolled and not strips[w.id] then strip(w) elseif not rolled and strips[w.id] then strips[w.id]:close() end
	end
	for id, p in pairs(strips) do if not byid[id] then p:close() end end
	for _, l in ipairs{ bars, strips } do for _, p in pairs(l) do if key(p) ~= p.was then p:redraw() end end end
end

xf.listen(function(what, rest)
	if what == "winmenu" then
		local id, x, y = rest:match("^(%d+) (%-?%d+) (%-?%d+)")
		winmenu(tonumber(id), tonumber(x), tonumber(y))
	elseif what == "tab" then
		local at, ids = rest:match("^(%d+) (.*)$")
		local t = {}
		for id in ids:gmatch("%d+") do t[#t + 1] = id end
		showtab(tonumber(at), t)
	elseif what == "workspace" then shownname(tonumber(rest))
	elseif what == "config" then
		for _, p in pairs(strips) do p:close() end
		for _, p in pairs(bars) do p:set{ size = { 0, xf.conf["wm.title"] } } p:redraw() end
		state()
	elseif what == "quit" then quit()
	elseif what == "event" and rest:sub(1, 7) == "status " then state() end
end)
state()
