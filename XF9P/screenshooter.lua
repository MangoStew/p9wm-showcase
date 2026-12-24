-- xfce4-screenshooter: a picture of the screen, a window or a part.
--	p9ui screenshooter.lua [-f | -w | -r] [-d SECONDS] [-s FILE]	at once: the whole, the window, a part
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local quote, floor, max, min = xf.quote, math.floor, math.max, math.min
local what, delay, to, now = "f", 0, nil, false
do
	local i = 1
	while arg[i] do
		local o = arg[i]
		if o == "-f" or o == "-w" or o == "-r" then what, now = o:sub(2), true elseif o == "-d" then i = i + 1 delay = tonumber(arg[i]) or 0 elseif o == "-s" then i = i + 1 to = arg[i] end
		i = i + 1
	end
end
local ppm = xf.trim(xf.sh("mktemp"))
local png = ppm .. ".png"
local function done() os.remove(ppm) os.remove(png) quit() end

-- p9wm writes ppm; without a converter it is made a png here. gzip packs it, and knows crc32; the adler32
-- that png wants besides is a sum of ours.
local function be32(n) return string.char(floor(n / 16777216) % 256, floor(n / 65536) % 256, floor(n / 256) % 256, n % 256) end
local function gz(s, level)
	local t = os.tmpname()
	local f = io.open(t, "wb") f:write(s) f:close()
	local p = io.popen("gzip -nc" .. level .. " <" .. quote(t))
	local out = p:read("*a") p:close()
	os.remove(t)
	return out:sub(11, -9), out:sub(-8, -5):reverse()	-- packed, and its crc32
