-- xfce4-panel: the panel with the applications menu, the windows' buttons, the pager, what the
-- machine is doing and the clock; and the dock with launchers.
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
xf.stay = true
local quote, floor, max, min = xf.quote, math.floor, math.max, math.min
local panels, dock = {}, nil	-- by monitor
local popup	-- a calendar, a slider: one at a time
local user = os.getenv("USER") or xf.trim(xf.sh("id -un"))

-- ---- what the machine does ----

local bat, net, vol = nil, {}, {}

local function battery()
	local b
	for _, d in ipairs(xf.lines(xf.sh("ls -d /sys/class/power_supply/BAT* /sys/class/power_supply/macsmc-battery"))) do
		local cap, st = tonumber(xf.readfile(d .. "/capacity") or ""), xf.trim(xf.readfile(d .. "/status") or "")
		if cap then b = { cap = cap, status = st, charging = st == "Charging" or st == "Full" or st == "Not charging" } break end
	end
	return b
end

local function network()
	local t = { list = {} }
	local route = (xf.readfile("/proc/net/route") or ""):match("\n(%S+)\t00000000\t")
	for _, n in ipairs(xf.lines(xf.sh("ls /sys/class/net"))) do
		if n ~= "lo" then
			local up = xf.trim(xf.readfile("/sys/class/net/" .. n .. "/operstate") or "")
			local wifi = xf.sh("[ -e " .. quote("/sys/class/net/" .. n .. "/wireless") .. " ] && echo y") ~= ""
			t.list[#t.list + 1] = { name = n, up = up == "up" or n == route, wifi = wifi, default = n == route }
			if n == route then t.on, t.wifi = n, wifi end
		end
	end
	if t.wifi then
		local q = tonumber((xf.readfile("/proc/net/wireless") or ""):match(t.on:gsub("%p", "%%%0") .. ":%s+%S+%s+(%d+)"))
		if q then t.quality = min(100, floor(q / 70 * 100 + 0.5)) end
	end
	return t
end

local function volume(set)
	local s = xf.sh((set and "if command -v wpctl >/dev/null; then timeout 2 wpctl " .. set[1] .. "; else timeout 2 pactl " .. set[2] .. "; fi >/dev/null; " or "")
		.. "if command -v wpctl >/dev/null; then timeout 2 wpctl get-volume @DEFAULT_AUDIO_SINK@; else LC_ALL=C timeout 2 pactl get-sink-volume @DEFAULT_SINK@; LC_ALL=C timeout 2 pactl get-sink-mute @DEFAULT_SINK@; fi")
	local v = tonumber(s:match("Volume: (%d+%.%d+)"))
	v = v and floor(v * 100 + 0.5) or tonumber(s:match("(%d+)%%"))
	return { v = v, off = s:find("MUTED", 1, true) ~= nil or s:find("Mute: yes", 1, true) ~= nil }
end
local function setvolume(v)
	vol = volume{ ("set-volume @DEFAULT_AUDIO_SINK@ %.2f"):format(v / 100), ("set-sink-volume @DEFAULT_SINK@ %d%%"):format(v) }
end
local function mute() vol = volume{ "set-mute @DEFAULT_AUDIO_SINK@ toggle", "set-sink-mute @DEFAULT_SINK@ toggle" } end

local function redraw() for _, p in pairs(panels) do p:redraw() end end

-- ---- popups ----

local function closepopup() if popup then local q = popup popup = nil q:close() end end

-- open(p, x, what, w, h, draw(q, c), more): beside the panel p, from x on. The same again closes it.
local function pop(p, x, what, w, h, draw, more)
	local was = popup and popup.what
	closepopup()
	xf.closemenu()
	if was == what then return end
	local o = xf.output(p.name)
	local ph = xf.conf["panel.size"]
	local q = panel{ size = { w, h }, anchor = "top left", output = o.name, reserve = -1, keyboard = true,
		margin = { p.top and ph or o.h - ph - h, 0, 0, max(0, min(x, o.w - w)) } }
	q.what = what
	popup = q
	function q.draw(c)
		c:rect(0, 0, w, h, { color = theme.menu })
		c:rect(0, 0, w, h, { color = theme.border, border = 1 })
		draw(q, c)
	end
	function q.away() closepopup() end
	function q.key(k) if k == "escape" then closepopup() elseif q.onkey then q.onkey(k) end end
	function q.enter() q:redraw() end
	function q.leave() q:redraw() end
	for k, v in pairs(more or {}) do q[k] = v end
	function q.closed() if popup == q then popup = nil end end
	return q
end

local months = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }
local function calendar(p, x)
	local t = os.date("*t")
	local y, m = t.year, t.month
	local function step(d)
		m = m + d
		while m < 1 do m = m + 12 y = y - 1 end
		while m > 12 do m = m - 12 y = y + 1 end
	end
	pop(p, x - 250, "calendar", 250, 226, function(q, c)
		local function arrow(icon, ax, name)
			if q.over == name then c:rect(ax - 2, 7, 24, 24, { radius = 3, color = theme.hover }) end
			xf.icon(c, icon, ax + 2, 11, 16) c:click(ax - 2, 7, 24, 24, name)
		end
		arrow("back", 8, "pm") arrow("forward", 112, "nm") arrow("back", 164, "py") arrow("forward", 222, "ny")
		c:text(71, 19, months[m], { size = theme.size, align = "center", font = theme.bold })
		c:text(203, 19, y, { size = theme.size, align = "center", font = theme.bold })
		for i, d in ipairs{ "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" } do c:text(i * 34 - 11, 46, d, { size = theme.size - 2, align = "center", color = i > 5 and theme.urgent or theme.dim }) end
		local first = os.time{ year = y, month = m, day = 1, hour = 12 }
		local off = (tonumber(os.date("%w", first)) + 6) % 7
		for i = 0, 41 do
			local d = os.date("*t", first + (i - off) * 86400)
			local cx, cy = (i % 7 + 1) * 34 - 11, 68 + floor(i / 7) * 26
			local today = d.day == t.day and d.month == t.month and d.year == t.year
			if today then c:rect(cx - 14, cy - 11, 28, 22, { radius = 3, color = theme.accent }) end
			c:text(cx, cy, d.day, { size = theme.size, align = "center", color = today and theme.ink or d.month ~= m and theme.dim .. "80" or theme.fg })
		end
	end, {
		click = function(name)
			local d = ({ pm = -1, nm = 1, py = -12, ny = 12 })[name]
			if d then step(d) popup:redraw() end
		end,
		wheel = function(_, way) step(way == "up" and -1 or 1) popup:redraw() end,
		onkey = function(k) local d = ({ left = -1, right = 1, up = -12, down = 12 })[k] if d then step(d) popup:redraw() end end,
	})
