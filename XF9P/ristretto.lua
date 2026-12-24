-- Ristretto: the image viewer. It shows what p9ui can: png, jpeg and gif; others by way of ImageMagick's
-- convert, if there is one.
--	p9ui ristretto.lua [FILE | DIR]
-- space, right, wheel: the next; left: the one before; + - 0 =: size; f11 the whole screen; f5 one after another
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local kinds = dofile(xf.dir .. "/kinds.lua")(xf)
local quote, floor, max, min = xf.quote, math.floor, math.max, math.min
local files, at, a = {}, 1, nil
local zoom, ox, oy, turn = nil, 0, 0, 0	-- zoom nil: as large as fits
local full, show, bars = false, nil, true
local tmp = {}	-- pictures made by convert
local info = {}	-- path -> { file to draw, w, h } or false

local function cleanup() for _, f in ipairs(tmp) do os.remove(f) end end

local function load(dir, first)
	files = {}
	for _, f in ipairs(kinds.list(dir, false)) do if not f.dir and kinds.type(f)[2]:sub(1, 6) == "image/" then files[#files + 1] = f.path end end
	at = 1
	for i, f in ipairs(files) do if f == first then at = i end end
end

local function jpegsize(f)
	local h = io.open(f, "rb")
	if not h then return end
	h:seek("set", 2)
	for _ = 1, 200 do
		local b = h:read(4)
		if not b or #b < 4 then break end
		local ff, m, p, q = b:byte(1, 4)
		if ff ~= 255 then break end
		if m >= 0xC0 and m <= 0xCF and m ~= 0xC4 and m ~= 0xC8 and m ~= 0xCC then
			local s = h:read(5)
			h:close()
			if not s or #s < 5 then return end
			local _, h1, h2, w1, w2 = s:byte(1, 5)
			return w1 * 256 + w2, h1 * 256 + h2
		end
		h:seek("cur", p * 256 + q - 2)
	end
	h:close()
end

local function get(path)
	local k = path .. "\1" .. turn
	if info[k] ~= nil then return info[k] end
	local f = path
	local ok, w, h = xf.goodimage(f)
	if (not ok or turn ~= 0) and xf.has("convert") then
		f = xf.trim(xf.sh("mktemp --suffix=.png"))
		tmp[#tmp + 1] = f
		xf.sh("timeout 20 convert " .. quote(path .. "[0]") .. " -auto-orient -rotate " .. turn .. " " .. quote("png:" .. f))
		ok, w, h = xf.goodimage(f)
	end
	if ok and not w then
		w, h = jpegsize(f)
		if not w then
			local s = xf.readfile(f) or ""
			if s:sub(1, 3) == "GIF" then local a1, a2, b1, b2 = s:byte(7, 10) w, h = a1 + a2 * 256, b1 + b2 * 256 end
		end
	end
	info[k] = ok and w and w > 0 and h > 0 and { f, w, h } or false
	return info[k]
end

local function title() return (files[at] and files[at]:match("[^/]*$") .. " (" .. at .. " of " .. #files .. ")" or "Ristretto") .. " - Image Viewer" end
local function step(d)
	if #files == 0 then return end
	at, zoom, ox, oy, turn = (at - 1 + d) % #files + 1, nil, 0, 0, 0
	a:set{ title = title() }
	a:redraw()
end
local fit = 1
local function setzoom(z) zoom = z and max(0.02, min(8, z)) or nil if not zoom then ox, oy = 0, 0 end a:redraw() end
local function fullscreen() full = not full bars = not full a:set{ full = full } a:redraw() end
local function slideshow() if show then cancel(show) show = nil else show = every(4000, function() step(1) end) end a:redraw() end
local function rotate(d)
	if not xf.has("convert") then return xf.error("Failed to rotate", "ImageMagick's convert is needed for that.") end
	turn = (turn + d) % 360
	a:redraw()
end
local function copyname() if files[at] then pcall(wm.write, "snarf", files[at]) end end
local function trash() if files[at] then local f = files[at] kinds.trash({ f }, function(ok) if ok then table.remove(files, at) at = max(1, min(at, #files)) a:set{ title = title() } a:redraw() end end) end end
local function openask() xf.ask{ title = "Open", icon = "image", head = "File or folder:", entry = files[at] and files[at]:match("^.*/") or xf.home .. "/Pictures/", buttons = { { "Cancel" }, { "Open", function(s)
	if xf.sh("[ -d " .. quote(s) .. " ] && echo y") ~= "" then load(s:gsub("(.)/+$", "%1"), nil) elseif xf.exists(s) then load(s:match("^(.*)/"), s) else return xf.error("Failed to open", s .. ": no such file.") end
	zoom, turn = nil, 0 a:set{ title = title() } a:redraw() end, primary = true } } } end
local function menu()
	local n = #files == 0
	return { { "Open...", openask, icon = "open" }, { "Open With", sub = function() return kinds.openwith(files[at]) end, off = n }, "-", { "Set as Wallpaper", function() local i = get(files[at]) if i and i[1] == files[at] then xf.save("desk.wallpaper", files[at]) else xf.error("Failed to set the wallpaper", "It has to be a png, jpeg or gif.") end end, icon = "desktop", off = n },
		{ "Copy Name", copyname, icon = "copy", off = n }, { "Properties...", function() xf.run("thunar --properties " .. quote(files[at])) end, icon = "about", off = n }, "-", { "Move to Trash", trash, icon = "trash", off = n }, "-",
		{ full and "Leave Fullscreen" or "Fullscreen", fullscreen, icon = "fullscreen", key = "F11" }, { "Slideshow", slideshow, check = show ~= nil, key = "F5" }, "-", { "Close", function() cleanup() quit() end, icon = "close" } }
end

local function draw(u)
	local c, y, bottom = u.c, bars and 60 or 0, bars and u.h - 24 or u.h
	local h = bottom - y
	c:rect(0, y, u.w, h, { color = full and "000000" or "2b2d30" })
	u:at(0, y, u.w, h, { wheel = function(d) if zoom then setzoom(zoom * (d < 0 and 1.15 or 1 / 1.15)) else step(d) end end, double = fullscreen,
		press = function(px, py) a.gx, a.gy = px - ox, py - oy end, drag = function(px, py) if zoom then ox, oy = px - a.gx, py - a.gy a:redraw() end end,
		right = function(px, py) xf.menu{ p = a, x = px, y = py, items = menu() } end }, "view")
	local f = files[at]
	local i = f and get(f)
	if not f then u:text(u.w / 2, y + h / 2, "No image is open", { align = "center", color = "b0b4b8" })
	elseif not i then u:text(u.w / 2, y + h / 2, "This image can't be shown", { align = "center", color = "b0b4b8" })
	else
		fit = min(1, u.w / i[2], h / i[3])
		local z = zoom or fit
		z = min(z, 8000 / i[2], 8000 / i[3])	-- p9ui draws none larger
		local w, t = max(1, i[2] * z), max(1, i[3] * z)
		c:image((u.w - w) / 2 + ox, y + (h - t) / 2 + oy, w, t, i[1])
	end
	if bars then
		c:rect(0, bottom, u.w, 24, { color = theme.bg })
		c:line(0, bottom + 0.5, u.w, bottom + 0.5, { color = theme.border })
		if i then u:text(10, bottom + 13, ("%s    %d x %d    %.0f%%"):format(f:match("[^/]*$"), i[2], i[3], (zoom or fit) * 100), { width = u.w - 20 }) end
	end
	if bars then	-- p9ui doesn't cut pictures off, so these come after it
		c:rect(0, 0, u.w, 60, { color = theme.bg })
		y = u:menubar{ { "File", menu },
			{ "View", function() return { { "Zoom In", function() setzoom((zoom or fit) * 1.25) end, icon = "zoom-in", key = "+" }, { "Zoom Out", function() setzoom((zoom or fit) / 1.25) end, icon = "zoom-out", key = "-" }, { "Zoom Fit", function() setzoom(nil) end, icon = "zoom-fit", key = "0" }, { "Normal Size", function() setzoom(1) end, icon = "zoom-1", key = "=" }, "-",
				{ "Rotate Left", function() rotate(270) end, icon = "rotate-left" }, { "Rotate Right", function() rotate(90) end, icon = "rotate-right" }, "-", { "Fullscreen", fullscreen, icon = "fullscreen", key = "F11" }, { "Slideshow", slideshow, check = show ~= nil, key = "F5" } } end },
			{ "Go", function() return { { "Previous", function() step(-1) end, icon = "back" }, { "Next", function() step(1) end, icon = "forward" }, "-", { "First", function() step(1 - at) end }, { "Last", function() step(#files - at) end } } end },
			{ "Help", function() return { { "About", function() xf.run("settings about") end, icon = "about" } } end } }
		local x = 6
		for _, b in ipairs{ { "open", openask }, 0, { "back", function() step(-1) end }, { "forward", function() step(1) end }, 0, { "zoom-in", function() setzoom((zoom or fit) * 1.25) end }, { "zoom-out", function() setzoom((zoom or fit) / 1.25) end }, { "zoom-fit", function() setzoom(nil) end },
			{ "zoom-1", function() setzoom(1) end }, 0, { "rotate-left", function() rotate(270) end }, { "rotate-right", function() rotate(90) end }, 0, { "fullscreen", fullscreen }, { show and "pause" or "play", slideshow } } do
			if b == 0 then x = x + 10 else u:button(x, y + 1, 30, 30, "", b[2], { icon = b[1], flat = true }) x = x + 32 end
		end
	end
end

local start = arg[1]
if start then
	start = start:gsub("^file://", "")
	if start:sub(1, 1) ~= "/" then start = xf.trim(xf.sh("pwd")) .. "/" .. start end
	if xf.sh("[ -d " .. quote(start) .. " ] && echo y") ~= "" then load(start) else
		load(start:match("^(.*)/") ~= "" and start:match("^(.*)/") or "/", start)
		if files[at] ~= start then table.insert(files, 1, start) at = 1 end
	end
elseif xf.sh("[ -d ~/Pictures ] && echo y") ~= "" then load(xf.home .. "/Pictures") end

a = xf.app{ title = title(), size = { 760, 560 }, draw = draw, closed = function() cleanup() quit() end, key = function(k)
	local does = { right = function() step(1) end, space = function() step(1) end, pagedown = function() step(1) end, left = function() step(-1) end, backspace = function() step(-1) end, pageup = function() step(-1) end, home = function() step(1 - at) end, ["end"] = function() step(#files - at) end,
		["+"] = function() setzoom((zoom or fit) * 1.25) end, ["-"] = function() setzoom((zoom or fit) / 1.25) end, ["0"] = function() setzoom(nil) end, ["="] = function() setzoom(1) end, f11 = fullscreen, f = fullscreen, f5 = slideshow, r = function() rotate(90) end, l = function() rotate(270) end,
		delete = trash, ["ctrl-o"] = openask, q = function() cleanup() quit() end, ["ctrl-q"] = function() cleanup() quit() end, escape = function() if full then fullscreen() else cleanup() quit() end end }
	if does[k] then does[k]() return true end
end }
