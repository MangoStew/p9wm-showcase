-- xfce4-notifyd: what comes in /wm/notify, at the top right; and the volume and the brightness,
-- which it changes when the keys for it are pressed ("tell level volume up").
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
xf.stay = true
local notes, stack = {}, nil
local W, most = 320, 5

local function wrap(s, w, size, n)
	local t = {}
	for _, par in ipairs(xf.lines(s)) do
		local l = ""
		for word in par:gmatch("%S+") do
			local more = l == "" and word or l .. " " .. word
			if l ~= "" and textwidth(more, { size = size }) > w then
				t[#t + 1] = l
				l = word
			else l = more end
		end
		if l ~= "" then t[#t + 1] = l end
	end
	if #t > n then t[n] = table.concat(t, " ", n) for i = #t, n + 1, -1 do t[i] = nil end end
	return t
end

local function show()
	local list, h = {}, 0
	for _, n in ipairs(notes) do
		if #list < most and (n.urgent or not xf.conf["notify.dnd"]) then list[#list + 1] = n h = h + n.h + 8 end
	end
	if #list == 0 then
		if stack then stack:close() end
		return
	end
	if not stack then
		stack = panel{ size = { W, h }, anchor = "top right", margin = 12, output = xf.output().name }
		function stack.closed() stack = nil end
		function stack.click(id) pcall(wm.write, "notify/ctl", "dismiss " .. id) end
		function stack.enter() stack:redraw() end
		function stack.leave() stack:redraw() end
	else stack:set{ size = { W, h } } end
	function stack.draw(c)
		local y = 0
		for _, n in ipairs(list) do
			c:rect(0, y, W, n.h, { radius = 5, color = "24282cf0", click = n.id })
			c:rect(0, y, W, n.h, { radius = 5, color = n.urgent and theme.urgent or stack.over == tostring(n.id) and "ffffff70" or "ffffff28", border = 1 })
			xf.icon(c, n.urgent and "warning" or "notification", 12, y + 12, 28)
			c:text(52, y + 21, n.title, { size = theme.size, font = theme.bold, color = "ffffff", width = W - 64 })
			for i, l in ipairs(n.lines) do c:text(52, y + 23 + 18 * i, l, { size = theme.size - 1, color = "d8dadc", width = W - 64 }) end
			y = y + n.h + 8
		end
	end
	stack:redraw()
end

wm.follow("notify/event", function(l)
	if not l then notes = {} return show() end
	local what, rest = l:match("^(%S+) (.*)$")
	if what == "new" then
		local n = json(rest)
		n.lines = wrap(n.body or "", W - 64, theme.size - 1, 5)
		n.h = math.max(52, 36 + 18 * #n.lines)
		table.insert(notes, 1, n)
	elseif what == "gone" then
		for i, n in ipairs(notes) do if n.id == tonumber(rest) then table.remove(notes, i) break end end
	end
	show()
end)

-- ---- volume and brightness ----

local level, hide, now
local function change(kind, way)
	local v, off
	if kind == "brightness" then
		v = tonumber(xf.sh("brightnessctl -m -n -c backlight set 5%" .. (way == "up" and "+" or "-")):match(",(%d+)%%,"))
	else
		local wp, pa, sort = "@DEFAULT_AUDIO_SINK@", "@DEFAULT_SINK@", "sink"
		if kind == "mic" then wp, pa, sort = "@DEFAULT_AUDIO_SOURCE@", "@DEFAULT_SOURCE@", "source" end
		local w, p = "set-mute " .. wp .. " toggle", "set-" .. sort .. "-mute " .. pa .. " toggle"
		if way ~= "mute" then
			w = "set-volume -l 1 " .. wp .. " 5%" .. (way == "up" and "+" or "-")
			p = "set-" .. sort .. "-volume " .. pa .. (way == "up" and " +5%" or " -5%")
		end
		local s = xf.sh("export LC_ALL=C; if command -v wpctl >/dev/null; then timeout 2 wpctl " .. w .. "; timeout 2 wpctl get-volume " .. wp
			.. "; else timeout 2 pactl " .. p .. "; timeout 2 pactl get-" .. sort .. "-volume " .. pa .. "; timeout 2 pactl get-" .. sort .. "-mute " .. pa .. "; fi")
		v = tonumber(s:match("Volume: (%d+%.%d+)"))
		v = v and math.floor(v * 100 + 0.5) or tonumber(s:match("(%d+)%%"))
		off = s:find("MUTED", 1, true) ~= nil or s:find("Mute: yes", 1, true) ~= nil
	end
	now = { kind = kind, v = v, off = off }
	if level then level:redraw() else
		level = panel{ size = { 260, 64 }, output = xf.output().name, input = "none", anchor = "bottom", margin = 110 }
		function level.closed() level = nil end
		function level.draw(c)
			c:rect(0, 0, 260, 64, { radius = 6, color = "24282cf0" })
			local icon = now.kind == "brightness" and "brightness" or now.off and "volume-off" or "volume"
			xf.icon(c, icon, 14, 18, 28, "ffffff")
			if not now.v then return c:text(56, 32, now.kind == "brightness" and "No backlight to set" or "No sound server", { size = theme.size, color = "d8dadc" }) end
			c:rect(56, 28, 140, 8, { radius = 4, color = "ffffff30" })
			if now.v > 0 then c:rect(56, 28, math.max(8, 1.4 * math.min(100, now.v)), 8, { radius = 4, color = now.off and "a0a0a0" or theme.accent }) end
			c:text(246, 32, now.v .. "%", { size = theme.size, align = "right", color = "ffffff" })
		end
	end
	if hide then cancel(hide) end
	hide = after(1500, function() hide = nil if level then level:close() end end)
end

xf.listen(function(what, rest)
	if what == "quit" then quit() elseif what == "config" then show()
	elseif what == "event" then
		local kind, way = rest:match("^tell level (%a+) (%a+)$")
		if kind then change(kind, way) end
	end
end)