end
local function topng(w, h, rows, out)
	local raw = {}
	local a, b = 1, 0
	for i, r in ipairs(rows) do raw[i] = "\0" .. r end
	raw = table.concat(raw)
	for i = 1, #raw, 200 do
		for _, v in ipairs{ raw:byte(i, min(#raw, i + 199)) } do a = a + v b = b + a end
		a, b = a % 65521, b % 65521
	end
	local function chunk(kind, data) local _, crc = gz(kind .. data, 1) return be32(#data) .. kind .. data .. crc end
	local f, err = io.open(out, "wb")
	if not f then return nil, err end
	f:write("\137PNG\r\n\26\n", chunk("IHDR", be32(w) .. be32(h) .. "\8\2\0\0\0"), chunk("IDAT", "\120\1" .. gz(raw, 6) .. be32(b * 65536 + a)), chunk("IEND", ""))
	f:close()
	return true
end

local W, H
local function take(r)	-- r: x0, y0, x1, y1 in pixels, nil: all; into png
	wm.write("ctl", "dump " .. ppm)
	local s = xf.readfile(ppm) or ""
	local w, h, at = s:match("^P6\n(%d+) (%d+)\n%d+\n()")
	w, h = tonumber(w), tonumber(h)
	if not w then return xf.error("Failed to take the picture", "p9wm gave none.") end
	r = r or { 0, 0, w, h }
	local x0, y0, x1, y1 = max(0, r[1]), max(0, r[2]), min(w, r[3]), min(h, r[4])
	if x1 <= x0 or y1 <= y0 then return end
	W, H = x1 - x0, y1 - y0
	if xf.has("convert") then
		xf.sh(("convert ppm:%s -crop %dx%d+%d+%d +repage png:%s"):format(quote(ppm), W, H, x0, y0, quote(png)))
	else
		local rows = {}
		for y = y0, y1 - 1 do local o = at + (y * w + x0) * 3 rows[#rows + 1] = s:sub(o, o + W * 3 - 1) end
		topng(W, H, rows, png)
	end
	return xf.goodimage(png) or xf.error("Failed to take the picture", "It couldn't be made a png.") and nil
end

local function newname()
	local dir = xf.sh("[ -d ~/Pictures ] && echo y") ~= "" and xf.home .. "/Pictures" or xf.home
	return dir .. os.date("/Screenshot_%Y-%m-%d_%H-%M-%S.png")
end
local function save(name)
	if name:sub(1, 1) == "~" then name = xf.home .. name:sub(2) end
	local e = xf.trim(xf.sh("if [ -e " .. quote(name) .. " ]; then echo 'There is already a file of that name.'; else cp -- " .. quote(png) .. " " .. quote(name) .. "; fi", true))
	if e ~= "" then return xf.error("Failed to save the picture", e) end
	pcall(wm.write, "notify/send", "Screenshot saved\n" .. xf.short(name))
	return name
end

local choose, result
local function region(fn)	-- a part, drawn with the mouse over all monitors
	local ps, any = {}, false
	local function stop(r) for _, p in ipairs(ps) do p.closed = nil p:close() end after(150, function() fn(r) end) end
	for _, o in ipairs(xf.outputs()) do
		local p = panel{ size = { 0, 0 }, output = o.name, reserve = -1, keyboard = not any or nil }
		any = true
		ps[#ps + 1] = p
		function p.draw(c)
			local b = p.b
			local x0, y0, x1, y1 = 0, 0, 0, 0
			if b then x0, y0, x1, y1 = min(b[1], b[3]), min(b[2], b[4]), max(b[1], b[3]), max(b[2], b[4]) end
			c:rect(0, 0, p.w, y0, { color = "00000060" }) c:rect(0, y1, p.w, p.h - y1, { color = "00000060" })
			c:rect(0, y0, x0, y1 - y0, { color = "00000060" }) c:rect(x1, y0, p.w - x1, y1 - y0, { color = "00000060" })
			if b then
				c:rect(x0 - 1, y0 - 1, x1 - x0 + 2, y1 - y0 + 2, { color = "ffffff", border = 1 })
				c:text(x0 + 4, y0 - 12, ("%d x %d"):format((x1 - x0) * o.scale, (y1 - y0) * o.scale), { size = theme.size, color = "ffffff" })
			else c:text(p.w / 2, p.h / 2, "Drag over what you want; escape: nothing", { size = theme.size + 6, align = "center", color = "ffffff" }) end
		end
		function p.press(_, x, y) p.b = { x, y, x, y } p:redraw() end
		function p.drag(_, x, y) if p.b then p.b[3], p.b[4] = x, y p:redraw() end end
		function p.release()
			local b, k = p.b, o.scale
			if not b or math.abs(b[1] - b[3]) < 3 or math.abs(b[2] - b[4]) < 3 then p.b = nil return p:redraw() end
			stop{ floor(o.x0 + min(b[1], b[3]) * k), floor(o.y0 + min(b[2], b[4]) * k), floor(o.x0 + max(b[1], b[3]) * k), floor(o.y0 + max(b[2], b[4]) * k) }
		end
		function p.key(k) if k == "escape" then stop(nil) end end
	end
end

local function shoot()
	local function go(r)
		local function yes() if not take(r) then return end if now and to then if save(to) then done() end else result() end end
		after(max(delay * 1000, 200), yes)
	end
	if what == "r" then return region(function(r) if r then local d = delay delay = 0 go(r) delay = d elseif now then done() else choose() end end) end
	if what == "w" then
		return after(max(delay * 1000, 250), function()
			wm.write("ctl", "do status")
			xf.readstate()
			for _, w in ipairs(xf.state.windows) do
				if w.id == xf.state.active then	-- with its title
					local top = w.y - (w.full and 0 or xf.conf["wm.title"] * xf.output().scale)
					if not take{ w.x, floor(top), w.x1, w.y1 } then return end
					if now and to then if save(to) then done() end else result() end
					return
				end
			end
			xf.error("Failed to take the picture", "There is no active window.")
		end)
	end
	go(nil)
end

function choose()
	local a, going
	a = xf.app{ title = "Screenshot", size = { 440, 316 }, stay = true, draw = function(u)
		local y = u:head("camera", "Screenshot", "Take a picture of the screen") + 14
		u:frame(14, y, 236, 106, "Region to capture")
		for i, q in ipairs{ { "f", "Entire screen" }, { "w", "Active window" }, { "r", "Select a region" } } do u:radio(28, y + 10 + i * 25, q[2], what == q[1], function() what = q[1] end) end
		u:frame(262, y, 164, 106, "Delay before capturing")
		u:spin(276, y + 44, 136, 28, delay, 0, 60, 1, function(v) delay = v end, "%d seconds")
		u:text(16, y + 134, "What becomes of the picture is asked afterwards.", { color = theme.dim })
		u:button(u.w - 204, u.h - 40, 94, 28, "Cancel", function() done() end)
		u:button(u.w - 104, u.h - 40, 92, 28, "OK", function() going = true a:close() end, { primary = true })
	end, enter = function() going = true a:close() end, escape = done, closed = function() if going then shoot() else done() end end }
end

function result()
	local e = xf.entry(xf.short(newname()))
	local a, again
	a = xf.app{ title = "Screenshot", size = { 480, 470 }, stay = true, draw = function(u)
		local y = u:head("camera", "Screenshot", ("%d x %d pixels"):format(W, H)) + 12
		local k = min((u.w - 40) / W, 210 / H, 1)
		local w, h = W * k, H * k
		u.c:rect((u.w - w) / 2 - 1, y - 1 + (210 - h) / 2, w + 2, h + 2, { color = theme.border })
		u.c:image((u.w - w) / 2, y + (210 - h) / 2, w, h, png)
		y = y + 226
		u:entry(14, y, u.w - 28, 28, e, { icon = "image" })
		y = y + 38
		u:button(14, y, 144, 28, "Edit With...", function() local n = save(e.text) if n then xf.menu{ p = a, x = 14, y = y + 28, items = dofile(xf.dir .. "/kinds.lua")(xf).openwith(n) } end end, { icon = "graphics" })
		u:button(166, y, 144, 28, "Set as Wallpaper", function() local n = save(e.text) if n then xf.save("desk.wallpaper", n) done() end end, { icon = "desktop" })
		u:button(14, u.h - 40, 110, 28, "Another", function() again = true a:close() end, { icon = "restart" })
		u:button(u.w - 204, u.h - 40, 94, 28, "Close", done)
		u:button(u.w - 104, u.h - 40, 92, 28, "Save", function() if save(e.text) then done() end end, { primary = true })
	end, enter = function() if save(e.text) then done() end end, escape = done, closed = function() if again then os.remove(png) now = false choose() else done() end end }
end

if now then shoot() else choose() end
