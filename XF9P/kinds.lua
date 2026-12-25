-- Files, for Thunar and the desktop both: what is in a directory, what kind each is,
-- what opens it, and what can be done to it.
return function(xf)

local kinds = {}
local quote = xf.quote

-- by the end of the name: icon, mime type, what it is called
local types = {}
local function add(ends, icon, mime, words) for e in ends:gmatch("%S+") do types[e] = { icon, mime:gsub("%*", e), words } end end
add("txt log conf ini cfg rc nfo", "text", "text/plain", "plain text document")
add("md org rst", "text", "text/markdown", "Markdown document")
add("c h cc cpp hpp go rs lua py pl rb js ts css scm el lisp java hs ml zig tcl awk sed diff patch json yaml yml toml xml sql mk", "code", "text/x-*", "source code")
add("sh bash zsh rc", "code", "application/x-shellscript", "shell script")
add("html htm", "web", "text/html", "HTML document")
add("png gif bmp webp", "image", "image/*", "image")
add("jpg jpeg", "image", "image/jpeg", "JPEG image")
add("svg", "image", "image/svg+xml", "SVG image")
add("mp3 flac wav m4a opus oga", "audio", "audio/*", "audio")
add("ogg", "audio", "audio/ogg", "Ogg audio")
add("mp4 mkv webm avi mov ogv mpg mpeg", "video", "video/*", "video")
add("pdf", "pdf", "application/pdf", "PDF document")
add("ps djvu epub", "pdf", "application/*", "document")
add("odt doc docx rtf", "office", "application/vnd.oasis.opendocument.text", "document")
add("ods xls xlsx csv", "office", "application/vnd.oasis.opendocument.spreadsheet", "spreadsheet")
add("zip", "archive", "application/zip", "Zip archive")
add("tar tgz gz xz bz2 zst 7z rar lz txz", "archive", "application/x-*", "archive")
add("desktop", "exec", "application/x-desktop", "desktop configuration file")
add("iso img", "drive", "application/x-cd-image", "disk image")

local places = {
	[xf.home] = "folder-home", [xf.home .. "/Desktop"] = "folder-desktop", [xf.home .. "/Documents"] = "folder-documents", [xf.home .. "/Downloads"] = "folder-download",
	[xf.home .. "/Music"] = "folder-music", [xf.home .. "/Pictures"] = "folder-pictures", [xf.home .. "/Videos"] = "folder-videos", ["/"] = "drive",
}

function kinds.type(f)
	if f.dir then return { places[f.path] or "folder", "inode/directory", "folder" } end
	local t = types[(f.name:match("%.([^.]+)$") or ""):lower()]
	if t then return t end
	if f.mode and tonumber(f.mode, 8) and math.floor(tonumber(f.mode, 8) / 64) % 2 == 1 then return { "exec", "application/x-executable", "program" } end
	if f.name:match("^[A-Z]+$") or f.name:match("^%.") or f.name == "Makefile" or f.name == "LICENSE" then return { "text", "text/plain", "plain text document" } end
	return { "file", "application/octet-stream", "unknown" }
end
function kinds.icon(f) return kinds.type(f)[1] end

