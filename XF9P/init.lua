-- XF9P: Xfce's desktop for p9wm, with none of its programs. This is xfwm4: floating
-- windows with title bars, workspaces, and its keys. shell.lua draws the title
-- bars, in the room that wm.title leaves for them, and what shows while you press alt-tab; the panel, the desktop and the rest are
-- scripts beside this one, which it starts.
--	p9wm -init XF9P/init.lua
--
--	alt-tab, alt-shift-tab	next, previous window	alt-f4	close
--	alt-f5	on all workspaces	alt-f6	stick	alt-f7, alt-f8	move, resize (by the mouse)
--	alt-f9	minimize	alt-f10	maximize	alt-f11	fullscreen	alt-f12	always on top
--	alt-space	the window's menu	ctl-alt-d	show the desktop
--	ctl-f1..	workspace	ctl-alt-left, -right	previous, next one
--	ctl-alt-home, -end	take the window there	ctl-alt-1..	send it to that one
--	super-left, -right, -up, -down	half of the screen	super-home, -pgup, -end, -pgdown	a quarter
--	alt-pgup, alt-pgdown	raise, lower
-- alt-button1 moves, alt-button3 resizes, alt-button2 lowers. Those of programs are in the settings
-- (keys.commands in defaults.lua).

local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
if here:sub(1, 1) ~= "/" then
	local f = io.popen("cd '" .. here:gsub("'", "'\\''") .. "' && pwd")
	here = f:read("l") or here
	f:close()
end
local defaults = dofile(here .. "/defaults.lua")
local conf = {}
local quote = function(s) return "'" .. s:gsub("'", "'\\''") .. "'" end

