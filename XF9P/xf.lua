-- XF9P's library: the settings, the themes, icons, and a small toolkit that looks
-- like GTK as Xfce has it. Each program begins with
--	local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
-- It is Lua 5.1, for p9ui (p9ui -lib prints what that has).

local xf = { dir = arg[0]:match("^(.*)/") or ".", version = "4.20" }
local floor, max, min = math.floor, math.max, math.min

-- gopher-lua: a match that fails gives nothing at all, which tonumber refuses
local number = tonumber
function tonumber(v, base)
	if v == nil then return nil end
	if base then return number(v, base) end
	return number(v)
end

-- ---- words and files ----

function xf.quote(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end
local quote = xf.quote

function xf.trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- what a command prints; its errors too if both
function xf.sh(command, both)
	local f = io.popen("{ " .. command .. "\n} " .. (both and "2>&1" or "2>/dev/null"))
	if not f then return "" end
	local s = f:read("*a") or ""
	f:close()
	return s
end

function xf.lines(s)
	local t = {}
	if s ~= "" and s:sub(-1) ~= "\n" then s = s .. "\n" end
	for l in s:gmatch("([^\n]*)\n") do t[#t + 1] = l end
	return t
end

function xf.readfile(name)
	local f = io.open(name, "rb")
	if not f then return nil end
	local s = f:read("*a")
	f:close()
	return s
end

function xf.exists(name)
	local f = io.open(name, "rb")
	if f then f:close() end
	return f ~= nil
end

-- All of it or nothing: by another name first, which gets the old one's mode. A
-- link stays one, and so does a file in a directory that can't be written.
function xf.writefile(name, s)
	local real = xf.trim(xf.sh("readlink -f -- " .. quote(name)))
	if real ~= "" then name = real end
	local new = name .. ".xf9p-new"
	local f, err = io.open(new, "wb")
	if not f then
		f, err = io.open(name, "wb")
		if not f then return nil, err end
		local ok, e = f:write(s)
		f:close()
		return ok, e
	end
	local ok, e = f:write(s)
	f:close()
	if not ok then os.remove(new) return nil, e end
	if xf.exists(name) then os.execute("chmod \"$(stat -Lc %a " .. quote(name) .. ")\" " .. quote(new) .. " 2>/dev/null") end
	ok, e = os.rename(new, name)
	if not ok then return nil, e end
	return true
end

local home = os.getenv("HOME") or "/"
xf.home = home
xf.confdir = ((os.getenv("XDG_CONFIG_HOME") or "") ~= "" and os.getenv("XDG_CONFIG_HOME") or home .. "/.config") .. "/xf9p"
xf.cachedir = ((os.getenv("XDG_CACHE_HOME") or "") ~= "" and os.getenv("XDG_CACHE_HOME") or home .. "/.cache") .. "/xf9p"
xf.datadir = (os.getenv("XDG_DATA_HOME") or "") ~= "" and os.getenv("XDG_DATA_HOME") or home .. "/.local/share"

function xf.short(name)	-- ~/x for /home/me/x
	if name == home then return "~" end
	if name:sub(1, #home + 1) == home .. "/" then return "~" .. name:sub(#home + 1) end
	return name
end

function xf.bytes(n)
	n = tonumber(n) or 0
	if n < 1000 then return ("%d B"):format(n) end
	for _, u in ipairs{ "kB", "MB", "GB", "TB" } do
		n = n / 1000
		if n < 999.5 or u == "TB" then return (n < 10 and "%.1f %s" or "%.0f %s"):format(n, u) end
	end
end

function xf.chars(s)	-- its characters, for what goes through a line of text
	local t = {}
	for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
	return t
end

-- ---- settings: ~/.config/xf9p/rc, a line each ----

xf.defaults = dofile(xf.dir .. "/defaults.lua")
local rc = xf.confdir .. "/rc"
xf.conf = {}

function xf.load()
	local own = {}
	for k, v in (xf.readfile(rc) or ""):gmatch("([%w%._-]+)=([^\n]*)") do own[k] = v end
	xf.own = own
	for k, v in pairs(xf.defaults) do xf.conf[k] = v end
	for k, v in pairs(own) do
		local d = xf.defaults[k]
		if type(d) == "number" then v = tonumber(v) or d
		elseif type(d) == "boolean" then v = v == "true" end
		xf.conf[k] = v
	end
	xf.settheme()
end

function xf.tell(s) pcall(wm.write, "ctl", "do tell " .. s) end
function xf.act(s) pcall(wm.write, "ctl", "do " .. s) end	-- something init.lua does

-- nil: as it is by default
function xf.save(key, value)
	xf.load()
	xf.own[key] = value ~= nil and tostring(value):gsub("\n", " ") or nil
	local t = {}
	for k, v in pairs(xf.own) do t[#t + 1] = k .. "=" .. v .. "\n" end
	table.sort(t)
	os.execute("mkdir -p " .. quote(xf.confdir))
	xf.writefile(rc, table.concat(t))
	xf.load()
	xf.act("config")
end

-- ---- themes ----

xf.themes = {
	["Greybird"] = {
		bg = "e9e9e9", base = "fcfcfc", fg = "3c3c3c", dim = "7d7d7d", border = "b5b5b5", accent = "398ee7", ink = "ffffff",
		button = "f7f7f7", hover = "00000012", title = "3d434a", titlefg = "f2f2f2", titleoff = "6b7178", titleofffg = "c3c7cb",
		panel = "2b2f33", panelfg = "e6e6e6", menu = "f6f6f6", link = "2468b0",
	},
	["Greybird-dark"] = {
		bg = "35383c", base = "2a2d30", fg = "e2e2e2", dim = "9b9fa3", border = "1c1e20", accent = "398ee7", ink = "ffffff",
		button = "45494e", hover = "ffffff14", title = "24272a", titlefg = "f2f2f2", titleoff = "3c4044", titleofffg = "9b9fa3",
		panel = "1f2124", panelfg = "e6e6e6", menu = "2f3236", link = "7ab6f0",
	},
	["Adwaita"] = {
		bg = "f6f5f4", base = "ffffff", fg = "2e3436", dim = "8b8e8f", border = "cdc7c2", accent = "3584e4", ink = "ffffff",
		button = "ffffff", hover = "0000000e", title = "d9d4cf", titlefg = "2e3436", titleoff = "f0eeec", titleofffg = "929595",
		panel = "f0eeec", panelfg = "2e3436", menu = "ffffff", link = "1b6acb",
	},
	["Rio"] = {	-- Plan 9's own colours
		bg = "eaffff", base = "ffffea", fg = "000000", dim = "6b7a7a", border = "8888cc", accent = "448844", ink = "ffffff",
		button = "eeffee", hover = "00880018", title = "55aaaa", titlefg = "000000", titleoff = "9eeeee", titleofffg = "447777",
		panel = "eeee9e", panelfg = "000000", menu = "eaffea", link = "000099",
	},
}
xf.themenames = { "Greybird", "Greybird-dark", "Adwaita", "Rio" }

function xf.settheme()
	local t = xf.themes[xf.conf.theme] or xf.themes.Greybird
	for k, v in pairs(t) do theme[k] = v end
	if xf.conf.accent:match("^%x%x%x%x%x%x$") then theme.accent = xf.conf.accent end
	theme.font, theme.size, theme.urgent = xf.conf.font, xf.conf.fontsize, "d9534f"
	theme.bold = theme.font:find(":", 1, true) and theme.font or theme.font .. ":bold"
	theme.mono = xf.conf.monofont
end

local listening = {}
-- fn(what, rest) for each "tell xf9p WHAT REST", and fn("event", line) for the others
function xf.listen(fn)
	listening[#listening + 1] = fn
	if #listening > 1 then return end
	wm.on(function(l)
		local what, rest = l:match("^tell xf9p (%S+) ?(.*)$")
		if what == "config" then xf.load() end
		for _, f in ipairs(listening) do f(what or "event", what and rest or l) end
	end)
end

xf.load()

-- ---- the monitors, and where things are on them; in units, not pixels ----

function xf.outputs()
	local t, scale = {}, {}
	local all = wm.read("scale")
	for n, k in all:gmatch("(%S+) (%S+)") do scale[n] = tonumber(k) or 1 end
	all = wm.read("outputs")
	for n, x0, y0, x1, y1, cur in all:gmatch("(%S+) (%S+) (%S+) (%S+) (%S+) (%S+)") do
		local k = scale[n] or 1
		x0, y0, x1, y1 = tonumber(x0), tonumber(y0), tonumber(x1), tonumber(y1)
		t[#t + 1] = { name = n, x0 = x0, y0 = y0, x1 = x1, y1 = y1, w = (x1 - x0) / k, h = (y1 - y0) / k, scale = k, current = cur == "1" }
	end
	return t
end

function xf.output(name)
	local outs, here = xf.outputs(), nil
	for _, o in ipairs(outs) do
		if name and o.name == name then return o end
		if o.current then here = o end
	end
	return here or outs[1]
end

-- where p's corner is: the monitor, x and y on it
function xf.where(p)
	local ok, s = pcall(wm.read, (p.window and "win/" or "panel/") .. p.id .. "/ctl")
	local x, y = (ok and s or ""):match("(%-?%d+)%s+(%-?%d+)")
	x, y = tonumber(x) or 0, tonumber(y) or 0
	local outs = xf.outputs()
	local o = outs[1]
	for _, q in ipairs(outs) do
		if x >= q.x0 and x < q.x1 and y >= q.y0 and y < q.y1 then o = q end
	end
	if p.window then	-- inside its border, below its title
		local b, h = xf.conf["wm.border"], floor(xf.conf["wm.title"] * o.scale + 0.5)
		xf.readstate()
		for _, w in ipairs(xf.state.windows) do
			if w.id == p.id then if w.full then b, h = 0, 0 elseif w.max then b = 0 end end
		end
		x, y = x + b, y + b + h
	end
	return o, (x - o.x0) / o.scale, (y - o.y0) / o.scale
end

-- ---- icons ----

local drawn = dofile(xf.dir .. "/icons.lua")

-- name is one of icons.lua's, or a png file
function xf.icon(c, name, x, y, size, color, bg)
	if name and name:sub(1, 1) == "/" then return c:image(x, y, size, size, name) end
	for _, l in ipairs(drawn[name] or drawn.exec) do
		local k = l[2]
		if k == "fg" then k = color or theme.fg elseif k == "bg" then k = bg or theme.panel end
		c:path(l[1], { at = { x, y }, scale = size / 24, color = k, width = l[3] })
	end
end
function xf.hasicon(name) return drawn[name] ~= nil end

-- can it be drawn? And its size
function xf.goodimage(name)
	local w, h = imagesize(name)
	return w ~= nil, w, h
end

-- Applications' icons are files. An svg is made a png by rsvg-convert, if there is
-- one, for the next time.
local icondirs, iconfiles
local function finddirs()
	icondirs, iconfiles = {}, {}
	local dirs = xf.datadir .. ":" .. ((os.getenv("XDG_DATA_DIRS") or "") ~= "" and os.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share")
	local list = {}
	for d in dirs:gmatch("[^:]+") do
		list[#list + 1] = quote(d .. "/icons/hicolor")
		list[#list + 1] = quote(d .. "/pixmaps")
	end
	local best = {}
	local out = xf.sh("find -L " .. table.concat(list, " ") .. " " .. quote(xf.cachedir .. "/icons")
		.. " \\( -path '*/apps/*' -o -path '*/pixmaps/*' -o -path '*/xf9p/icons/*' \\) \\( -name '*.png' -o -name '*.svg' \\)")
	for f in out:gmatch("[^\n]+") do
		local base, ext = f:match("([^/]+)%.(%a+)$")
		if base then
			local s = tonumber(f:match("/(%d+)x%d+/")) or 64
			-- the smallest that is 48 or more, else the largest
			local rank = ext == "svg" and -1000 or s >= 48 and 1000 - s or s
			if not best[base] or rank > best[base] then best[base], iconfiles[base] = rank, f end
		end
	end
end

local checked, making = {}, {}
function xf.appicon(name)
	if not name or name == "" then return "exec" end
	if checked[name] then return checked[name] end
	local f = name
	if name:sub(1, 1) ~= "/" then
		if not iconfiles then finddirs() end
		f = iconfiles[name] or iconfiles[name:gsub("%.%a+$", "")]
	end
	local is
	if f and f:match("%.svg$") then
		local png = xf.cachedir .. "/icons/" .. f:match("([^/]+)%.svg$") .. ".png"
		if xf.exists(png) and xf.goodimage(png) then is = png
		elseif not making[png] then
			making[png] = true
			spawn("command -v rsvg-convert >/dev/null || exit 0; mkdir -p " .. quote(xf.cachedir .. "/icons") .. "; rsvg-convert -w 64 -h 64 " .. quote(f)
				.. " -o " .. quote(png .. ".new") .. " 2>/dev/null && mv " .. quote(png .. ".new") .. " " .. quote(png))
		end
	elseif f and xf.goodimage(f) then
		is = f
	end
	checked[name] = is or (drawn[name] and name) or "exec"
	return checked[name]
end

-- ---- applications ----

local findapps = [[
set -f; IFS=:
for d in "${XDG_DATA_HOME:-$HOME/.local/share}" ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
	[ -n "$d" ] && [ -d "$d/applications" ] && set -- "$@" "$d/applications"
done
[ $# = 0 ] || find -L "$@" -name '*.desktop' -type f 2>/dev/null | awk '
BEGIN { lang = ENVIRON["LANG"]; sub(/\..*/, "", lang); short = lang; sub(/_.*/, "", short) }
function get(k) { return K[k "[" lang "]"] != "" ? K[k "[" lang "]"] : K[k "[" short "]"] != "" ? K[k "[" short "]"] : K[k] }
{
	f = id = $0; sub(/^.*\/applications\//, "", id); gsub(/\//, "-", id)
	if (id in seen) next
	seen[id] = 1; split("", K); on = 0
	while ((getline l < f) > 0) {
		gsub(/\r|\t/, " ", l)
		if (l ~ /^\[/) { on = l ~ /^\[Desktop Entry\]/; continue }
		p = index(l, "="); if (!on || p < 2) continue
		k = substr(l, 1, p-1); gsub(/ /, "", k); v = substr(l, p+1); sub(/^ +/, "", v); K[k] = v
	}
	close(f)
	if (K["Type"] != "Application" || K["NoDisplay"] == "true" || K["Hidden"] == "true") next
	if (K["OnlyShowIn"] != "" && K["OnlyShowIn"] !~ /XFCE/ || K["NotShowIn"] ~ /XFCE/) next
	print id "\t" get("Name") "\t" get("Comment") "\t" get("GenericName") "\t" get("Keywords") "\t" K["Exec"] "\t" K["Icon"] \
		"\t" K["Terminal"] "\t" K["Categories"] "\t" K["Path"] "\t" K["MimeType"] "\t" K["TryExec"] "\t" f
}']]

-- XF9P's own, for the menus: name, words, icon, script, category
xf.programs = {
	{ "File Manager", "Browse the file system", "folder-home", "thunar", "System" },
	{ "Terminal Emulator", "Use the command line", "terminal", "terminal", "System" },
	{ "Web Browser", "Browse the web", "web", "browser", "Network" },
	{ "Text Editor", "Edit text files", "editor", "mousepad", "Utility" },
	{ "Image Viewer", "Look at your images", "viewer", "ristretto", "Graphics" },
	{ "Task Manager", "Monitor and kill processes", "tasks", "taskmanager", "System" },
	{ "Screenshot", "Take a picture of the screen", "camera", "screenshooter", "Utility" },
	{ "Application Finder", "Find and launch applications", "search", "appfinder", "Utility" },
	{ "Run Program...", "Run a command", "run", "appfinder --collapsed", "" },
	{ "Settings Manager", "All of XF9P's settings", "settings", "settings", "Settings" },
}

local escapes = { s = " ", n = "\n", t = "\t", r = "\r", ["\\"] = "\\" }
local cachedapps
function xf.apps()
	if cachedapps then return cachedapps end
	local t = {}
	for _, p in ipairs(xf.programs) do
		t[#t + 1] = { id = "xf9p-" .. p[4], name = p[1], comment = p[2], generic = "", keywords = "", icon = p[3], own = p[4], cats = ";" .. p[5] .. ";", mime = "" }
	end
	for _, p in ipairs(xf.defaults.pages) do
		t[#t + 1] = { id = "xf9p-settings-" .. p[1], name = p[2], comment = p[4], generic = "", keywords = "settings", icon = p[3], own = "settings " .. p[1], cats = ";Settings;", mime = "" }
	end
	for _, l in ipairs(xf.lines(xf.sh(findapps))) do
		local f = {}
		l = l .. "\t"
		for v in l:gmatch("([^\t]*)\t") do f[#f + 1] = (v:gsub("\\(.)", escapes)) end
		local try = f[12]
		if #f >= 13 and f[2] ~= "" and f[6] ~= "" and (try == "" or xf.has(try)) then
			t[#t + 1] = { id = f[1], name = f[2], comment = f[3], generic = f[4], keywords = f[5], exec = f[6], iconname = f[7],
				terminal = f[8] == "true", cats = ";" .. f[9] .. ";", dir = f[10], mime = ";" .. f[11] .. ";", file = f[13] }
		end
	end
	table.sort(t, function(a, b)
		local x, y = a.name:lower(), b.name:lower()
		if x ~= y then return x < y end
		return a.id < b.id
	end)
	cachedapps = t
	return t
end
function xf.forgetapps() cachedapps = nil end
function xf.iconof(app)
	if not app.icon then app.icon = xf.appicon(app.iconname) end
	return app.icon
end

local has = {}
function xf.has(command)
	if has[command] == nil then has[command] = os.execute("command -v " .. quote(command) .. " >/dev/null 2>&1") == 0 end
	return has[command]
end

-- one of ours: a script in our directory, and its arguments, already quoted
function xf.run(what)
	local name, rest = what:match("^(%S+) ?(.*)$")
	if name == "terminal" then return spawn(xf.terminal() .. " " .. rest) end
	if name == "browser" then return spawn(xf.browser() .. " " .. rest) end
	if name == "thunar" and xf.conf["app.files"] ~= "" then return spawn("exec " .. xf.conf["app.files"] .. " " .. rest) end
	if name == "mousepad" and xf.conf["app.editor"] ~= "" then return spawn("exec " .. xf.conf["app.editor"] .. " " .. rest) end
	spawn("exec p9ui " .. quote(xf.dir .. "/" .. name .. ".lua") .. " " .. rest)
end

-- terminal(): a shell command, which takes more after it: a program to run
function xf.terminal()
	if xf.conf["app.terminal"] ~= "" then return "exec " .. xf.conf["app.terminal"] end
	return "exec sh " .. quote(xf.dir .. "/terminal.sh")
end
function xf.browser()
	if xf.conf["app.browser"] ~= "" then return "exec " .. xf.conf["app.browser"] end
	return "exec sh " .. quote(xf.dir .. "/browser.sh")
end

function xf.launch(app, files)
	if app.own then return xf.run(app.own) end
	local list = {}
	for i, f in ipairs(files or {}) do list[i] = quote(f) end
	list = table.concat(list, " ")
	local used
	local cmd = app.exec:gsub("%%(.)", function(k)
		if k == "f" or k == "F" or k == "u" or k == "U" then used = true return list end
		if k == "c" then return quote(app.name) end
		if k == "%" then return "%" end
		return ""
	end)
	if not used and list ~= "" then cmd = cmd .. " " .. list end
	if app.terminal then cmd = xf.terminal() .. " " .. cmd else cmd = "exec " .. cmd end
	if (app.dir or "") ~= "" then cmd = "cd " .. quote(app.dir) .. " && " .. cmd end
	spawn(cmd)
end

xf.categories = {
	{ "Accessories", "editor", { "Utility" } }, { "Development", "development", { "Development" } }, { "Education", "about", { "Education", "Science" } },
	{ "Games", "games", { "Game" } }, { "Graphics", "graphics", { "Graphics" } }, { "Internet", "web", { "Network" } },
	{ "Multimedia", "media", { "AudioVideo", "Audio", "Video" } }, { "Office", "office", { "Office" } },
	{ "Settings", "settings", { "Settings" } }, { "System", "run", { "System" } }, { "Other", "apps", {} },
}
function xf.category(app)	-- its place in that list
	if app.cats:find(";Settings;", 1, true) then return 9 end
	for i, c in ipairs(xf.categories) do
		for _, n in ipairs(c[3]) do
			if app.cats:find(";" .. n .. ";", 1, true) then return i end
		end
	end
	return #xf.categories
end

-- ---- menus: panels, one for each level ----
--
-- Items: "-", a line; or { label, fn, icon =, sub = items or a function that gives
-- them, check = bool, radio = bool, key = "Ctrl+S", off = true, bold = true }

local openmenu
function xf.closemenu()
	local m = openmenu
	openmenu = nil
	if not m then return end
	for i = #m.levels, 1, -1 do m.levels[i]:close() end
	if m.done then m.done() end
end

local mine = tostring(os.time()) .. tostring(os.clock()):gsub("%D", "")
local heard

-- t: items; out, x, y: the monitor and the place; or p, and a place in it; up:
-- it ends at y; width; done(): it closed
function xf.menu(t)
	xf.closemenu()
	if not heard then
		heard = true
		xf.listen(function(what, rest) if what == "menu" and rest ~= mine then xf.closemenu() end end)
	end
	xf.tell("xf9p menu " .. mine)
	local out, x, y = t.out, t.x, t.y
	if t.p then
		local px, py
		out, px, py = xf.where(t.p)
		x, y = px + x, py + y
	end
	local m = { levels = {}, done = t.done }
	openmenu = m
	local size, row = theme.size, max(24, floor(theme.size * 1.8))

	local function open(level, items, lx, ly, parentw, up)
		while #m.levels >= level do table.remove(m.levels):close() end
		if type(items) == "function" then items = items() end
		if #items == 0 then items = { { "(nothing)", off = true } } end
		local icons, w, keys = false, 0, 0
		for _, it in ipairs(items) do
			if it ~= "-" then
				if it.icon or it.check ~= nil or it.radio ~= nil then icons = true end
				w = max(w, textwidth(it[1], { size = size, font = it.bold and theme.bold or theme.font }))
				if it.key then keys = max(keys, textwidth(it.key, { size = size - 1 }) + 24) end
				if it.sub then keys = max(keys, 20) end
			end
		end
		local left = icons and 34 or 12
		w = max(t.width or 0, min(420, w + left + keys + 18))
		-- what doesn't fit is scrolled to
		local total, first = 8, 1
		for _, it in ipairs(items) do total = total + (it == "-" and 7 or row) end
		local h = min(total, out.h - 8)
		if lx + w > out.w then lx = parentw and max(0, lx - w - parentw + 4) or max(0, out.w - w) end
		if up then ly = ly - h end
		ly = max(0, min(ly, out.h - h))
		local q = panel{ size = { w, h }, anchor = "top left", margin = { ly, 0, 0, lx }, output = out.name, reserve = -1, keyboard = level == 1 or nil }
		m.levels[level] = q
		q.sel = nil
		local place = {}
		local function at(i)	-- what opens or runs
			local it = items[i]
			return it and it ~= "-" and not it.off and it or nil
		end
		function q.draw(c)
			c:rect(0, 0, w, h, { color = theme.menu })
			c:rect(0, 0, w, h, { color = theme.border, border = 1 })
			local yy = 4
			place = {}
			for i = first, #items do
				local it = items[i]
				local ih = it == "-" and 7 or row
				if yy + ih > h - 3 then break end
				place[i] = yy
				if it == "-" then
					c:line(4, yy + 3.5, w - 4, yy + 3.5, { color = theme.border })
				else
					local ink = it.off and theme.dim or theme.fg
					if i == q.sel and not it.off then
						c:rect(1, yy, w - 2, row, { color = theme.accent })
						ink = theme.ink
					end
					local mid = yy + row / 2
					if it.check ~= nil then
						c:rect(10, mid - 7, 14, 14, { radius = 2, color = ink, border = 1 })
						if it.check then xf.icon(c, "check", 10, mid - 7, 14, ink) end
					elseif it.radio ~= nil then
						c:circle(17, mid, 7, { color = ink, border = 1 })
						if it.radio then c:circle(17, mid, 3.5, { color = ink }) end
					elseif it.icon then
						xf.icon(c, it.icon, 9, mid - 8, 16, ink, theme.menu)
					end
					c:text(left, mid, it[1], { size = size, color = ink, font = it.bold and theme.bold or theme.font, width = w - left - keys - 8 })
					if it.sub then xf.icon(c, "forward", w - 19, mid - 7, 14, ink)
					elseif it.key then c:text(w - 10, mid, it.key, { size = size - 1, color = i == q.sel and ink or theme.dim, align = "right" }) end
					c:click(0, yy, w, row, "i" .. i)
				end
				yy = yy + ih
			end
			q.last = i
		end
		local function choose(i, bykey)
			local it = at(i)
			if not it then return end
			if it.sub then
				open(level + 1, it.sub, lx + w - 2, ly + (place[i] or 4) - 4, w)
				if bykey and m.levels[level + 1] then m.levels[level + 1].move(1) end
				return
			end
			xf.closemenu()
			if it[2] then it[2]() end
		end
		q.choose = choose
		function q.move(d)
			local i = q.sel or (d > 0 and 0 or #items + 1)
			for _ = 1, #items do
				i = (i - 1 + d) % #items + 1
				if at(i) then break end
			end
			q.sel = i
			while place[i] == nil and i < first do first = max(1, first - 1) if first <= i then break end end
			local yy = 4
			for j = first, i do yy = yy + (items[j] == "-" and 7 or row) end
			while yy > h - 3 and first < i do
				yy = yy - (items[first] == "-" and 7 or row)
				first = first + 1
			end
			q:redraw()
		end
		function q.find(k)	-- the next that begins with that letter
			for n = 1, #items do
				local i = ((q.sel or 0) - 1 + n) % #items + 1
				if at(i) and items[i][1]:sub(1, 1):lower() == k:lower() then q.sel = i q:redraw() return end
			end
		end
		function q.enter(name)
			local i = tonumber(name:match("^i(%d+)$"))
			if not i or i == q.sel and m.levels[level + 1] then return end
			q.sel = i
			while #m.levels > level do table.remove(m.levels):close() end
			local it = at(i)
			if it and it.sub then choose(i) end
			q:redraw()
		end
		function q.click(name) choose(tonumber(name:match("^i(%d+)$"))) end
		function q.wheel(_, way)
			first = max(1, min(#items, first + (way == "up" and -1 or 1)))
			local rest = 8
			for i = first, #items do rest = rest + (items[i] == "-" and 7 or row) end
			while first > 1 and rest < h do first = first - 1 rest = rest + (items[first] == "-" and 7 or row) end
			q:redraw()
		end
		if level == 1 then
			q.away = xf.closemenu
			function q.key(k)
				local top = m.levels[#m.levels]
				if k == "escape" then xf.closemenu()
				elseif k == "down" or k == "tab" then top.move(1)
				elseif k == "up" then top.move(-1)
				elseif k == "left" then
					if #m.levels > 1 then table.remove(m.levels):close() elseif t.beside then xf.closemenu() t.beside(-1) end
				elseif k == "right" then
					local it = top.sel and top.items[top.sel]
					if it and it ~= "-" and it.sub then top.choose(top.sel, true) elseif t.beside then xf.closemenu() t.beside(1) end
				elseif k == "return" or k == "space" then if top.sel then top.choose(top.sel, true) end
				elseif #k == 1 then top.find(k) end
			end
		end
		q.items = items
		return q
	end
	open(1, t.items, x, y, nil, t.up)
	return m
end

-- ---- windows with things in them ----
--
-- local a = xf.app{ title =, size = {w, h}, draw = function(u) ... end, key = function(k) ... end }
-- u draws, and says what a click does:
--	u.c, u.w, u.h	the canvas, and the size
--	u:button(x, y, w, h, label, fn, { icon, flat, on, primary, off, align })
--	u:check, u:radio, u:combo, u:slider, u:entry, u:tabs, u:rows, u:bar...
--	u:at(x, y, w, h, { click = fn(x, y), right = fn, double = fn, press = fn, drag = fn, release = fn, wheel = fn(d) }, id)

local U = {}
U.__index = U

function U:at(x, y, w, h, on, id)
	self.n = self.n + 1
	id = id or "k" .. self.n
	self.on[id] = on
	self.c:click(x, y, w, h, id)
	local p = self.p
	if on.drop and p.dropover == id then self.c:rect(x, y, w, h, { color = theme.accent .. "38" }) end
	return id == p.over, id == p.held
end

function U:text(x, y, s, o)
	o = o or {}
	self.c:text(x, y, s, { size = o.size or theme.size, color = o.color, font = o.bold and theme.bold or o.font, align = o.align, width = o.width })
end

function U:icon(name, x, y, size, color) xf.icon(self.c, name, x, y, size, color, theme.bg) end

function U:button(x, y, w, h, label, fn, o)
	o = o or {}
	local c = self.c
	local over, held
	if not o.off then over, held = self:at(x, y, w, h, { click = fn, right = o.right }, o.id) end
	local ink = o.off and theme.dim or theme.fg
	if o.primary and not o.off then
		c:rect(x, y, w, h, { radius = 3, color = theme.accent })
		ink = theme.ink
	elseif not o.flat then
		c:rect(x, y, w, h, { radius = 3, color = theme.button })
		c:rect(x, y, w, h, { radius = 3, color = theme.border, border = 1 })
	end
	if o.on then c:rect(x, y, w, h, { radius = 3, color = o.flat and theme.accent or "00000028" }) if o.flat then ink = theme.ink end end
	if over then c:rect(x, y, w, h, { radius = 3, color = held and "00000030" or theme.hover }) end
	local isize = o.isize or min(16, h - 6)
	if o.icon and (label or "") == "" then
		self:icon(o.icon, x + (w - isize) / 2, y + (h - isize) / 2, isize, ink)
		return
	end
	local tw = textwidth(label, { size = theme.size })
	local room = w - 10 - (o.icon and isize + 6 or 0)
	tw = min(tw, room)
	local tx = o.align == "left" and x + 8 or x + (w - tw - (o.icon and isize + 6 or 0)) / 2
	if o.icon then
		self:icon(o.icon, tx, y + (h - isize) / 2, isize, ink)
		tx = tx + isize + 6
	end
	self:text(tx, y + h / 2, label, { color = ink, width = room + 1 })
end

function U:check(x, y, label, value, fn, o)
	o = o or {}
	local w = 22 + textwidth(label, { size = theme.size })
	local over = not o.off and self:at(x, y - 11, w, 22, { click = function() fn(not value) end })
	local c = self.c
	c:rect(x, y - 7.5, 15, 15, { radius = 2, color = value and theme.accent or theme.base })
	c:rect(x, y - 7.5, 15, 15, { radius = 2, color = over and theme.accent or theme.border, border = 1 })
	if value then self:icon("check", x + 1, y - 6.5, 13, theme.ink) end
	self:text(x + 22, y, label, { color = o.off and theme.dim or nil })
	return w
end

function U:radio(x, y, label, value, fn)
	local w = 22 + textwidth(label, { size = theme.size })
	local over = self:at(x, y - 11, w, 22, { click = fn })
	self.c:circle(x + 7.5, y, 7.5, { color = value and theme.accent or theme.base })
	self.c:circle(x + 7.5, y, 7.5, { color = over and theme.accent or theme.border, border = 1 })
	if value then self.c:circle(x + 7.5, y, 3, { color = theme.ink }) end
	self:text(x + 22, y, label)
	return w
end

-- items: words, or { value, words }
function U:combo(x, y, w, h, value, items, fn)
	local words = tostring(value)
	for _, it in ipairs(items) do if type(it) == "table" and it[1] == value then words = it[2] end end
	self:button(x, y, w, h, words, function()
		local t = {}
		for i, it in ipairs(items) do
			local v = it
			local s = it
			if type(it) == "table" then v, s = it[1], it[2] end
			t[i] = { tostring(s), function() fn(v) self.p:redraw() end, radio = v == value }
		end
		xf.menu{ p = self.p, x = x, y = y + h, items = t, width = w }
	end, { align = "left" })
	self:icon("menu", x + w - 20, y + h / 2 - 7, 14, theme.fg)
end

-- v from 0 to 1; fn(v, true) when it is let go
function U:slider(x, y, w, v, fn)
	local function to(px, last)
		local n = max(0, min(1, (px - x - 7) / (w - 14)))
		fn(n, last)
		self.p:redraw()
	end
	local over = self:at(x, y - 11, w, 22, {
		press = function(px) to(px) end, drag = function(px) to(px) end, release = function(px) to(px, true) end,
		wheel = function(d) fn(max(0, min(1, v - d * 0.05)), true) self.p:redraw() end,
	})
	v = max(0, min(1, v))
	local c = self.c
	c:rect(x, y - 2.5, w, 5, { radius = 2.5, color = theme.border })
	c:rect(x, y - 2.5, 7 + (w - 14) * v, 5, { radius = 2.5, color = theme.accent })
	c:circle(x + 7 + (w - 14) * v, y, 7, { color = theme.button })
	c:circle(x + 7 + (w - 14) * v, y, 7, { color = over and theme.accent or theme.dim, border = 1 })
end

function U:spin(x, y, w, h, value, lo, hi, step, fn, format)
	local function set(v) fn(max(lo, min(hi, floor(v / step + 0.5) * step))) self.p:redraw() end
	self.c:rect(x, y, w, h, { radius = 3, color = theme.base })
	self.c:rect(x, y, w, h, { radius = 3, color = theme.border, border = 1 })
	self:at(x, y, w, h, { wheel = function(d) set(value - d * step) end })
	self:text(x + 8, y + h / 2, (format or "%d"):format(value))
	self:button(x + w - 2 * h, y, h, h, "", function() set(value - step) end, { icon = "minus", flat = true, isize = 12 })
	self:button(x + w - h, y, h, h, "", function() set(value + step) end, { icon = "plus", flat = true, isize = 12 })
end

function U:progress(x, y, w, h, v, color)
	self.c:rect(x, y, w, h, { radius = 2, color = theme.base })
	if v > 0 then self.c:rect(x, y, max(3, w * min(1, v)), h, { radius = 2, color = color or theme.accent }) end
	self.c:rect(x, y, w, h, { radius = 2, color = theme.border, border = 1 })
end

function U:frame(x, y, w, h, title)
	if title then self:text(x, y + 8, title, { bold = true }) y = y + 20 h = h - 20 end
	self.c:rect(x, y, w, h, { radius = 3, color = theme.base .. "90" })
	self.c:rect(x, y, w, h, { radius = 3, color = theme.border, border = 1 })
end

function U:tabs(x, y, w, names, current, fn)
	local c, h, tx = self.c, 28, x + 6
	c:line(x, y + h - 0.5, x + w, y + h - 0.5, { color = theme.border })
	for i, n in ipairs(names) do
		local tw = textwidth(n, { size = theme.size }) + 26
		local over = self:at(tx, y, tw, h, { click = function() fn(i) self.p:redraw() end })
		if i == current then
			c:rect(tx, y, tw, h, { color = theme.base })
			c:rect(tx, y, tw, 3, { color = theme.accent })
			c:line(tx + 0.5, y, tx + 0.5, y + h, { color = theme.border })
			c:line(tx + tw - 0.5, y, tx + tw - 0.5, y + h, { color = theme.border })
		elseif over then c:rect(tx, y, tw, h, { color = theme.hover }) end
		self:text(tx + tw / 2, y + h / 2 + 1, n, { align = "center", color = i == current and theme.fg or theme.dim })
		tx = tx + tw
	end
	return y + h
end

-- A scroll bar: total and page in rows, top the first that shows, from 0.
function U:scroll(x, y, h, total, page, top, set)
	if total <= page then return end
	local c = self.c
	local size = max(24, h * page / total)
	local room = h - size
	local at = room * top / (total - page)
	local p = self.p
	local over, held = self:at(x, y, 12, h, {
		press = function(_, py)
			p.grip = py - y - at
			if p.grip < 0 or p.grip > size then p.grip = size / 2 end
		end,
		drag = function(_, py)
			set(max(0, min(total - page, floor((py - y - (p.grip or 0)) / room * (total - page) + 0.5))))
			p:redraw()
		end,
		click = function(_, py)
			if py < y + at then set(max(0, top - page)) elseif py > y + at + size then set(min(total - page, top + page)) end
			p:redraw()
		end,
		wheel = function(d) set(max(0, min(total - page, top + 3 * d))) p:redraw() end,
	})
	c:rect(x + 3, y + at, 7, size, { radius = 3.5, color = (over or held) and theme.dim or theme.border })
end

-- A list in rows. s keeps top (from 0) and sel; o: n, row (their height), draw(i, x, y, w, h, chosen),
-- pick(i, x, y, mods), open(i), menu(i, x, y), plain: no frame; carry(i): what to drag, as for
-- p:carry; drop(i or nil, type, data, mods), takes(i): only onto those
function U:rows(x, y, w, h, s, o)
	local c, p = self.c, self.p
	if not o.plain then
		c:rect(x, y, w, h, { color = theme.base })
		c:rect(x, y, w, h, { color = theme.border, border = 1 })
	end
	local page = max(1, floor((h - 2) / o.row))
	s.page = page
	s.top = max(0, min(s.top or 0, o.n - page))
	if s.show then	-- have that one be seen
		if s.show <= s.top then s.top = s.show - 1 elseif s.show > s.top + page then s.top = s.show - page end
		s.show = nil
	end
	local function wheel(d) s.top = max(0, min(o.n - page, s.top + 3 * d)) p:redraw() end
	self:at(x, y, w, h, { wheel = wheel, click = o.none, right = o.nonemenu, drop = o.drop and function(kind, data, m) o.drop(nil, kind, data, m) end })
	local rw = w - 2 - (o.n > page and 13 or 0)
	for k = 1, min(page, o.n - s.top) do
		local i = s.top + k
		local ry = y + 1 + (k - 1) * o.row
		local chosen = s.sel == i
		if o.chosen then chosen = o.chosen(i) end
		local over = self:at(x + 1, ry, rw, o.row, {
			click = function(px, py, m) s.sel = i if o.pick then o.pick(i, px, py, m) end p:redraw() end,
			double = o.open and function() o.open(i) p:redraw() end,
			right = o.menu and function(px, py) s.sel = i if o.pick then o.pick(i) end o.menu(i, px, py) p:redraw() end,
			wheel = wheel, carry = o.carry and function() return o.carry(i) end,
			drop = o.drop and (not o.takes or o.takes(i)) and function(kind, data, m) o.drop(i, kind, data, m) end or nil,
		})
		if chosen then c:rect(x + 1, ry, rw, o.row, { color = theme.accent })
		elseif over then c:rect(x + 1, ry, rw, o.row, { color = theme.hover }) end
		o.draw(i, x + 1, ry, rw, o.row, chosen)
	end
	self:scroll(x + w - 13, y + 1, h - 2, o.n, page, s.top, function(t) s.top = t end)
end

-- keys for such a list; true if it was one
function xf.rowkey(s, n, k)
	local d = ({ up = -1, down = 1, pageup = -(s.page or 10), pagedown = s.page or 10, home = -1e6, ["end"] = 1e6 })[k]
	if not d or n == 0 then return false end
	s.sel = max(1, min(n, (s.sel or 0) + d))
	s.show = s.sel
	return true
end

-- A line to type in. e = xf.entry("text"); e.text is what is there.
function xf.entry(text) local e = { text = text or "" } e.at = #xf.chars(e.text) return e end
function xf.setentry(e, text) e.text, e.all, e.mark = text, nil, nil e.at = #xf.chars(text) end

local function marked(e, n)	-- from and to, in characters, if something is
	if e.all then return 0, n end
	if e.mark and e.mark ~= e.at then return min(e.mark, e.at, n), min(n, max(e.mark, e.at)) end
end

local function editkey(e, k, m)
	m = m or {}
	local t = xf.chars(e.text)
	local a, b = marked(e, #t)
	local function put(s)	-- in place of what is marked
		if a then
			for _ = a + 1, b do table.remove(t, a + 1) end
			e.at = a
		end
		e.all, e.mark = nil, nil
		for _, ch in ipairs(xf.chars(s)) do
			e.at = e.at + 1
			table.insert(t, e.at, ch)
		end
	end
	local function go(at)
		if m.shift then
			if e.all then e.mark = at < e.at and #t or 0 end
			e.mark = e.mark or e.at
		else e.mark = nil end
		e.all = nil
		e.at = max(0, min(#t, at))
	end
	local function word(d)
		local i = e.at
		local function is(j) return (t[j] or " "):match("[%w_\128-\255]") ~= nil end
		if d < 0 then
			while i > 0 and not is(i) do i = i - 1 end
			while i > 0 and is(i) do i = i - 1 end
		else
			while i < #t and not is(i + 1) do i = i + 1 end
			while i < #t and is(i + 1) do i = i + 1 end
		end
		return i
	end
	if k == "left" then go(a and not m.shift and a or m.ctrl and word(-1) or e.at - 1)
	elseif k == "right" then go(a and not m.shift and b or m.ctrl and word(1) or e.at + 1)
	elseif k == "home" then go(0)
	elseif k == "end" or k == "ctrl-e" then go(#t)
	elseif k == "ctrl-a" then e.all, e.mark = #t > 0 or nil, nil
	elseif k == "backspace" or k == "delete" then
		if not a then
			if k == "backspace" then a, b = m.ctrl and word(-1) or max(0, e.at - 1), e.at else a, b = e.at, m.ctrl and word(1) or min(#t, e.at + 1) end
		end
		put("")
	elseif k == "ctrl-u" then t, e.at, e.all, e.mark = {}, 0, nil, nil
	elseif k == "ctrl-c" or k == "ctrl-x" then
		if not a then a, b = 0, #t end
		if not e.secret then pcall(wm.write, "snarf", table.concat(t, "", a + 1, b)) end
		if k == "ctrl-x" then put("") end
	elseif k == "ctrl-v" then
		local ok, s = pcall(wm.read, "snarf")
		if ok then put((s:gsub("[\r\n]+$", ""):gsub("%c", " "))) end
	elseif k == "space" then put(" ")
	elseif k:match("^[\32-\126]$") or k:match("^[\194-\244][\128-\191]+$") then put(k)
	else return false end
	e.text = table.concat(t)
	return true
end
xf.editkey = editkey

-- o: hint, icon, enter = fn(text), change = fn(text)
function U:entry(x, y, w, h, e, o)
	o = o or {}
	local c, p = self.c, self.p
	self.entries[#self.entries + 1] = e
	e.o = o
	if p.entry == nil and o.focus ~= false then p.entry = e end
	local on = p.entry == e
	local left = o.icon and 28 or 8
	local t = xf.chars(e.secret and ("•"):rep(#xf.chars(e.text)) or e.text)
	local size = theme.size
	local room = w - left - 8
	-- from the first character that lets the cursor be seen
	local first = e.first or 1
	if first > e.at + 1 then first = e.at + 1 end
	while first <= e.at and textwidth(table.concat(t, "", first, e.at), { size = size }) > room do first = first + 1 end
	while first > 1 and textwidth(table.concat(t, "", first - 1), { size = size }) < room do first = first - 1 end
	e.first = first
	local function to(px)
		local at = first - 1
		while at < #t and textwidth(table.concat(t, "", first, at + 1), { size = size }) - 3 < px - x - left do at = at + 1 end
		return at
	end
	self:at(x, y, w, h, { press = function(px, _, m)
		p.entry = e
		e.mark = m.shift and (e.mark or e.at) or nil
		e.all, e.at = nil, to(px)
		e.mark = e.mark or e.at
		p:redraw()
	end, drag = function(px) e.at = px < x + left and max(0, e.at - 1) or to(px) p:redraw() end, double = function() e.all = true p:redraw() end })
	c:rect(x, y, w, h, { radius = 3, color = theme.base })
	c:rect(x, y, w, h, { radius = 3, color = on and theme.accent or theme.border, border = 1 })
	if o.icon then self:icon(o.icon, x + 7, y + h / 2 - 8, 16, theme.dim) end
	local shown = table.concat(t, "", first)
	if #t == 0 and o.hint then self:text(x + left, y + h / 2, o.hint, { color = theme.dim, width = room }) end
	local a, b = marked(e, #t)
	if on and a and b >= first then
		local x0 = textwidth(table.concat(t, "", first, max(a, first - 1)), { size = size })
		c:rect(x + left + x0, y + 4, min(room - x0, textwidth(table.concat(t, "", max(a + 1, first), b), { size = size })), h - 8, { color = theme.accent .. "70" })
	end
	if shown ~= "" then self:text(x + left, y + h / 2, shown, { width = room + 1 }) end
	if on and not e.all then
		c:rect(x + left + textwidth(table.concat(t, "", first, e.at), { size = size }), y + 5, 1.4, h - 10, { color = theme.fg })
	end
end

-- { { "File", items or function }, ... }; f10 opens it, or alt and the first letter of one
function U:menubar(menus)
	local c, p, h = self.c, self.p, 26
	local x = 4
	local places = {}
	local function open(i)
		i = (i - 1) % #menus + 1
		p.bar = i
		p:redraw()
		xf.menu{ p = p, x = places[i], y = h, items = menus[i][2], done = function() p.bar = nil p:redraw() end,
			beside = function(d) open(i + d) end }
	end
	p.openbar, p.menus = open, menus
	for i, m in ipairs(menus) do
		local w = textwidth(m[1], { size = theme.size }) + 16
		places[i] = x
		local over = self:at(x, 0, w, h, { press = function() open(i) end })
		if p.bar == i then c:rect(x, 0, w, h, { color = theme.accent }) elseif over then c:rect(x, 0, w, h, { color = theme.hover }) end
		self:text(x + w / 2, h / 2, m[1], { align = "center", color = p.bar == i and theme.ink or nil })
		x = x + w
	end
	return h
end

-- the head of a dialog of Xfce's: an icon, a title, some words
function U:head(icon, title, words)
	self.c:rect(0, 0, self.w, 58, { color = theme.base })
	self.c:line(0, 58, self.w, 58, { color = theme.border })
	self:icon(icon, 14, 13, 32)
	self:text(58, 21, title, { bold = true, size = theme.size + 3, width = self.w - 70 })
	self:text(58, 41, words, { color = theme.dim, width = self.w - 70 })
	return 58
end

local apps = 0
function xf.app(t)
	local p = window{ title = t.title, size = t.size, color = false }
	apps = apps + 1
	p.on = {}
	local lastname, lasttime, count = nil, 0, 0
	function p.draw(c)
		c:rect(0, 0, p.w, p.h, { color = t.color or theme.bg })
		local u = setmetatable({ c = c, p = p, w = p.w, h = p.h, on = {}, n = 0, entries = {} }, U)
		t.draw(u)
		p.on, p.entries = u.on, u.entries
		local there
		for _, e in ipairs(u.entries) do there = there or e == p.entry end
		if not there and p.entry then p.entry = nil if #u.entries > 0 then p:redraw() end end
	end
	function p.press(name, x, y, b, m)
		p.held, p.px, p.py, p.carrying = name, x, y, nil
		local on = p.on[name]
		if on and on.press and b == 1 then on.press(x, y, m) end
		p:redraw()
	end
	function p.drag(name, x, y, b)
		local on = p.on[name]
		if not on or b ~= 1 then return end
		if on.drag then on.drag(x, y) end
		if on.carry and not p.carrying and math.abs(x - p.px) + math.abs(y - p.py) > 6 then
			p.carrying = true
			local t = on.carry()
			if t then p:carry(t) end
		end
	end
	function p.dropped() p.held = nil p:redraw() end
	function p.dragover(name) if p.dropover ~= name then p.dropover = name p:redraw() end end
	function p.dragout() p.dropover = nil p:redraw() end
	function p.drop(name, x, y, kind, data, m)
		p.dropover = nil
		local on = p.on[name]
		if on and on.drop then on.drop(kind, data, m) end
		p:redraw()
	end
	function p.release(name, x, y, b)
		p.held = nil
		local on = p.on[name]
		if on and on.release and b == 1 then on.release(x, y) end
		p:redraw()
	end
	function p.click(name, x, y, b, m)
		local on = p.on[name]
		if not on then return end
		if b == 3 then if on.right then on.right(x, y, m) end return end
		if b == 2 then if on.middle then on.middle(x, y, m) end return end
		local now = os.clock()
		if name == lastname and now - lasttime < 0.4 and on.double then
			lastname = nil
			on.double(x, y, m)
		else
			lastname, lasttime = name, now
			if on.click then on.click(x, y, m) end
		end
		p:redraw()
	end
	function p.enter() p:redraw() end
	function p.leave() p:redraw() end
	function p.wheel(name, way, m)
		local on = p.on[name]
		if on and on.wheel then on.wheel(way == "up" and -1 or 1, m) end
	end
	function p.key(k, m)
		if m.super then return end
		if m.alt then
			for i, b in ipairs(p.openbar and p.menus or {}) do if b[1]:sub(1, 1):lower() == k:lower() then return p.openbar(i) end end
			if #k == 1 then return end
		end
		if m.ctrl and #k == 1 then k = "ctrl-" .. k end	-- ctrl-1: p9ui has that only for letters
		if t.key and t.key(k, m) then return p:redraw() end
		local e = p.entry
		if k == "f10" and p.openbar then return p.openbar(1) end
		if e and k == "tab" and p.entries and #p.entries > 1 then
			for i, x in ipairs(p.entries) do
				if x == e then p.entry = p.entries[(i - 1 + (m.shift and -1 or 1)) % #p.entries + 1] break end
			end
			return p:redraw()
		end
		if e and k == "return" and e.o and e.o.enter then e.o.enter(e.text) return p:redraw() end
		if e and editkey(e, k, m) then
			if e.o and e.o.change then e.o.change(e.text) end
			return p:redraw()
		end
		if t.enter and k == "return" then t.enter() return p:redraw() end
		if t.escape and k == "escape" then t.escape() end
	end
	function p.focus() p:redraw() end
	function p.closed()
		if t.closed then t.closed() end
		apps = apps - 1
		if apps == 0 and not t.stay and not xf.stay then quit() end
	end
	return p
end

-- A question. buttons: { { "Cancel" }, { "Delete", fn, primary = true } }
function xf.ask(t)
	local lines = {}
	for l in ((t.text or "") .. "\n"):gmatch("([^\n]*)\n") do
		local now = ""
		for w in l:gmatch("%S+") do
			local more = now == "" and w or now .. " " .. w
			if now ~= "" and textwidth(more, { size = theme.size }) > 350 then
				lines[#lines + 1] = now
				now = w
			else now = more end
		end
		lines[#lines + 1] = now
	end
	if lines[#lines] == "" then table.remove(lines) end
	local h = 40 + 19 * #lines + (t.entry and 38 or 0) + 58
	local a
	local e = t.entry and xf.entry(t.entry)
	if e then e.all = true end
	local buttons = t.buttons or { { "Close", primary = true } }
	local function press(b)
		a:close()
		if b[2] then b[2](e and e.text) end
	end
	local function main() for _, b in ipairs(buttons) do if b.primary then return press(b) end end end
	a = xf.app{ title = t.title or "", size = { 450, h }, stay = t.stay, draw = function(u)
		u:icon(t.icon or "question", 18, 20, 40)
		u:text(74, 28, t.head or t.title, { bold = true, size = theme.size + 2, width = 360 })
		for i, l in ipairs(lines) do u:text(74, 34 + 19 * i, l, { width = 362 }) end
		if e then u:entry(74, 46 + 19 * #lines, 358, 28, e, { enter = main }) end
		local x = u.w - 12
		for i = #buttons, 1, -1 do
			local b = buttons[i]
			local w = max(86, textwidth(b[1], { size = theme.size }) + 28)
			x = x - w
			u:button(x, u.h - 40, w, 28, b[1], function() press(b) end, { primary = b.primary })
			x = x - 8
		end
	end, enter = main, escape = function() a:close() end }
	return a
end

function xf.error(head, text) return xf.ask{ title = "Error", icon = "warning", head = head, text = text } end

-- A tooltip or the like: words in a small panel; nil when they are over
local tip, tipwait
function xf.tip(p, x, y, words)
	if tipwait then cancel(tipwait) tipwait = nil end
	if tip then tip:close() tip = nil end
	if not words or words == "" then return end
	tipwait = after(500, function()
		tipwait = nil
		local out, px, py = xf.where(p)
		local list, w = xf.lines(words), 0
		for _, l in ipairs(list) do w = max(w, textwidth(l, { size = theme.size - 1 })) end
		w = min(w, 500) + 16
		local h = 10 + 17 * #list
		local tx, ty = max(2, min(out.w - w - 2, px + x - w / 2)), py + y
		if ty + h > out.h or py > out.h / 2 then ty = py - h - 6 end
		tip = panel{ size = { w, h }, anchor = "top left", margin = { max(0, ty), 0, 0, tx }, output = out.name, reserve = -1, input = "none" }
		function tip.draw(c)
			c:rect(0, 0, w, h, { radius = 3, color = "1c1e20f0" })
			for i, l in ipairs(list) do c:text(8, 17 * i - 3, l, { size = theme.size - 1, color = "f0f0f0", width = w - 14 }) end
		end
	end)
end

-- ---- what init.lua says of the windows: /wm/status ----

xf.state = { ws = 1, windows = {}, active = 0 }
function xf.readstate()
	local ok, s = pcall(wm.read, "status")
	if not ok or s:sub(1, 1) ~= "{" then return false end
	local good, t = pcall(json, s)
	if good and type(t) == "table" and t.windows then
		xf.state = t
		return true
	end
	return false
end
function xf.workspacename(i)
	local n = 0
	for name in (xf.conf["ws.names"] .. ","):gmatch("([^,]*),") do
		n = n + 1
		if n == i and name ~= "" then return name end
	end
	return "Workspace " .. i
end

-- The menu of a window, as on its title bar
function xf.windowmenu(w)
	local function d(s) return function() xf.act(s) end end
	local to = {}
	for i = 1, xf.conf["ws.count"] do
		to[#to + 1] = { xf.workspacename(i), d("send " .. w.id .. " " .. i), radio = w.ws == i }
	end
	return {
		{ w.max and "Restore" or "Maximize", d("max " .. w.id), icon = w.max and "restore" or "maximize" },
		w.min and { "Unminimize", d("activate " .. w.id) } or { "Minimize", d("min " .. w.id), icon = "minimize" },
		{ "Minimize Other Windows", d("minothers " .. w.id) }, "-",
		{ "Always on Top", d("layer " .. w.id .. " above"), check = w.above }, { "Always Below Other Windows", d("layer " .. w.id .. " below"), check = w.below },
		{ w.shade and "Roll Window Down" or "Roll Window Up", d("shade " .. w.id), icon = w.shade and "unshade" or "shade" },
		{ "Fullscreen", d("full " .. w.id), icon = "fullscreen" },
		{ "Tile", icon = "windows", sub = {
			{ "Left", d("tile " .. w.id .. " left") }, { "Right", d("tile " .. w.id .. " right") }, { "Top", d("tile " .. w.id .. " up") }, { "Bottom", d("tile " .. w.id .. " down") }, "-",
			{ "Top Left", d("tile " .. w.id .. " upleft") }, { "Top Right", d("tile " .. w.id .. " upright") },
			{ "Bottom Left", d("tile " .. w.id .. " downleft") }, { "Bottom Right", d("tile " .. w.id .. " downright") } } }, "-",
		{ "Always on Visible Workspace", d("stick " .. w.id), check = w.stick }, { "Move to Another Workspace", icon = "workspaces", sub = to }, "-",
		{ "Close", d("close " .. w.id), icon = "close" },
	}
end

-- Windows have only their label: whose it is has to be guessed from that.
local own = { { " - Thunar$", "folder" }, { " - Mousepad$", "editor" }, { " - Image Viewer$", "viewer" }, { "^Task Manager$", "tasks" }, { "^Screenshot", "camera" },
	{ "^Application Finder$", "search" }, { "^About XF9P$", "about" }, { "^Settings$", "settings" } }
local guessed = {}
function xf.windowicon(label)
	if guessed[label] then return guessed[label] end
	local is
	for _, o in ipairs(own) do if label:find(o[1]) then is = o[2] end end
	for _, p in ipairs(xf.defaults.pages) do if label == p[2] then is = p[3] end end
	if not is then
		local low, best = label:lower(), 0
		for _, a in ipairs(xf.apps()) do
			local n = a.name:lower()
			if a.exec and #n > best and #n > 2 and low:find(n, 1, true) then best, is = #n, xf.iconof(a) end
		end
	end
	if not is then is = (label == "" or label:find("[~$/@]") or label:lower():find("term")) and "terminal" or "windows" end
	guessed[label] = is
	return is
end

return xf
