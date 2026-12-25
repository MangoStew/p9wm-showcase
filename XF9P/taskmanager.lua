-- xfce4-taskmanager: the processes, and how busy the machine is.
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local quote, floor, max, min = xf.quote, math.floor, math.max, math.min
local procs, s, a, tick = {}, {}, nil, 1500
local filter, key, down, all, tree = xf.entry(), "cpu", true, false, false
local cpuh, memh, cpu, mem, swap = {}, {}, 0, { 0, 1 }, { 0, 0 }
local last, lasttotal, lastidle = {}, 0, 0
local me = xf.trim(xf.sh("id -un"))
local picked	-- a pid
local clock = tonumber(xf.trim(xf.sh("getconf CLK_TCK"))) or 100
local cores = tonumber(xf.trim(xf.sh("getconf _NPROCESSORS_ONLN"))) or 1

local function read()
	local stat = xf.readfile("/proc/stat") or ""
	local n, sum, idle = 0, 0, 0
	for v in stat:match("^cpu +([^\n]*)"):gmatch("%d+") do
		n = n + 1
		if n <= 8 then sum = sum + tonumber(v) end
		if n == 4 or n == 5 then idle = idle + tonumber(v) end
	end
	local d = sum - lasttotal
	if lasttotal > 0 and d > 0 then cpu = 1 - (idle - lastidle) / d end
	local info = xf.readfile("/proc/meminfo") or ""
	local function m(k) return (tonumber(info:match(k .. ":%s+(%d+)")) or 0) * 1024 end
	mem, swap = { m("MemTotal") - m("MemAvailable"), max(1, m("MemTotal")) }, { m("SwapTotal") - m("SwapFree"), m("SwapTotal") }
	cpuh[#cpuh + 1] = cpu
	memh[#memh + 1] = mem[1] / mem[2]
	if #cpuh > 120 then table.remove(cpuh, 1) table.remove(memh, 1) end
	-- all of them by one ps: a read of each is hundreds
	local out = xf.sh("ps -eo pid=,ppid=,user:32=,rss=,vsz=,ni=,stat=,cputimes=,args= -ww")
	if not out:find("%d") then	-- busybox's ps can't
		local l = {}
		for user, pid in xf.sh("stat -c '%U %n' /proc/[0-9]*"):gmatch("(%S+) /proc/(%d+)") do
			local s = (all or user == me) and xf.readfile("/proc/" .. pid .. "/stat")
			if s then
				local name, rest = s:match("^%d+ %((.*)%) (.*)$")
				local f = {}
				for v in (rest or ""):gmatch("%S+") do f[#f + 1] = v end
				local args = xf.trim(((xf.readfile("/proc/" .. pid .. "/cmdline") or ""):gsub("[%z\n]", " ")))
				if #f >= 22 then l[#l + 1] = table.concat({ pid, f[2], user, math.floor(tonumber(f[22]) * 4), math.floor(tonumber(f[21]) / 1024), f[17], f[1], 0, args ~= "" and args or "[" .. name .. "]" }, " ") end
			end
		end
		out = table.concat(l, "\n")
	end
	local now, t = os.clock(), {}
	local seen = {}
	for l in out:gmatch("[^\n]+") do
		local pid, ppid, user, rss, vsz, ni, st, time, args = l:match("^%s*(%d+)%s+(%d+)%s+(%S+)%s+(%d+)%s+(%d+)%s+(%S+)%s+(%S+)%s+(%d+)%s+(.*)$")
		if pid and (all or user == me) then
			local ticks
			local f = xf.readfile("/proc/" .. pid .. "/stat")
			if f then local u1, s1 = f:match("^.*%) %S+ %S+ %S+ %S+ %S+ %S+ %S+ %S+ %S+ %S+ %S+ (%d+) (%d+)") ticks = (tonumber(u1) or 0) + (tonumber(s1) or 0) end
			ticks = ticks or tonumber(time) * clock
			seen[pid] = { ticks, now }
			local was = last[pid]
			local use = was and now > was[2] and max(0, (ticks - was[1]) / clock / (now - was[2]) / cores) or 0
			local name = args:match("^%[") and args or args:match("^(%S+)"):match("([^/]*)$")
			if name == "" then name = args end
			-- a script by its own name
			if name:match("^p9ui$") then name = "p9ui " .. (args:match("([^/ ]+)%.lua") or args:match(" (:%a+)") or "") end
			t[#t + 1] = { pid = tonumber(pid), ppid = tonumber(ppid), user = user, rss = tonumber(rss) * 1024, vsz = tonumber(vsz) * 1024, nice = ni, state = st, cpu = use, args = args, name = xf.trim(name) }
		end
	end
	last, lasttotal, lastidle = seen, sum, idle
	procs = t
end

local shown = {}
local function sort()
	local q, t = filter.text:lower(), {}
	for _, p in ipairs(procs) do p.depth = 0 if q == "" or (p.args .. " " .. p.pid):lower():find(q, 1, true) then t[#t + 1] = p end end
	table.sort(t, function(x, y)
		local i, j = x[key], y[key]
		if type(i) == "string" then i, j = i:lower(), j:lower() end
		if i == j then return x.pid < y.pid end
		if down then return i > j end
		return i < j
	end)
	if tree and q == "" then
		local kids, there, out = {}, {}, {}
		for _, p in ipairs(t) do there[p.pid] = true end
		for _, p in ipairs(t) do local up = there[p.ppid] and p.ppid ~= p.pid and p.ppid or 0 kids[up] = kids[up] or {} table.insert(kids[up], p) end
		local function walk(id, depth) for _, p in ipairs(kids[id] or {}) do p.depth = depth out[#out + 1] = p if p.pid ~= 0 then walk(p.pid, depth + 1) end end end
		walk(0, 0)
		t = out
	end
	shown = t
	s.sel = nil
	for i, p in ipairs(shown) do if p.pid == picked then s.sel = i end end
end

local function signal(p, sig, words)
	local function go()
		local e = xf.trim(xf.sh("kill -" .. sig .. " " .. p.pid, true))
		if e ~= "" then xf.error("Failed to send a signal to " .. p.name, e) end
		after(300, function() read() sort() a:redraw() end)
	end
	if not words then return go() end
	xf.ask{ title = words .. " Task", icon = "warning", head = words .. ' "' .. p.name .. '" (' .. p.pid .. ")?", text = sig == "KILL" and "It has no chance to save what it is doing." or "It is asked to end.", buttons = { { "Cancel" }, { words, go, primary = true } } }
end
local function menu(p)
	local function nice(n) return function() local e = xf.trim(xf.sh("renice -n " .. n .. " -p " .. p.pid .. " >/dev/null", true)) if e ~= "" then xf.error("Failed to change the priority", e) end end end
	return { { "Terminate", function() signal(p, "TERM", "Terminate") end, icon = "close" }, { "Stop", function() signal(p, "STOP") end, icon = "pause", off = p.state:sub(1, 1) == "T" }, { "Continue", function() signal(p, "CONT") end, icon = "play", off = p.state:sub(1, 1) ~= "T" }, { "Kill", function() signal(p, "KILL", "Kill") end }, "-",
		{ "Priority", sub = { { "Very low", nice(15), radio = p.nice == "15" }, { "Low", nice(5), radio = p.nice == "5" }, { "Normal", nice(0), radio = p.nice == "0" }, { "High", nice(-5), radio = p.nice == "-5" }, { "Very high", nice(-15), radio = p.nice == "-15" } } }, "-", { "Copy Command Line", function() pcall(wm.write, "snarf", p.args) end, icon = "copy" } }
end

local function graph(u, x, y, w, h, t, color, words)
	local c = u.c
	c:rect(x, y, w, h, { color = theme.base })
	for i = 1, 3 do c:line(x, y + h * i / 4, x + w, y + h * i / 4, { color = theme.border .. "70" }) end
	if #t > 1 then
		local d, n = {}, 119
		for i, v in ipairs(t) do d[i] = ("%.1f %.1f"):format(x + w - (#t - i) * w / n, y + h - 1 - max(0, min(1, v)) * (h - 3)) end
		local line = "M" .. table.concat(d, " L")
		c:path(line .. (" L%.1f %.1f L%.1f %.1f Z"):format(x + w, y + h, x + w - (#t - 1) * w / n, y + h), { color = color .. "40" })
		c:path(line, { color = color, width = 1.5 })
	end
	c:rect(x, y, w, h, { color = theme.border, border = 1 })
	u:text(x + 6, y + 11, words, { size = theme.size - 1, bold = true })
end

local columns = { { "Task", "name" }, { "PID", "pid", 62 }, { "User", "user", 84 }, { "RSS", "rss", 74 }, { "CPU", "cpu", 60 } }
local function draw(u)
	u:entry(8, 8, u.w - 216, 28, filter, { icon = "find", hint = "Filter by name or PID", change = sort })
	u:button(u.w - 200, 8, 28, 28, "", function() tree = not tree sort() end, { icon = "list", on = tree })
	u:check(u.w - 160, 22, "All processes", all, function(v) all = v read() sort() end)
	local gw = (u.w - 22) / 2
	graph(u, 8, 44, gw, 74, cpuh, "398ee7", ("CPU: %.0f%%"):format(cpu * 100))
	graph(u, 14 + gw, 44, gw, 74, memh, "5fa84c", ("Memory: %.0f%% (%s of %s)"):format(mem[1] / mem[2] * 100, xf.bytes(mem[1]), xf.bytes(mem[2])))
	local y, x, first = 126, 8, u.w - 16 - 14
	for i = 2, #columns do first = first - columns[i][3] end
	for i, q in ipairs(columns) do
		local w = q[3] or first
		if u:at(x, y, w, 24, { click = function() if key == q[2] then down = not down else key, down = q[2], q[2] ~= "name" and q[2] ~= "user" end sort() end }) then u.c:rect(x, y, w, 24, { color = theme.hover }) end
		u:text(i == 1 and x + 8 or x + 8, y + 12, q[1], { bold = key == q[2] })
		if key == q[2] then xf.icon(u.c, down and "down" or "up", x + w - 16, y + 6, 11) end
		x = x + w
	end
	u:rows(8, y + 24, u.w - 16, u.h - y - 24 - 62, s, { n = #shown, row = 23, draw = function(i, rx, ry, rw, rh, on)
		local p, ink = shown[i], on and theme.ink or nil
		local x2 = rx + first
		if p.cpu > 0.005 and not on then u.c:rect(x2 + 220, ry + 2, 58 * min(1, p.cpu * 1.5), rh - 4, { color = theme.accent .. "50" }) end
		u:text(rx + 8 + p.depth * 14, ry + 12, p.name, { width = first - 14 - p.depth * 14, color = ink or p.state:sub(1, 1) == "T" and theme.dim or nil })
		u:text(x2 + 8, ry + 12, p.pid, { color = ink }) u:text(x2 + 70, ry + 12, p.user, { width = 78, color = ink })
		u:text(x2 + 154, ry + 12, xf.bytes(p.rss), { color = ink }) u:text(x2 + 228, ry + 12, ("%.0f%%"):format(p.cpu * 100), { color = ink })
	end, pick = function(i) picked = shown[i].pid end, menu = function(i, px, py) xf.menu{ p = a, x = px, y = py, items = menu(shown[i]) } end })
	local p = s.sel and shown[s.sel]
	u:text(12, u.h - 49, p and p.args or "", { size = theme.size - 1, color = theme.dim, width = u.w - 24 })
	u:text(12, u.h - 22, #shown .. " processes" .. (swap[2] > 0 and ("    Swap: %.0f%%"):format(swap[1] / swap[2] * 100) or ""))
	u:button(u.w - 226, u.h - 36, 108, 28, "Terminate", function() signal(p, "TERM", "Terminate") end, { off = not p })
	u:button(u.w - 112, u.h - 36, 104, 28, "Kill", function() signal(p, "KILL", "Kill") end, { off = not p })
end

read()
sort()
a = xf.app{ title = "Task Manager", size = { 640, 560 }, draw = draw, closed = function() quit() end, key = function(k)
	if k == "escape" or k == "ctrl-q" then quit() end
	if xf.rowkey(s, #shown, k) then picked = shown[s.sel].pid return true end
	if k == "delete" and s.sel then signal(shown[s.sel], "TERM", "Terminate") return true end
end }
after(400, function() read() sort() a:redraw() end)
every(tick, function() read() sort() a:redraw() end)