end

local function volumepop(p, x)
	local function to(px) setvolume(max(0, min(100, floor((px - 44) / 180 * 100 + 0.5)))) popup:redraw() redraw() end
	pop(p, x - 130, "volume", 284, 88, function(q, c)
		c:text(14, 20, "Output volume", { size = theme.size, font = theme.bold })
		xf.icon(c, (vol.off or not vol.v) and "volume-off" or "volume", 13, 36, 20)
		c:click(8, 32, 30, 28, "mute")
		c:rect(44, 43, 180, 6, { radius = 3, color = theme.border })
		if vol.v then
			local v = min(100, vol.v)
			c:rect(44, 43, max(4, 1.8 * v), 6, { radius = 3, color = vol.off and theme.dim or theme.accent })
			c:circle(44 + 1.8 * v, 46, 8, { color = theme.button })
			c:circle(44 + 1.8 * v, 46, 8, { color = theme.dim, border = 1 })
		end
		c:text(272, 46, vol.v and vol.v .. "%" or "none", { size = theme.size, align = "right" })
		c:click(36, 34, 196, 26, "slide")
		c:text(14, 74, "Audio mixer...", { size = theme.size, color = theme.link })
		c:click(8, 62, 130, 24, "mixer")
	end, {
		press = function(name, px) if name == "slide" then to(px) end end,
		drag = function(name, px) if name == "slide" then to(px) end end,
		click = function(name)
			if name == "mute" then mute() popup:redraw() redraw()
			elseif name == "mixer" then
				closepopup()
				spawn("for m in pavucontrol pavucontrol-qt pwvucontrol; do command -v $m >/dev/null && exec $m; done; p9msg -w notify/send 'No audio mixer: install pavucontrol'")
			end
		end,
		wheel = function(_, way) if vol.v then setvolume(max(0, min(100, vol.v + (way == "up" and 5 or -5)))) popup:redraw() redraw() end end,
	})
end

-- ---- menus ----