-- name, path, dir, link, size, time, mode, user, group; a name has no \1 in it.
-- find and stat only as busybox has them, too: no -printf
function kinds.list(dir, hidden)
	local t, links = {}, {}
	local base = dir == "/" and "/" or dir .. "/"
	local all = "find " .. quote(base) .. " -mindepth 1 -maxdepth 1 " .. (hidden and "" or "! -name '.*' ")
	local out = xf.sh("export LC_ALL=C; " .. all .. "-exec stat -c '%F|%s|%Y|%a|%U|%G|%n\1' {} +")
	if out:find("symbolic link|", 1, true) then
		local l = xf.sh("export LC_ALL=C; " .. all .. "-type l -exec sh -c 'for f; do printf \"%s\1\" \"$f\" \"$(readlink \"$f\")\" \"$(stat -Lc %F \"$f\" 2>/dev/null)\"; done' sh {} +")
		for f, to, what in l:gmatch("([^\1]*)\1([^\1]*)\1([^\1]*)\1") do links[f] = { to, what } end
	end
	for l in out:gmatch("([^\1]*)\1\n") do
		local what, size, time, mode, user, group, path = l:match("^([^|]*)|(%d+)|(%d+)|(%d+)|([^|]*)|([^|]*)|(.*)$")
		if path then
			local name, link = path:match("[^/]*$"), links[path]
			if link then what = link[2] end
			t[#t + 1] = { name = name, path = base .. name, dir = what == "directory", link = link and link[1], broken = what == "",
				size = tonumber(size), time = tonumber(time), mode = mode, user = user, group = group }
		end
	end
	table.sort(t, function(a, b)
		if a.dir ~= b.dir then return a.dir end
		local x, y = a.name:lower(), b.name:lower()
		if x ~= y then return x < y end
		return a.name < b.name
	end)
	return t
end

-- ---- what opens it ----

local mimefile = xf.confdir:gsub("/xf9p$", "") .. "/mimeapps.list"

function kinds.mime(path) return kinds.type{ name = path:match("[^/]*$"), path = path }[2] end