local function getenv(k) local v = os.getenv(k) return v ~= "" and v or nil end
local rc = (getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") or "") .. "/.config") .. "/xf9p/rc"

local function readconf()
	for k, v in pairs(defaults) do conf[k] = v end
	local f = io.open(rc)
	if not f then return end
	for l in f:lines() do
		local k, v = l:match("^([%w%._-]+)=(.*)$")
		local d = k and defaults[k]
		if type(d) == "number" then v = tonumber(v) or d elseif type(d) == "boolean" then v = v == "true" end
		if k then conf[k] = v end
	end
	f:close()
end

-- The colours of the borders, as xf.lua's themes have title and titleoff
local borders = { ["Greybird"] = { "3d434a", "6b7178" }, ["Greybird-dark"] = { "24272a", "3c4044" }, ["Adwaita"] = { "bdb7b1", "d5d0cc" }, ["Rio"] = { "55aaaa", "9eeeee" } }

local win = {}	-- id -> { ws, label, min, max, tile, shade, stick, above, below, full, new, back = its place before max, start = before it was dragged }
local recent = {}	-- ids, the last used first
local ws, sel = 1, nil
local cycling	-- while alt-tab goes on: { ids, at }
local moving	-- a drag of ours goes on, so geometry that comes is from that
local started

local function scaleat(x, y)
	local k = {}
	for n, v in (wm.req("scale") or ""):gmatch("(%S+) (%S+)") do k[n] = tonumber(v) end
	for _, o in ipairs(wm.outputs()) do
		if x >= o.x0 and x < o.x1 and y >= o.y0 and y < o.y1 then return k[o.name] or 1 end
	end
	return 1
end

local function output(w)	-- the monitor with the middle of w, else the pointer's
	local outs, at = wm.outputs(), nil
	for _, o in ipairs(outs) do
		if w then
			local x, y = (w.x0 + w.x1) // 2, (w.y0 + w.y1) // 2
			if x >= o.x0 and x < o.x1 and y >= o.y0 and y < o.y1 then return o end
		end
		if o.current then at = o end
	end
	return at or outs[1]
end

local function border() return conf["wm.border"] end
local function titleheight(x, y) return math.floor(conf["wm.title"] * scaleat(x, y) + 0.5) end

-- Room for its title bar, and a border unless it fills the screen
local function dress(id)
	local t, w = win[id], wm.window(id)
	if not w then return end
	local h = titleheight((w.x0 + w.x1) // 2, (w.y0 + w.y1) // 2)
	if t.head ~= h then t.head = h wm.title(id, h) end
	local b = t.max and 0 or false
	if t.border ~= b then t.border = b wm.look(id, { border = b }) end
end

local function visible(id)
	local t = win[id]
	return t and not t.min and (t.ws == ws or t.stick) and true or false
end

-- ---- what programs are told ----

local function str(s) return '"' .. s:gsub('[%c"\\]', function(c) return ("\\u%04x"):format(c:byte()) end) .. '"' end

local last
local function publish()
	local l = {}
	for _, w in ipairs(wm.windows()) do
		local t = win[w.id]
		if t then
			local f = {}
			for _, k in ipairs{ "min", "max", "shade", "stick", "above", "below", "full" } do if t[k] then f[#f + 1] = ',"' .. k .. '":true' end end
			l[#l + 1] = ('{"id":%d,"n":%d,"ws":%d,"label":%s,"x":%d,"y":%d,"x1":%d,"y1":%d,"back":%s%s}'):format(w.id, t.n, t.ws, str(w.label),
				w.x0, w.y0, w.x1, w.y1, t.back and ("[%d,%d,%d,%d]"):format(t.back.x0, t.back.y0, t.back.x1, t.back.y1) or "null", table.concat(f))
		end
	end
	local s = ('{"ws":%d,"count":%d,"active":%d,"windows":[%s]}'):format(ws, conf["ws.count"], sel or 0, table.concat(l, ","))
	if s ~= last then
		last = s
		wm.status(s)
	end
end

-- ---- where windows are ----

local function put(id, x0, y0, x1, y1)
	win[id].r = { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
	wm.resize(id, x0, y0, x1, y1)
	dress(id)
end

local function layers()	-- those always on top stay there
	for _, w in ipairs(wm.windows()) do
		local t = win[w.id]
		if t and t.above and visible(w.id) then wm.raise(w.id) end
	end
	for _, w in ipairs(wm.windows()) do
		local t = win[w.id]
		if t and t.below then wm.lower(w.id) end
	end
	if sel and win[sel].full and visible(sel) then wm.raise(sel) end
end

local function used(id)
	for i, x in ipairs(recent) do if x == id then table.remove(recent, i) break end end
	table.insert(recent, 1, id)
end

local function focus(id, noraise)
	sel = id
	if not id then
		wm.unfocus()
		return publish()
	end
	if not cycling then used(id) end
	if win[id].shade then wm.unfocus() else wm.focus(id, noraise) end	-- shaded, it is hidden, and shell.lua draws a bar
	if not noraise then layers() end
	publish()
end

-- Show what belongs on the screen; the keyboard goes to id, else to the last used there.
local function arrange(id)
	for _, w in ipairs(wm.windows()) do
		local t, show = win[w.id], nil
		if t then show = visible(w.id) and not t.shade end
		if show ~= nil then
			if show and w.hidden then wm.wctl(w.id, "show") elseif not show and not w.hidden then wm.hide(w.id) end
		end
	end
	if not (id and visible(id)) then
		id = nil
		for _, x in ipairs(recent) do
			if visible(x) and not win[x].below then id = x break end
		end
	end
	focus(id)
end

-- ---- what can be done to a window ----

local function current(id) id = tonumber(id) or sel return win[id] and id or nil end

local function view(n)
	n = math.tointeger(tonumber(n))
	if not n then return end
	if conf["wm.wrap"] then n = (n - 1) % conf["ws.count"] + 1 end
	if n < 1 or n > conf["ws.count"] or n == ws then return end
	ws = n
	arrange()
	wm.tell("xf9p workspace " .. n)
end

local function send(id, n, follow)
	id, n = current(id), math.tointeger(tonumber(n))
	if not id or not n or n < 1 or n > conf["ws.count"] then return end
	win[id].ws = n
	if follow then
		ws = n
		arrange(id)
		wm.tell("xf9p workspace " .. n)
	else arrange(id == sel and nil or sel) end
end

local function activate(id)
	local t = win[id]
	if not t then return end
	t.min, t.desk = false, nil
	if not t.stick then ws = t.ws end
	arrange(id)
end

local function minimize(id)
	if not win[id] then return end
	win[id].min = true
	arrange(id ~= sel and sel or nil)
end

local function showdesktop()
	local some
	for id in pairs(win) do some = some or visible(id) end
	for id, t in pairs(win) do
		if some and visible(id) then t.min, t.desk = true, true
		elseif not some and t.desk then t.min, t.desk = false, nil end
	end
	arrange()
end

local function shade(id, on)
	local t = win[id]
	if not t or t.full or (t.shade or false) == on then return end
	t.shade = on or nil
	arrange(id)
end

-- how: "full", or where it is tiled; nil: as it was
local function fit(id, how)
	local t, w = win[id], wm.window(id)
	if not t or t.full then return end
	if t.shade then shade(id, false) end
	if how and not t.back then t.back = w end
	t.max, t.tile = how == "full" or nil, how ~= "full" and how or nil
	if not how then
		if t.back then
			put(id, t.back.x0, t.back.y0, t.back.x1, t.back.y1)
			t.back = nil
		end
		return publish()
	end
	local u = output(w).use
	if how == "full" then put(id, u.x0, u.y0, u.x1, u.y1)
	else
		local mx, my = (u.x0 + u.x1) // 2, (u.y0 + u.y1) // 2
		local x0, y0, x1, y1 = u.x0, u.y0, u.x1, u.y1
		if how:find("left") then x1 = mx elseif how:find("right") then x0 = mx end
		if how:find("up") then y1 = my elseif how:find("down") then y0 = my end
		put(id, x0, y0, x1, y1)
	end
	publish()
end
local function maximize(id) if win[id] then fit(id, not win[id].max and "full" or nil) end end
local function tile(id, how) if win[id] then fit(id, win[id].tile ~= how and how or nil) end end

-- It is about to go with the pointer, at x: one that is maximized or tiled comes off
local function lift(id, x)
	local t, w = win[id], wm.window(id)
	if sel ~= id then focus(id) end
	t.start = { x0 = w.x0, y0 = w.y0, x1 = w.x1, y1 = w.y1 }
	if t.max or t.tile then
		local r = t.back or w
		local bw, bh = r.x1 - r.x0, r.y1 - r.y0
		t.max, t.tile, t.back, t.start = nil, nil, nil, r
		x = math.floor((x or (w.x0 + w.x1) // 2) - bw / 2)
		put(id, x, w.y0, x + bw, w.y0 + bh)
		publish()
	end
	moving = id
end

local function drag(id, gesture, b)
	local t = win[id]
	if not t or t.full or t.shade then return end
	if (t.max or t.tile) and gesture ~= wm.move then return end
	lift(id, b and b.x)
	if not gesture(id) then moving = nil end
end

-- Where a window let go with the pointer there is tiled: at the screen's edges, not between monitors
local function edgeat(x, y)
	local function out(px, py) for _, o in ipairs(wm.outputs()) do if px >= o.x0 and px < o.x1 and py >= o.y0 and py < o.y1 then return o end end end
	local o = out(x, y)
	if not o then return end
	local h = o.y1 - o.y0
	local up, down = y < o.y0 + h // 5, y >= o.y1 - h // 5
	if x <= o.x0 + 1 and not out(o.x0 - 1, y) then return up and "upleft" or down and "downleft" or "left" end
	if x >= o.x1 - 2 and not out(o.x1, y) then return up and "upright" or down and "downright" or "right" end
	if y < math.max(o.use.y0, o.y0 + 2) and not out(x, o.y0 - 1) then return "full" end
end

wm.on("dragend", function(id, how, x, y)
	local t = win[id]
	moving = nil
	if not t then return end
	local start = t.start
	t.start = nil
	local to = how == "move" and conf["wm.tilemove"] and edgeat(tonumber(x), tonumber(y))
	if to then
		t.back = start
		return fit(id, to)
	end
	local w = wm.window(id)
	local u = output(w).use
	t.r = { x0 = w.x0, y0 = w.y0, x1 = w.x1, y1 = w.y1 }
	if w.y0 < u.y0 then put(id, w.x0, u.y0, w.x1, u.y0 + w.y1 - w.y0) else dress(id) end
	publish()
end)

-- ---- windows come and go ----

-- A place for a window w by h: where it covers least of the others, or the middle.
local function findplace(id, w, h)
	local o = output()
	local u = o.use
	w, h = math.min(w, u.x1 - u.x0), math.min(h, u.y1 - u.y0)
	local cx, cy = u.x0 + (u.x1 - u.x0 - w) // 2, u.y0 + (u.y1 - u.y0 - h) // 2
	local others = {}
	for _, q in ipairs(wm.windows()) do
		if win[q.id] and q.id ~= id and visible(q.id) and not win[q.id].max then others[#others + 1] = q end
	end
	local dialog = w < (u.x1 - u.x0) * 0.45 and h < (u.y1 - u.y0) * 0.45	-- as small as that: in the middle, as Xfce does
	if #others == 0 or dialog or conf["wm.placement"] == "center" then return cx, cy, cx + w, cy + h end
	local best, bx, by
	local xs, ys = { cx, u.x0, u.x1 - w }, { cy, u.y0, u.y1 - h }
	for _, q in ipairs(others) do
		xs[#xs + 1], xs[#xs + 2] = q.x1, q.x0 - w
		ys[#ys + 1], ys[#ys + 2] = q.y1, q.y0 - h
	end
	for _, x in ipairs(xs) do
		for _, y in ipairs(ys) do
			if x >= u.x0 and x + w <= u.x1 and y >= u.y0 and y + h <= u.y1 then
				local over = (math.abs(x - cx) + math.abs(y - cy)) / 100	-- else, near the middle
				for _, q in ipairs(others) do
					local ox = math.min(x + w, q.x1) - math.max(x, q.x0)
					local oy = math.min(y + h, q.y1) - math.max(y, q.y0)
					if ox > 0 and oy > 0 then over = over + ox * oy end
				end
				if not best or over < best then best, bx, by = over, x, y end
			end
		end
	end
	if not best then bx, by = cx, cy end
	-- none exactly over another
	for _ = 1, 8 do
		for _, q in ipairs(others) do
			if q.x0 == bx and q.y0 == by then bx, by = math.min(bx + 24, u.x1 - w), math.min(by + 24, u.y1 - h) end
		end
	end
	return bx, by, bx + w, by + h
end

local count = 0
local function manage(id)
	count = count + 1
	win[id] = { ws = ws, new = true, n = count }
	used(id)
	dress(id)
end

wm.on("new", function(id)
	if win[id] then return end
	manage(id)
	focus(id)
end)

wm.on("close", function(id)
	local t = win[id]
	if not t then return end
	win[id] = nil
	for i, x in ipairs(recent) do if x == id then table.remove(recent, i) break end end
	if sel == id then sel = nil end
	if moving == id then moving = nil end
	arrange(sel)
end)

wm.on("focus", function(id)
	-- by the program itself or through /wm; not ours, which sel knows of
	if id ~= 0 and win[id] and id == wm.current() and id ~= sel and not cycling then
		if visible(id) then focus(id) else activate(id) end
	end
end)

wm.on("label", function(id) if win[id] then publish() end end)

wm.on("full", function(id, on)
	local t = win[id]
	if not t then return end
	t.full = on == 1 or nil
	arrange(id)
end)

wm.on("geom", function(id, x0, y0, x1, y1)
	local t = win[id]
	if not t or t.full then return end
	local r = t.r
	if r and r.x0 == x0 and r.y0 == y0 and r.x1 == x1 and r.y1 == y1 then return end	-- we did that
	if moving == id then
		t.r = { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
		return
	end
	if t.max or t.tile then return fit(id, t.max and "full" or t.tile) end
	if t.new then	-- it chose its size: now it can be placed
		t.new = nil
		put(id, findplace(id, x1 - x0, y1 - y0))
		return publish()
	end
	-- its title stays where it can be had
	local u = output{ x0 = x0, y0 = y0, x1 = x1, y1 = y1 }.use
	if y0 < u.y0 then return put(id, x0, u.y0, x1, y1 + u.y0 - y0) end
	t.r = { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
	dress(id)
	publish()
end)

wm.on("output", function()
	for id, t in pairs(win) do
		if t.max or t.tile then fit(id, t.max and "full" or t.tile) else dress(id) end
	end
	publish()
end)

wm.onplace(function(w, h) return findplace(nil, w, h) end)

-- ---- the mouse ----

-- Presses in a title bar are shell.lua's, which asks: do lift, max, winmenu...
wm.onbutton(function(b)
	moving = nil
	if b.where == "background" then return true end	-- the desktop is a panel
	if not win[b.id] then return false end
	if b.where == "border" then
		drag(b.id, b.buttons == wm.B1 and wm.edge or wm.move, b)
		return true
	end
	-- where the focus follows the pointer it can be current, and under others
	if b.id ~= sel or conf["wm.focus"] == "follow" then focus(b.id) end
	return false	-- the click goes on to the program
end)

local raiser
wm.on("enter", function(id)
	if conf["wm.focus"] ~= "follow" or id == sel or not win[id] or cycling or moving then return end
	focus(id, true)
	wm.cancel(raiser)
	raiser = conf["wm.raise"] > 0 and wm.after(conf["wm.raise"], function() if sel == id then focus(id) end end) or nil
end)

-- ---- alt-tab ----

local function cycle(d)
	if not cycling then
		local ids = {}
		for _, id in ipairs(recent) do
			local t = win[id]
			if (visible(id) or (conf["wm.cyclehidden"] and t.min and t.ws == ws) or conf["wm.cycleall"]) and not t.below then ids[#ids + 1] = id end
		end
		if #ids == 0 then return end
		cycling = { ids = ids, at = 1 }
	end
	cycling.at = (cycling.at - 1 + d) % #cycling.ids + 1
	wm.tell(("xf9p tab %d %s"):format(cycling.at, table.concat(cycling.ids, " ")))
end

-- shell.lua says when: it can see that no more keys come. We can't see alt let go.
local function cycled(id)
	local c = cycling
	cycling = nil
	id = tonumber(id) or c and c.ids[c.at]
	if win[id] then activate(id) end
end

-- ---- what programs ask: do NAME ... ----

local function mine(what, args)
	return "p9ui " .. quote(here .. "/" .. what .. ".lua") .. (args and args ~= "" and " " .. args or "")
end

local function command(s)	-- one of ours by its name, or the shell's
	local name, args = s:match("^(%S+)%s*(.*)$")
	if not name then return end
	if name == "menu" then return wm.tell("xf9p appmenu") end
	if name == "lock" then return wm.lock() end
	if name == "xkill" then return wm.pick(function(id) if id then wm.delete(id) end end) end
	if name == "display" then return wm.spawn(mine("settings", "display")) end
	if name == "terminal" then return wm.spawn((conf["app.terminal"] ~= "" and conf["app.terminal"] or "sh " .. quote(here .. "/terminal.sh")) .. " " .. args) end
	if name == "browser" then return wm.spawn((conf["app.browser"] ~= "" and conf["app.browser"] or "sh " .. quote(here .. "/browser.sh")) .. " " .. args) end
	if name == "thunar" and conf["app.files"] ~= "" then return wm.spawn(conf["app.files"]) end
	for _, n in ipairs{ "appfinder", "thunar", "mousepad", "ristretto", "taskmanager", "screenshooter", "settings", "logout" } do
		if name == n then return wm.spawn(mine(n, args)) end
	end
	wm.spawn(s)
end

local function flip(id, what)
	local t = win[id]
	if not t then return end
	t[what] = not t[what] or nil
	if what == "above" then t.below = nil elseif what == "below" then t.above = nil end
	if what == "below" and t.below then arrange(sel ~= id and sel or nil) else arrange(id) end
end

local keys	-- below
local function look()
	local k = borders[conf.theme] or borders.Greybird
	local o = math.max(20, math.min(100, conf["wm.opacity"])) / 100
	wm.style{ border = border(), active = k[1], inactive = k[2], background = conf["desk.color"], alpha = true, radius = 0, shadow = 0, blur = 0,
		anim = conf["wm.anim"], opacity = { 1, o } }
end

local function configure()
	readconf()
	look()
	if ws > conf["ws.count"] then ws = conf["ws.count"] end
	for _, t in pairs(win) do if t.ws > conf["ws.count"] then t.ws = conf["ws.count"] end end
	wm.input{ mouse = { speed = conf["mouse.speed"], natural = conf["mouse.natural"], scroll = conf["mouse.scroll"] },
		touchpad = { speed = conf["touchpad.speed"], natural = conf["touchpad.natural"], scroll = conf["touchpad.scroll"], tap = conf["touchpad.tap"] } }
	local s = {}
	for n, k in conf["display.scale"]:gmatch("(%S+) (%S+)") do s[n] = tonumber(k) end
	if next(s) then wm.scale(s) end
	keys()
end

local done = {
	view = view, activate = function(id) activate(tonumber(id)) end,
	next = function() view(ws + 1) end, prev = function() view(ws - 1) end,
	close = function(id) id = current(id) if id then wm.delete(id) end end,
	min = function(id) id = current(id) if id then minimize(id) end end,
	minothers = function(id)
		id = current(id)
		for x, t in pairs(win) do if x ~= id and visible(x) then t.min = true end end
		arrange(id)
	end,
	max = function(id) id = current(id) if id then maximize(id) end end,
	full = function(id) id = current(id) if id then wm.full(id) end end,
	shade = function(id) id = current(id) if id then shade(id, not win[id].shade) end end,
	stick = function(id) id = current(id) if id then flip(id, "stick") end end,
	status = function() publish() end,	-- while a window is dragged nobody is told
	layer = function(rest) local id, what = rest:match("^(%d+) (%a+)$") if what == "above" or what == "below" then flip(tonumber(id), what) end end,
	tile = function(rest) local id, how = rest:match("^(%d+) (%a+)$") if id then tile(tonumber(id), how) end end,
	send = function(rest) local id, n = rest:match("^(%d+) (%d+)$") send(id, n) end,
	lift = function(rest) local id, x = rest:match("^(%d+) (%-?%d+)$") if win[tonumber(id)] then lift(tonumber(id), tonumber(x)) end end,	-- shell.lua drags it by its title
	lower = function(id) id = current(id) if id then wm.lower(id) publish() end end,
	place = function(rest)	-- a shaded one
		local id, x, y = rest:match("^(%d+) (%-?%d+) (%-?%d+)$")
		id, x, y = tonumber(id), tonumber(x), tonumber(y)
		local w = win[id] and wm.window(id)
		if w then win[id].max, win[id].tile = nil, nil put(id, x, y, x + w.x1 - w.x0, y + w.y1 - w.y0) publish() end
	end,
	desktop = showdesktop, tabbed = cycled,
	run = command, config = function() configure() wm.tell("xf9p config") for id in pairs(win) do
		if win[id].max or win[id].tile then fit(id, win[id].max and "full" or win[id].tile) else dress(id) end end arrange(sel) last = nil publish() end,
	tell = function(s) wm.tell(s) end,
	reload = wm.reload, quit = wm.quit,
	-- p9session's: ours are in our settings
	settings = function() end, wallpaper = function() end,
}

wm.on("do", function(text)
	local name, rest = text:match("^(%S+)%s*(.-)%s*$")
	local fn = done[name]
	if not fn then return wm.log("xf9p: do: no command " .. tostring(name)) end
	fn(rest)
end)

-- ---- keys ----

local bound = {}
function keys()
	for k in pairs(bound) do wm.bind(k, nil) end
	bound = {}
	local function bind(k, fn)
		local ok, err = pcall(wm.bind, k, fn)
		if ok then bound[k] = true else wm.log("xf9p: key " .. k .. ": " .. tostring(err)) end
	end
	local function cur(fn, ...)
		local a = { ... }
		return function() if sel then fn(sel, table.unpack(a)) end end
	end
	bind("alt-tab", function() cycle(1) end)
	bind("alt-shift-tab", function() cycle(-1) end)
	bind("alt-f4", cur(wm.delete))
	bind("alt-f5", cur(flip, "stick"))
	bind("alt-f6", cur(flip, "stick"))
	-- there is no button down then, so the next press says which
	bind("alt-f7", function() wm.pick(function(id) if id then drag(id, wm.move) end end, true) end)
	bind("alt-f8", function() wm.pick(function(id) if id then drag(id, wm.edge) end end, true) end)
	bind("alt-f9", cur(minimize))
	bind("alt-f10", cur(maximize))
	bind("alt-f11", cur(function(id) wm.full(id) end))
	bind("alt-f12", cur(flip, "above"))
	bind("alt-space", cur(function(id)
		local w = wm.window(id)
		wm.tell(("xf9p winmenu %d %d %d"):format(id, w.x0 + border(), w.y0 + border() + (win[id].head or 0)))
	end))
	bind("alt-pgup", cur(focus))
	bind("alt-pgdown", cur(function(id) wm.lower(id) publish() end))
	bind("ctl-alt-d", showdesktop)
	bind("super-d", showdesktop)
	for k, how in pairs{ left = "left", right = "right", up = "up", down = "down", home = "upleft", pgup = "upright", ["end"] = "downleft", pgdown = "downright" } do
		bind("super-" .. k, cur(tile, how))
	end
	for i = 1, math.min(12, conf["ws.count"]) do
		bind("ctl-f" .. i, function() view(i) end)
		if i < 10 then bind("ctl-alt-" .. i, function() send(nil, i, true) end) end
	end
	for k, d in pairs{ left = -1, right = 1, up = -1, down = 1 } do bind("ctl-alt-" .. k, function() view(ws + d) end) end
	bind("ctl-alt-home", function() send(nil, ws - 1, true) end)
	bind("ctl-alt-end", function() send(nil, ws + 1, true) end)
	bind("ctl-alt-shift-left", function() send(nil, ws - 1, true) end)
	bind("ctl-alt-shift-right", function() send(nil, ws + 1, true) end)
	bind("swipe3-left", function() view(ws + 1) end)
	bind("swipe3-right", function() view(ws - 1) end)
	bind("alt-button1", function(b) if b.id == 0 then return false end drag(b.id, wm.move, b) end)
	bind("alt-button2", function(b) if b.id == 0 then return false end wm.lower(b.id) publish() end)
	bind("alt-button3", function(b) if b.id == 0 then return false end drag(b.id, wm.edge) end)
	for k, l in pairs{ volumeup = "volume up", volumedown = "volume down", mute = "volume mute", micmute = "mic mute", brightnessup = "brightness up", brightnessdown = "brightness down" } do
		bind(k, function() wm.tell("level " .. l) end)
	end
	for item in conf["keys.commands"]:gmatch("[^;]+") do
		local k, cmd = item:match("^%s*(%S+)%s+(.-)%s*$")
		if k then bind(k, function() command(cmd) end) end
	end
end

-- ---- the beginning ----

readconf()
configure()

-- After a reload, windows are as they were.
local old = wm.req("status") or ""
local again = old:find('"windows":', 1, true) ~= nil
if again then
	ws = math.min(tonumber(old:match('^{"ws":(%d+)')) or 1, conf["ws.count"])
	for w in old:match('"windows":%[(.*)%]}$'):gmatch('{"id":.-}') do
		local id = tonumber(w:match('^{"id":(%d+)'))
		if wm.window(id) then
			local t = { ws = math.min(tonumber(w:match('"ws":(%d+)')) or 1, conf["ws.count"]), n = tonumber(w:match('"n":(%d+)')) }
			local rest = w:gsub('"label":".-",', "")
			for _, k in ipairs{ "min", "max", "shade", "stick", "above", "below", "full" } do if rest:find('"' .. k .. '":true', 1, true) then t[k] = true end end
			local a, b, c, d = rest:match('"back":%[(%-?%d+),(%-?%d+),(%-?%d+),(%-?%d+)%]')
			if a then t.back = { x0 = tonumber(a), y0 = tonumber(b), x1 = tonumber(c), y1 = tonumber(d) } end
			win[id] = t
			count = math.max(count, t.n or 0)
			t.n = t.n or count
			used(id)
		end
	end
end
for id in pairs(win) do dress(id) end
arrange(wm.current())

if not again then
	-- each is started again if it fails; "xf9p quit" ends them
	local function keep(what)
		local c = mine(what)
		wm.spawn("sh -c 'n=0; until " .. c:gsub("'", "'\\''")
			-- not once p9wm is gone, and we have another parent
			.. "; do n=$((n+1)); [ $n -lt 20 ] && [ \"$(cut -d\" \" -f4 /proc/$$/stat)\" = $PPID ] || exit 1; sleep 1; done'")
	end
	keep("shell")
	keep("xfdesktop")
	keep("panel")
	wm.spawn(mine("session"))
	wm.spawn("sh " .. quote(here .. "/services.sh"))
else
	wm.tell("xf9p config")
end