local function byplace(p, x, items, width)
	closepopup()
	local o = xf.output(p.name)
	local s = xf.conf["panel.size"]
	xf.menu{ out = o, x = x, y = p.top and s or o.h - s, up = not p.top, items = items, width = width, done = function() p.menuopen = nil p:redraw() end }
end

-- ---- the tray: /wm/tray, by p9session ----

local tray = {}
local function trayact(what, it)	-- where the pointer is, for what the program opens
	local sx, sy = wm.read("pointer"):match("%S+ %S+ %S+ (%S+) (%S+)")
	pcall(wm.write, "tray/ctl", ("%s %d %s %s"):format(what, it.id, sx, sy))
end
local function traymenu(p, it, x)
	if not it.menu then return trayact("menu", it) end
	local ok, l = pcall(function() return json(wm.read("tray/" .. it.id .. "/menu")) end)
	if not ok or type(l) ~= "table" or #l == 0 then return end
	local function entries(l2)
		local t = {}
		for i, e in ipairs(l2) do
			t[i] = e.line and "-" or { e.label, function() pcall(wm.write, "tray/ctl", ("choose %d %d"):format(it.id, e.id)) end,
				off = e.off, check = e.check, radio = e.radio, sub = e.sub and entries(e.sub) }
		end
		return t
	end
	byplace(p, x, entries(l))
end