local function default(mime)
	local on
	for _, l in ipairs(xf.lines(xf.readfile(mimefile) or "")) do
		if l:sub(1, 1) == "[" then on = l == "[Default Applications]" end
		if on and l:sub(1, #mime + 1) == mime .. "=" then
			for id in l:sub(#mime + 2):gmatch("[^;]+") do
				for _, a in ipairs(xf.apps()) do if a.id == id then return a end end
			end
		end
	end
end

function kinds.appsfor(mime)
	local t = {}
	for _, a in ipairs(xf.apps()) do
		if a.exec and a.mime:find(";" .. mime .. ";", 1, true) then t[#t + 1] = a end
	end
	return t
end

function kinds.setdefault(mime, app)
	local out, done, on = {}, false, false
	for _, l in ipairs(xf.lines(xf.readfile(mimefile) or "")) do
		if l:sub(1, 1) == "[" then on = l == "[Default Applications]" end
		if not (on and l:sub(1, #mime + 1) == mime .. "=") then out[#out + 1] = l end
		if l == "[Default Applications]" then out[#out + 1] = mime .. "=" .. app.id done = true end
	end
	if not done then out[#out + 1] = "[Default Applications]" out[#out + 1] = mime .. "=" .. app.id end
	xf.writefile(mimefile, table.concat(out, "\n") .. "\n")
end

local function istext(path)
	local f = io.open(path, "rb")
	local s = f and f:read(1024) or ""
	if f then f:close() end
	return not s:find("%z")
end

function kinds.open(path)
	local mime = kinds.mime(path)
	local a = default(mime)
	if a then return xf.launch(a, { path }) end
	if mime == "image/png" or mime == "image/jpeg" or mime == "image/gif" then return xf.run("ristretto " .. quote(path)) end
	if mime:sub(1, 5) == "text/" or mime == "application/x-shellscript" and xf.conf["app.editor"] == "" then return xf.run((mime == "text/html" and "browser " or "mousepad ") .. quote(path)) end
	if mime == "application/x-desktop" then
		local s = xf.readfile(path) or ""
		local e = s:match("\nExec=([^\n]*)")
		if e then return xf.launch{ exec = e, name = s:match("\nName=([^\n]*)") or "", terminal = s:match("\nTerminal=true") ~= nil } end
	end
	local l = kinds.appsfor(mime)
	if l[1] then return xf.launch(l[1], { path }) end
	if (mime:sub(1, 6) == "video/" or mime:sub(1, 6) == "audio/") and xf.has("mpv") then return spawn("exec mpv --force-window -- " .. quote(path)) end
	if mime == "application/x-executable" and not istext(path) then return spawn("cd " .. quote(path:match("^(.*)/") .. "/") .. "; exec " .. quote(path)) end
	if istext(path) then return xf.run("mousepad " .. quote(path)) end
	if xf.has("xdg-open") then return spawn("exec xdg-open " .. quote(path)) end
	xf.error("Failed to open \"" .. path:match("[^/]*$") .. "\"", "No application is known for " .. mime .. ".")
end

function kinds.openwith(path)
	local mime, t, seen = kinds.mime(path), {}, {}
	local function put(name, icon, fn) if not seen[name] then seen[name] = true t[#t + 1] = { 'Open With "' .. name .. '"', fn, icon = icon } end end
	if mime:sub(1, 6) == "image/" then put("Image Viewer", "viewer", function() xf.run("ristretto " .. quote(path)) end) end
	put("Text Editor", "editor", function() xf.run("mousepad " .. quote(path)) end)
	for _, a in ipairs(kinds.appsfor(mime)) do put(a.name, xf.iconof(a), function() xf.launch(a, { path }) end) end
	t[#t + 1] = "-"
	t[#t + 1] = { "Open With Other Application...", function()
		xf.ask{ title = "Open With", icon = "run", head = "Command to open it with:", entry = "", stay = true, buttons = { { "Cancel" }, { "Open", function(s)
			if xf.trim(s) ~= "" then spawn("exec " .. s .. " " .. quote(path)) end end, primary = true } } }
	end }
	local apps = kinds.appsfor(mime)
	if #apps > 0 then
		local d, s = default(mime), {}
		for i, a in ipairs(apps) do s[i] = { a.name, function() kinds.setdefault(mime, a) end, radio = d == a } end
		t[#t + 1] = { "Set Default Application", sub = s }
	end
	return t
end

-- ---- what is done to files: by fileops.sh, while we go on ----

local jobs, heard, njobs = {}, false, 0
-- done(ok) when it is over
function kinds.job(args, done, what)
	if not heard then
		heard = true
		xf.listen(function(w, rest)
			local j = w == "job" and jobs[rest]
			if not j then return end
			jobs[rest] = nil
			local out = xf.trim(xf.readfile(j.out) or "")
			local bad = xf.exists(j.out .. ".bad")
			os.remove(j.out) os.remove(j.out .. ".bad")
			if bad then xf.error(j.what or "It didn't work", out ~= "" and out:sub(1, 600) or "No reason was given.") end
			if j.done then j.done(not bad) end
			xf.tell("xf9p desktop")
		end)
	end
	njobs = njobs + 1
	local id = tostring(os.time()) .. tostring(os.clock()):gsub("%D", "") .. njobs
	local out = xf.cachedir .. "/job" .. id
	jobs[id] = { out = out, done = done, what = what }
	os.execute("mkdir -p " .. quote(xf.cachedir))
	spawn("{ " .. args .. "\n} >" .. quote(out) .. " 2>&1 || : >" .. quote(out .. ".bad") .. "; p9msg do tell xf9p job " .. id)
	return id
end
function kinds.busy() return next(jobs) ~= nil end

local function op(what, dir, list)
	local t = { "sh", quote(xf.dir .. "/fileops.sh"), what }
	if dir then t[#t + 1] = quote(dir) end
	for _, f in ipairs(list or {}) do t[#t + 1] = quote(f) end
	return table.concat(t, " ")
end

function kinds.move(list, dir, done) kinds.job(op("move", dir, list), done, "Failed to move the files") end
function kinds.copyto(list, dir, done) kinds.job(op("copy", dir, list), done, "Failed to copy the files") end
function kinds.link(list, dir, done) kinds.job(op("link", dir, list), done, "Failed to make the links") end
function kinds.trash(list, done) if #list > 0 then kinds.job(op("trash", nil, list), done, "Failed to move to the trash") end end
function kinds.restore(list, done) kinds.job(op("restore", nil, list), done, "Failed to restore") end
function kinds.delete(list, done)
	if #list == 0 then return end
	xf.ask{ title = "Attention", icon = "warning", stay = true,
		head = #list == 1 and 'Permanently delete "' .. list[1]:match("[^/]*$") .. '"?' or "Permanently delete the " .. #list .. " selected files?",
		text = "If you delete a file, it is permanently lost.", buttons = { { "Cancel", primary = true }, { "Delete", function() kinds.job(op("delete", nil, list), done, "Failed to delete") end } } }
end
function kinds.emptytrash(_, done)
	xf.ask{ title = "Attention", icon = "warning", stay = true, head = "Remove all files and folders from the Trash?", text = "If you choose to empty the Trash, all items in it will be permanently lost.",
		buttons = { { "Cancel", primary = true }, { "Empty Trash", function() kinds.job(op("empty"), done, "Failed to empty the trash") end } } }
end

function kinds.rename(path, name)
	local dir = path:match("^(.*)/") or ""
	if name == "" or name:find("/", 1, true) then return xf.error("Failed to rename", "A name can't be empty or have a / in it.") end
	local to = dir .. "/" .. name
	if to == path then return true end
	local err = xf.trim(xf.sh("if [ -e " .. quote(to) .. " ] || [ -L " .. quote(to) .. " ]; then echo 'There is already a file of that name.'; else mv -- " .. quote(path) .. " " .. quote(to) .. "; fi", true))
	if err ~= "" then xf.error("Failed to rename", err) return false end
	xf.tell("xf9p desktop")
	return true
end

-- Files let go over a folder: moved, or copied from another disk; ctrl: copied, shift: moved, both: linked
function kinds.drop(list, dir, m, done)
	local l, inside = {}, false
	for _, f in ipairs(list) do
		if dir == f or dir:sub(1, #f + 1) == f .. "/" then inside = true
		elseif f:sub(1, 1) == "/" and (m.ctrl or (f:match("^(.*)/") or "") ~= (dir == "/" and "" or dir)) then l[#l + 1] = f end
	end
	if inside then return end	-- onto itself, most often because it was hardly moved
	if #l == 0 then return end
	if dir == xf.datadir .. "/Trash/files" then return kinds.trash(l, done) end
	if m.ctrl and m.shift then return kinds.link(l, dir, done) end
	local copy = m.ctrl
	if not m.ctrl and not m.shift then
		local a, b = xf.sh("stat -c %d " .. quote(l[1]) .. "; stat -Lc %d " .. quote(dir)):match("(%d+)%s+(%d+)")
		copy = a ~= b
	end
	if copy then kinds.copyto(l, dir, done) else kinds.move(l, dir, done) end
end

-- The files' clipboard is a file, for all our windows: "copy" or "cut", then a name a line
local clip = xf.cachedir .. "/clipboard"
function kinds.copy(list, cut)
	if #list == 0 then return end
	os.execute("mkdir -p " .. quote(xf.cachedir))
	xf.writefile(clip, (cut and "cut" or "copy") .. "\n" .. table.concat(list, "\n") .. "\n")
	pcall(wm.write, "snarf", table.concat(list, "\n"))
end
function kinds.canpaste() return (xf.readfile(clip) or ""):find("\n/") ~= nil end
function kinds.cutfiles()
	local l = xf.lines(xf.readfile(clip) or "")
	local t = {}
	if l[1] == "cut" then for i = 2, #l do t[l[i]] = true end end
	return t
end
function kinds.paste(dir, done)
	local l = xf.lines(xf.readfile(clip) or "")
	local how = table.remove(l, 1)
	if #l == 0 then return end
	for _, f in ipairs(l) do
		if dir == f or dir:sub(1, #f + 1) == f .. "/" then return xf.error("Failed to paste", "A folder can't go into itself.") end
	end
	if how == "cut" then
		os.remove(clip)
		kinds.move(l, dir, done)
	else kinds.copyto(l, dir, done) end
end

return kinds
end