local function appmenu(p)
	local by, t = {}, {}
	for _, a in ipairs(xf.apps()) do
		if a.id ~= "xf9p-appfinder --collapsed" then
			local i = xf.category(a)
			by[i] = by[i] or {}
			table.insert(by[i], a)
		end
	end
	local function run(s) return function() xf.run(s) end end
	t = { { "Run Program...", run("appfinder --collapsed"), icon = "run" }, "-", { "Terminal Emulator", run("terminal"), icon = "terminal" }, { "File Manager", run("thunar"), icon = "folder-home" },
		{ "Mail Reader", function() spawn("for m in thunderbird evolution claws-mail geary sylpheed; do command -v $m >/dev/null && exec $m; done; p9msg -w notify/send 'No mail reader is installed'") end, icon = "mail" },
		{ "Web Browser", run("browser"), icon = "web" }, "-" }
	for i, c in ipairs(xf.categories) do
		if by[i] then
			t[#t + 1] = { c[1], icon = c[2], sub = function()
				local s = {}
				for j, a in ipairs(by[i]) do s[j] = { a.name, function() xf.launch(a) end, icon = xf.iconof(a) } end
				return s
			end }
		end
	end
	for _, x in ipairs{ "-", { "About XF9P", run("settings about"), icon = "about" }, { "Log Out", run("logout"), icon = "logout" } } do t[#t + 1] = x end
	return t
end

local function usermenu()
	return {
		{ "Lock Screen", function() pcall(wm.write, "ctl", "lock") end, icon = "lock" }, "-",
		{ "Suspend", function() xf.run("logout suspend") end, icon = "suspend" }, "-",
		{ "Restart...", function() xf.run("logout --ask restart") end, icon = "restart" }, { "Shut Down...", function() xf.run("logout --ask shutdown") end, icon = "shutdown" }, "-",
		{ "Log Out...", function() xf.run("logout") end, icon = "logout" },
	}
end

local function panelmenu()
	return {
		{ "Panel Preferences...", function() xf.run("settings panel") end, icon = "panel" }, { "Settings Manager", function() xf.run("settings") end, icon = "settings" }, "-",
		{ "Task Manager", function() xf.run("taskmanager") end, icon = "tasks" }, { "Workspace Settings...", function() xf.run("settings workspaces") end, icon = "workspaces" }, "-",
		{ "Log Out", function() xf.run("logout") end, icon = "logout" }, { "About XF9P", function() xf.run("settings about") end, icon = "about" },
	}
end

local function netmenu()
	local t = {}
	for _, n in ipairs(net.list or {}) do
		local ip = n.up and xf.sh("ip -4 -o addr show dev " .. quote(n.name)):match("inet ([%d%.]+)") or nil
		t[#t + 1] = { n.name .. (n.up and ": " .. (ip or "connected") or ": disconnected") .. (n.default and net.quality and " (" .. net.quality .. "%)" or ""), function()
			if ip then pcall(wm.write, "snarf", ip) end end, icon = n.wifi and (n.up and "wifi" or "offline") or "wired", bold = n.default, off = not n.up }
	end
	if #t == 0 then t[1] = { "No network devices", off = true } end
	t[#t + 1] = "-"
	t[#t + 1] = { "Edit Connections...", function()
		spawn("for m in nm-connection-editor connman-gtk iwgtk; do command -v $m >/dev/null && exec $m; done; if command -v nmtui >/dev/null; then " .. xf.terminal() .. " nmtui; fi; p9msg -w notify/send 'No network editor is installed'")
	end, icon = "network" }
	return t
end

-- what was copied: as clipman has it, but only text
local clips = {}
local function clipboard()
	if not xf.conf["panel.clipman"] then return end
	local ok, s = pcall(wm.read, "snarf")
	if not ok or not s:find("%S") or #s > 100000 or s == clips[1] then return end
	for i, c in ipairs(clips) do if c == s then table.remove(clips, i) break end end
	table.insert(clips, 1, s)
	clips[21] = nil
end
local function clipmenu()
	clipboard()
	local t = {}
	for i, s in ipairs(clips) do t[i] = { xf.trim(s:sub(1, 200):gsub("%s+", " ")), function() pcall(wm.write, "snarf", s) end, radio = i == 1 } end
	if #t == 0 then t[1] = { "Clipboard is empty", off = true } end
	t[#t + 1] = "-"
	t[#t + 1] = { "Clear History", function() clips = {} pcall(wm.write, "snarf", "") end, off = #clips == 0 }
	return t
end

local function notemenu()
	local t = { { "Do Not Disturb", function() xf.save("notify.dnd", not xf.conf["notify.dnd"]) end, check = xf.conf["notify.dnd"] }, "-" }
	local ok, s = pcall(wm.read, "notify/log")
	local l = xf.lines(ok and s or "")
	for i = #l, max(1, #l - 9), -1 do t[#t + 1] = { l[i], function() pcall(wm.write, "snarf", l[i]) end, icon = "notification" } end
	if #l == 0 then t[#t + 1] = { "No notifications", off = true } end
	t[#t + 1] = "-"
	t[#t + 1] = { "Notification Settings...", function() xf.run("settings notifications") end }
	return t
end

-- ---- the panel ----

local function tasks(name)	-- the windows with a button here
	local t = {}
	for _, w in ipairs(xf.state.windows) do
		if xf.conf["panel.allworkspaces"] or w.ws == xf.state.ws or w.stick then t[#t + 1] = w end
	end
	table.sort(t, function(a, b) return a.n < b.n end)
	return t
end
local function window(id) for _, w in ipairs(xf.state.windows) do if w.id == id then return w end end end

local function battext() return bat and ("Battery: %d%%, %s"):format(bat.cap, bat.status:lower()) or "" end

local function draw(p, c)
	local w, h, conf = p.w, p.h, xf.conf
	local size, ink = theme.size, theme.panelfg
	local mid, over = h / 2, "ffffff20"
	if theme.panelfg < "8" then over = "00000014" end
	c:rect(0, 0, w, h, { color = theme.panel })
	p.do_, p.tips = {}, {}
	local function part(x, pw, name, on, tip)
		p.do_[name], p.tips[name] = on, tip and { x + pw / 2, tip } or nil
		if p.menuopen == name then c:rect(x, 1, pw, h - 2, { radius = 2, color = theme.accent })
		elseif p.over == name then c:rect(x, 1, pw, h - 2, { radius = 2, color = over }) end
		c:click(x, 0, pw, h, name)
	end
	local function popmenu(x, name, items, width) return function() p.menuopen = name p:redraw() byplace(p, x, items(), width) end end

	-- left: the menu
	local label = conf["panel.menu"]
	local mw = label ~= "" and textwidth(label, { size = size, font = theme.bold }) + 36 or h + 6
	part(2, mw, "menu", { press = popmenu(2, "menu", function() return appmenu(p) end) })
	p.openmenu = p.do_.menu.press
	xf.icon(c, "xfce", 8, mid - 9, 18, p.menuopen == "menu" and theme.ink or ink, theme.panel)
	if label ~= "" then c:text(31, mid, label, { size = size, font = theme.bold, color = p.menuopen == "menu" and theme.ink or ink }) end
	local left = mw + 8

	-- right, from the edge
	local x = w - 4
	local function right(pw) x = x - pw return x end
	local uw = textwidth(user, { size = size }) + 14
	right(uw)
	local ux = x
	part(x, uw, "user", { press = function() p.menuopen = "user" p:redraw() byplace(p, ux + uw - 190, usermenu(), 190) end })
	c:text(x + uw / 2, mid, user, { size = size, align = "center", color = p.menuopen == "user" and theme.ink or ink })
	local clock = os.date(conf["panel.clock"])
	p.clock = clock
	local cw = textwidth(clock, { size = size }) + 16
	right(cw)
	local cx = x
	part(x, cw, "clock", { press = function() calendar(p, cx + cw) end }, os.date("%A, %d %B %Y"))
	c:text(x + cw / 2, mid, clock, { size = size, align = "center", color = ink })
	local cell, i = h - 1, min(18, h - 8)
	local function small(name, icon, on, tip)
		right(cell)
		part(x, cell, name, on, tip)
		xf.icon(c, icon, x + (cell - i) / 2, mid - i / 2, i, p.menuopen == name and theme.ink or ink)
	end
	small("notes", conf["notify.dnd"] and "bell-off" or "bell", nil, "Notifications")
	p.do_.notes = { press = popmenu(x - 200, "notes", notemenu, 230) }
	if conf["panel.battery"] and bat then
		small("battery", "exec", nil, battext())
		-- over that: a battery as full as it is
		local bx, by = x + (cell - i) / 2, mid - i / 4
		if p.over ~= "battery" then c:rect(x, 1, cell, h - 2, { color = theme.panel }) end
		c:rect(bx, by, i - 2, i / 2, { radius = 2, color = ink, border = 1.4 })
		c:rect(bx + i - 2, by + i / 8, 2, i / 4, { color = ink })
		c:rect(bx + 2.5, by + 2.5, max(1, (i - 7) * bat.cap / 100), i / 2 - 5, { color = bat.charging and "7cc36a" or bat.cap < 15 and theme.urgent or ink })
		p.do_.battery = { press = function() xf.run("settings power") end }
	end
	if conf["panel.network"] then
		small("net", not net.on and "offline" or net.wifi and "wifi" or "wired", nil, net.on and "Connected by " .. net.on or "Not connected")
		p.do_.net = { press = popmenu(x - 150, "net", netmenu, 230) }
	end
	if conf["panel.volume"] and vol.v then
		small("volume", vol.off and "volume-off" or vol.v < 40 and "volume-low" or "volume", nil, "Volume " .. vol.v .. "%" .. (vol.off and " (muted)" or ""))
		local vx = x
		p.do_.volume = { press = function(_, _, b) if b == 2 then mute() p:redraw() else volumepop(p, vx) end end,
			wheel = function(d) setvolume(max(0, min(100, vol.v - 5 * d))) if popup then popup:redraw() end p:redraw() end }
	end
	if conf["panel.clipman"] then
		small("clip", "clipboard", nil, "Clipboard")
		p.do_.clip = { press = popmenu(x - 150, "clip", clipmenu, 260) }
	end
	-- other programs' icons
	for i = conf["panel.tray"] and #tray or 0, 1, -1 do
		local it = tray[i]
		local k = "tray" .. it.id
		right(cell)
		part(x, cell, k, {
			press = function(px, _, b) if b == 1 and it.onlymenu then traymenu(p, it, px) end end,
			click = function() if not it.onlymenu then trayact("click", it) end end,
			middle = function() trayact("middle", it) end, right = function(px) traymenu(p, it, px) end,
			wheel = function(d) pcall(wm.write, "tray/ctl", ("scroll %d %d"):format(it.id, d * 120)) end,
		}, it.tip ~= "" and it.tip:match("[^\n]*") or it.title ~= "" and it.title or it.name)
		if it.icon == "" or not c:image(x + (cell - 18) / 2, mid - 9, 18, 18, it.icon) then
			c:text(x + cell / 2, mid, (xf.chars(it.title ~= "" and it.title or it.name)[1] or "?"):upper(), { size = size, color = ink, align = "center" })
		end
		if it.urgent then c:circle(x + cell - 5, mid - 7, 3, { color = theme.urgent }) end
	end
	-- the pager: each workspace with its windows, small
	local o = p.out
	local n, ph = conf["ws.count"], h - 4
	local pw = floor(ph * min(2, o.w / o.h))
	right(n * (pw + 1) + 8)
	for ws = 1, n do
		local px, py = x + (ws - 1) * (pw + 1) + 4, 2
		local here = ws == xf.state.ws
		c:rect(px, py, pw, ph, { color = here and theme.accent or "80808050" })
		for _, q in ipairs(xf.state.windows) do
			if q.ws == ws and not q.min then
				local g = p.geom[q.id] or q
				local x0, y0 = max(0, (g.x - o.x0) / (o.x1 - o.x0)), max(0, (g.y - o.y0) / (o.y1 - o.y0))
				local x1, y1 = min(1, (g.x1 - o.x0) / (o.x1 - o.x0)), min(1, (g.y1 - o.y0) / (o.y1 - o.y0))
				if x1 > x0 and y1 > y0 then
					local rx, ry, rw, rh = px + 1 + x0 * (pw - 2), py + 1 + y0 * (ph - 2), max(2, (x1 - x0) * (pw - 2)), max(2, (y1 - y0) * (ph - 2))
					c:rect(rx, ry, rw, rh, { color = q.id == xf.state.active and "ffffffd0" or "ffffff70" })
					c:rect(rx, ry, rw, rh, { color = "00000070", border = 1 })
				end
			end
		end
		p.tips["w" .. ws] = { px + pw / 2, xf.workspacename(ws) }
		p.do_["w" .. ws] = { click = function() xf.act("view " .. ws) end, wheel = function(d) xf.act(d < 0 and "prev" or "next") end }
		c:click(px, 0, pw + 1, h, "w" .. ws)
	end

	-- between: the windows
	local list = tasks(p.name)
	if #list > 0 then
		local room = x - left - 4
		local bw = min(conf["panel.labels"] and 200 or cell + 6, floor(room / #list))
		for k, q in ipairs(list) do
			local bx = left + (k - 1) * bw
			if bw >= 20 then
				local active = q.id == xf.state.active and not q.min
				if active then c:rect(bx + 1, 2, bw - 2, h - 4, { radius = 3, color = over == "ffffff20" and "ffffff30" or "00000020" }) end
				part(bx + 1, bw - 2, "t" .. q.id, {
					click = function() if active then xf.act("min " .. q.id) else xf.act("activate " .. q.id) end end,
					middle = function() xf.act("close " .. q.id) end,
					right = function(rx) byplace(p, rx, xf.windowmenu(window(q.id) or q)) end,
					wheel = function(d)
						for j, z in ipairs(list) do if z.id == xf.state.active then return xf.act("activate " .. list[(j - 1 + d) % #list + 1].id) end end
					end,
				}, q.label)
				xf.icon(c, xf.windowicon(q.label), bx + 6, mid - 8, 16)
				if conf["panel.labels"] and bw > 50 then
					c:text(bx + 27, mid, (q.min and "[%s]" or "%s"):format(q.label ~= "" and q.label or "Untitled window"), { size = size, width = bw - 33, color = q.min and ink .. "90" or ink })
				end
			end
		end
	end
end

local function make(o, main)
	local s = xf.conf["panel.size"]
	local top = xf.conf["panel.position"] ~= "bottom"
	local p = panel{ size = { 0, s }, anchor = (top and "top" or "bottom") .. " left right", reserve = s, layer = "top", output = o.name }
	p.name, p.out, p.top, p.main, p.geom, p.do_, p.tips = o.name, o, top, main, {}, {}, {}
	panels[o.name] = p
	function p.draw(c) draw(p, c) end
	function p.press(name, x, y, b)
		xf.tip()
		if b ~= 3 and p.do_[name] and p.do_[name].press then p.do_[name].press(x, y, b) end
	end
	function p.click(name, x, y, b)
		local on = p.do_[name] or {}
		if b == 3 then
			if on.right then on.right(x) else byplace(p, x, panelmenu()) end
		elseif b == 2 then if on.middle then on.middle() end
		elseif on.click then on.click(x, y) end
	end
	function p.wheel(name, way) local on = p.do_[name] if on and on.wheel then on.wheel(way == "up" and -1 or 1) end end
	function p.enter(name)
		p:redraw()
		local t = p.tips[name]
		if t and not popup and not p.menuopen then xf.tip(p, t[1], xf.conf["panel.size"] + 4, t[2]) end
	end
	function p.leave() xf.tip() p:redraw() end
	function p.closed() if panels[o.name] == p then panels[o.name] = nil end end
end

-- ---- the dock ----

local names = {
	["show-desktop"] = { "Show Desktop", "show-desktop", function() xf.act("desktop") end }, terminal = { "Terminal Emulator", "terminal", function() xf.run("terminal") end },
	thunar = { "File Manager", "folder-home", function() xf.run("thunar") end }, browser = { "Web Browser", "web", function() xf.run("browser") end },
	appfinder = { "Application Finder", "search", function() xf.run("appfinder") end }, home = { "Directory Menu", "folder", nil },
	mousepad = { "Text Editor", "editor", function() xf.run("mousepad") end }, settings = { "Settings Manager", "settings", function() xf.run("settings") end },
	taskmanager = { "Task Manager", "tasks", function() xf.run("taskmanager") end }, screenshooter = { "Screenshot", "camera", function() xf.run("screenshooter") end },
	ristretto = { "Image Viewer", "viewer", function() xf.run("ristretto") end }, logout = { "Log Out", "logout", function() xf.run("logout") end },
}

local function dirmenu(dir)	-- what is in it, each folder again a menu
	local t = { { "Open Folder", function() xf.run("thunar " .. quote(dir)) end, icon = "folder-open" }, { "Open in Terminal", function() spawn("cd " .. quote(dir) .. "; " .. xf.terminal()) end, icon = "terminal" }, "-" }
	local l = xf.lines(xf.sh("cd " .. quote(dir) .. " && for d in */; do [ -d \"$d\" ] && printf '%s\\n' \"${d%/}\"; done"))
	for i, d in ipairs(l) do
		if i > 100 then break end
		t[#t + 1] = { d, icon = "folder", sub = function() return dirmenu((dir == "/" and "" or dir) .. "/" .. d) end }
	end
	return t
end

local hidden, docktimer = false, nil
local function overlaps()	-- does the window in use reach to where the dock is?
	local o = dock.out
	local s, w = xf.conf["dock.size"] + 8, dock.width
	for _, q in ipairs(xf.state.windows) do
		if (q.ws == xf.state.ws or q.stick) and not q.min and q.id == xf.state.active then
			local g = panels[o.name] and panels[o.name].geom[q.id] or q
			local mid, half = (o.x0 + o.x1) / 2, w * o.scale / 2
			if g.y1 > o.y1 - s * o.scale and g.x < mid + half and g.x1 > mid - half and g.y < o.y1 then return true end
		end
	end
	return false
end

local function dockset(hide)
	if not dock or hide == hidden then return end
	hidden = hide
	dock:set{ size = { dock.width, hide and 3 or xf.conf["dock.size"] } }
	dock:redraw()
end
local function dockstate()
	if not dock then return end
	local how = xf.conf["dock.hide"]
	local hide = how == "always" or how ~= "never" and overlaps()
	if dock.inside then hide = false end
	if docktimer then cancel(docktimer) docktimer = nil end
	if hide == hidden then return end
	docktimer = after(hide and 400 or 60, function() docktimer = nil dockset(hide) end)
end

local function makedock(o)
	if dock then dock:close() dock = nil end
	if not xf.conf.dock then return end
	local s, items, w = xf.conf["dock.size"], {}, 8
	for n in xf.conf["dock.items"]:gmatch("%S+") do
		local it = names[n]
		if n == "|" then items[#items + 1] = { sep = true } w = w + 13
		else
			if not it then
				for _, a in ipairs(xf.apps()) do if a.id == n then it = { a.name, xf.iconof(a), function() xf.launch(a) end } end end
			end
			if it then items[#items + 1] = { name = it[1], icon = it[2], fn = it[3] } w = w + s end
		end
	end
	if #items == 0 then return end
	hidden = false
	dock = panel{ size = { w, s }, anchor = "bottom", layer = "top", output = o.name }
	local d = dock
	d.out, d.width = o, w
	function d.draw(c)
		if hidden then return c:rect(0, 0, w, 3, { color = theme.panel .. "80" }) end
		c:rect(0, 0, w, s + 8, { radius = 6, color = theme.panel .. "e8" })
		local x = 4
		for i, it in ipairs(items) do
			if it.sep then
				c:line(x + 6, 8, x + 6, s - 8, { color = theme.panelfg .. "50" })
				x = x + 13
			else
				if d.over == "d" .. i then c:rect(x + 2, 2, s - 4, s - 4, { radius = 4, color = theme.panelfg .. (d.held and "40" or "22") }) end
				local z = s - 16
				xf.icon(c, it.icon, x + 8, 8, z, theme.panelfg)
				it.x = x
				c:click(x, 0, s, s, "d" .. i)
				x = x + s
			end
		end
	end
	function d.press() d.held = true xf.tip() d:redraw() end
	function d.release() d.held = nil d:redraw() end
	function d.click(name, x, y, b)
		local it = items[tonumber(name:match("^d(%d+)$") or "")]
		if b == 3 then return xf.menu{ p = d, x = x, y = 0, up = true, items = { { "Dock Settings...", function() xf.run("settings panel") end, icon = "panel" } } } end
		if not it then return end
		if it.fn then it.fn() else xf.menu{ p = d, x = it.x, y = 0, up = true, items = dirmenu(xf.home) } end
	end
	function d.enter(name)
		d.inside = true
		dockstate()
		d:redraw()
		local it = items[tonumber(name:match("^d(%d+)$") or "")]
		if it and it.x and not hidden then xf.tip(d, it.x + s / 2, -30, it.name) end
	end
	function d.leave() d.inside = false xf.tip() dockstate() d:redraw() end
	function d.closed() if dock == d then dock = nil end end
	-- hidden, all of it is for the pointer
	local inner = d.draw
	function d.draw(c) inner(c) if hidden then c:click(0, 0, w, 3, "edge") end end
	dockstate()
end

-- ---- the monitors, and what happens ----

local shape
local wasouts
local function monitors(only)	-- only: if they are others than before; our own room is news of them, too
	local key = {}
	for _, o in ipairs(xf.outputs()) do key[#key + 1] = table.concat({ o.name, o.x0, o.y0, o.x1, o.y1, o.scale }, " ") end
	key = table.concat(key, ",")
	if only and key == wasouts then return end
	wasouts = key
	xf.closemenu()
	closepopup()
	for _, p in pairs(panels) do p:close() end
	panels = {}
	local outs = xf.outputs()
	for i, o in ipairs(outs) do make(o, i == 1) end
	makedock(outs[1])
end

function shape()
	local c = xf.conf
	return table.concat({ c["panel.position"], c["panel.size"], tostring(c.dock), c["dock.size"], c["dock.items"], c["dock.hide"], c.theme }, "\1")
end
local was = shape()

local function slow() bat, net = battery(), network() vol = xf.conf["panel.volume"] and volume() or {} redraw() end

xf.listen(function(what, rest)
	if what == "config" then
		if shape() ~= was then was = shape() monitors() else redraw() end
	elseif what == "appmenu" then
		local o = xf.output()
		local p = panels[o.name]
		if p and p.openmenu then p.openmenu() end
	elseif what == "newapps" then xf.forgetapps()
	elseif what == "quit" then quit()
	elseif what == "event" then
		local w = rest:match("^%S+")
		if w == "status" then
			if xf.readstate() then for _, p in pairs(panels) do p.geom = {} end end
			redraw()
			dockstate()
		elseif w == "geom" then
			local id, x0, y0, x1, y1 = rest:match("^geom (%d+) (%-?%d+) (%-?%d+) (%-?%d+) (%-?%d+)")
			id = tonumber(id)
			for _, p in pairs(panels) do p.geom[id] = { x = tonumber(x0), y = tonumber(y0), x1 = tonumber(x1), y1 = tonumber(y1) } end
			redraw()
			dockstate()
		elseif w == "output" then monitors(true)
		elseif rest:sub(1, 17) == "tell level volume" then after(250, function() vol = volume() redraw() end) end
	end
end)
if xf.conf["panel.tray"] then
	wm.follow("tray/event", function(l)
		local function at(id) for i, it in ipairs(tray) do if it.id == id then return i end end end
		if not l then for i = #tray, 1, -1 do tray[i] = nil end	-- it starts anew
		elseif l:sub(1, 5) == "item " then
			local it = json(l:sub(6))
			tray[at(it.id) or #tray + 1] = it
		else
			local i = at(tonumber(l:match("^gone (%d+)$")))
			if i then table.remove(tray, i) end
		end
		redraw()
	end)
end
xf.readstate()
monitors()
after(50, slow)
every(10000, slow)
every(1000, function()
	clipboard()
	local now = os.date(xf.conf["panel.clock"])
	for _, p in pairs(panels) do if p.clock ~= now then p:redraw() end end
end)
