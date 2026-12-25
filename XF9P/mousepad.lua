-- Mousepad: the text editor.
--	p9ui mousepad.lua [FILE...]
-- ctrl-n, ctrl-o, ctrl-s, ctrl-w; ctrl-z, ctrl-y; ctrl-x, ctrl-c, ctrl-v, ctrl-a; ctrl-f find, ctrl-r replace,
-- ctrl-g a line. Drag to mark, or shift with a click or the arrows; twice for a word. ctrl with the
-- arrows goes by words, with home and end to the ends of the text.
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local quote, floor, max, min = xf.quote, math.floor, math.max, math.min
local docs, cur, a = {}, 1, nil
local find, with, goline = xf.entry(), xf.entry(), xf.entry()
local bar, matchcase = nil, false	-- bar: find, replace, line
local openwindow

local function D() return docs[cur] end
local function stamp(f) return xf.sh("stat -Lc '%Y %s %i' " .. quote(f)) end

local function split(s)
	local t, at = {}, 1
	while true do
		local e = s:find("\n", at, true)
		if not e then t[#t + 1] = s:sub(at) return t end
		t[#t + 1] = s:sub(at, e - 1)
		at = e + 1
	end
end

local function new(name, text)
	local d = { name = name, y = 1, x = 0, top = 0, left = 0, undo = {}, redo = {}, saved = 0, n = 0 }
	text = text or ""
	d.crlf = text:find("\r\n", 1, true) ~= nil and not text:gsub("\r\n", ""):find("\n", 1, true)
	if d.crlf then text = text:gsub("\r\n", "\n") end
	d.lines = split(text)
	d.stamp = name and stamp(name)
	return d
end
local function text(d) return table.concat(d.lines, d.crlf and "\r\n" or "\n") end
local function dirty(d) return d.n ~= d.saved end
local function short(d) return d.name and d.name:match("[^/]*$") or "Untitled " .. d.number end
local function title() local d = D() return (dirty(d) and "*" or "") .. (d.name and xf.short(d.name) or short(d)) .. " - Mousepad" end
local titled
local function retitle() if a and title() ~= titled then titled = title() a:set{ title = titled } end end

local numbers = 0
local function adddoc(d)
	if not d.name then numbers = numbers + 1 d.number = numbers end
	local c = D()
	if c and not c.name and not dirty(c) and #c.lines == 1 and c.lines[1] == "" then docs[cur] = d else docs[#docs + 1] = d cur = #docs end
	retitle()
end

local function open(name)
	if name:sub(1, 1) == "~" then name = xf.home .. name:sub(2) end
	for i, d in ipairs(docs) do if d.name == name then cur = i return retitle() end end
	if xf.sh("[ -d " .. quote(name) .. " ] && echo y") ~= "" then return xf.error("Failed to open the document", name .. " is a folder.") end
	local s, size = nil, tonumber(xf.trim(xf.sh("stat -Lc %s " .. quote(name)))) or 0
	if size > 2e7 then return xf.error("Failed to open the document", "It is " .. xf.bytes(size) .. ": too large for this editor.") end
	if xf.sh("[ -e " .. quote(name) .. " ] && echo y") ~= "" then
		s = xf.readfile(name)
		if not s then return xf.error("Failed to open the document", xf.short(name) .. ": permission denied.") end
		if s:find("%z") then return xf.error("Failed to open the document", xf.short(name) .. " isn't text.") end
	end
	adddoc(new(name, s))
end

-- ---- edits: all of them replace whole lines, so undo is one thing ----

local function mark(d)	-- what is marked, in order: line, byte, line, byte
	if not d.my or d.my == d.y and d.mx == d.x then return end
	-- not by a swap of the four: gopher-lua gets that wrong
	if d.my > d.y or d.my == d.y and d.mx > d.x then return d.y, d.x, d.my, d.mx end
	return d.my, d.mx, d.y, d.x
end

local function swap(d, y0, y1, new)	-- lines y0 to y1 for others; the old ones
	local old = {}
	for y = y0, y1 do old[#old + 1] = d.lines[y] end
	local more = #new - (y1 - y0 + 1)
	if more == 0 then for i, l in ipairs(new) do d.lines[y0 + i - 1] = l end return old end
	local t = {}
	for y = 1, y0 - 1 do t[y] = d.lines[y] end
	for _, l in ipairs(new) do t[#t + 1] = l end
	for y = y1 + 1, #d.lines do t[#t + 1] = d.lines[y] end
	d.lines = t
	return old
end

local versions = 0
local function change(d, y0, y1, new, y, x, kind)
	local u = d.undo[#d.undo]
	local before, bx, by, bn = nil, d.x, d.y, d.n
	before = swap(d, y0, y1, new)
	versions = versions + 1
	d.n = versions
	-- letters typed one after another are one edit
	if kind == "type" and u and u.kind == "type" and u.y0 == y0 and y0 == y1 and #new == 1 and u.now == 1 and u.ax == bx and u.ay == by and #d.redo == 0 and u.n == bn and bn ~= d.saved then
		u.ax, u.ay, u.n = x, y, d.n
	else
		d.undo[#d.undo + 1] = { y0 = y0, now = #new, old = before, x = bx, y = by, ax = x, ay = y, was = bn, n = d.n, kind = kind }
		if #d.undo > 500 then table.remove(d.undo, 1) end
	end
	d.redo = {}
	d.y, d.x, d.my, d.show = y, x, nil, true
	retitle()
end
local function undo(d, from, to)
	local u = table.remove(from)
	if not u then return end
	local back = swap(d, u.y0, u.y0 + u.now - 1, u.old)
	to[#to + 1] = { y0 = u.y0, now = #u.old, old = back, x = u.ax, y = u.ay, ax = u.x, ay = u.y, was = u.n, n = u.was }
	d.y, d.x, d.n, d.my, d.show = u.y, u.x, u.was, nil, true
	retitle()
end

local function marked(d)
	local y0, x0, y1, x1 = mark(d)
	if not y0 then return nil end
	if y0 == y1 then return d.lines[y0]:sub(x0 + 1, x1) end
	local t = { d.lines[y0]:sub(x0 + 1) }
	for y = y0 + 1, y1 - 1 do t[#t + 1] = d.lines[y] end
	t[#t + 1] = d.lines[y1]:sub(1, x1)
	return table.concat(t, "\n")
end

local function insert(d, s, kind)	-- in place of what is marked
	local y0, x0, y1, x1 = mark(d)
	if not y0 then y0, x0, y1, x1 = d.y, d.x, d.y, d.x else kind = nil end
	local t = split(s)
	local tail = d.lines[y1]:sub(x1 + 1)
	t[1] = d.lines[y0]:sub(1, x0) .. t[1]
	local y, x = y0 + #t - 1, #t[#t]
	t[#t] = t[#t] .. tail
	change(d, y0, y1, t, y, x, kind)
end

local function before(l, x)	-- the start of the character that ends at byte x
	x = x - 1
	while x > 0 and l:byte(x + 1) >= 128 and l:byte(x + 1) < 192 do x = x - 1 end
	return max(0, x)
end
local function behind(l, x)
	x = x + 1
	while x < #l and l:byte(x + 1) >= 128 and l:byte(x + 1) < 192 do x = x + 1 end
	return min(#l, x)
end

local function copy(d)
	local s = marked(d)
	if s then pcall(wm.write, "snarf", s) end
	return s
end
local function paste(d) local ok, s = pcall(wm.read, "snarf") if ok and s ~= "" then insert(d, (s:gsub("\r\n", "\n"))) end end

-- ---- files ----

local function save(d, name, done)
	name = name or d.name
	if not name then
		return xf.ask{ title = "Save As", icon = "save", head = "Save the document as:", entry = xf.short(D().dir or xf.home) .. "/" .. short(d):gsub(" ", "") .. ".txt", buttons = { { "Cancel" }, { "Save", function(s)
			if s == "" then return end
			if s:sub(1, 1) == "~" then s = xf.home .. s:sub(2) elseif s:sub(1, 1) ~= "/" then s = xf.home .. "/" .. s end
			if xf.sh("[ -d " .. quote(s) .. " ] && echo y") ~= "" then return xf.error("Failed to save the document", s .. " is a folder.") end
			if s ~= d.name and xf.exists(s) then
				return xf.ask{ title = "Save As", icon = "warning", head = 'Replace "' .. s:match("[^/]*$") .. '"?', text = "There is already a file of that name.", buttons = { { "Cancel" }, { "Replace", function() d.stamp = nil save(d, s, done) end, primary = true } } }
			end
			save(d, s, done)
		end, primary = true } } }
	end
	if name == d.name and d.stamp and d.stamp ~= "" and stamp(name) ~= d.stamp and xf.exists(name) then
		return xf.ask{ title = "Save", icon = "warning", head = "The document was changed by another program.", text = "If you save it, those changes are lost.", buttons = { { "Cancel" }, { "Save Anyway", function() d.stamp = nil save(d, name, done) end }, { "Reload", function()
			local s = xf.readfile(name) if s then change(d, 1, #d.lines, new(nil, s).lines, 1, 0) d.saved, d.stamp = d.n, stamp(name) retitle() a:redraw() end end, primary = true } } }
	end
	local ok, err = xf.writefile(name, text(d))
	if not ok then return xf.error("Failed to save the document", tostring(err)) end
	d.name, d.stamp, d.saved = name, stamp(name), d.n
	retitle()
	if a then a:redraw() end
	xf.tell("xf9p desktop")
	if done then done() end
end

local function close(i)
	i = i or cur
	local d = docs[i]
	local function drop()
		for j, x in ipairs(docs) do if x == d then table.remove(docs, j) if cur > j or cur > #docs then cur = max(1, cur - 1) end break end end
		if #docs == 0 then quit() end
		retitle()
		a:redraw()
	end
	if not dirty(d) then return drop() end
	xf.ask{ title = "Save Changes", icon = "warning", head = 'Save the changes to "' .. short(d) .. '"?', text = "If you don't save the document, the changes are lost.", buttons = { { "Don't Save", drop }, { "Cancel" }, { "Save", function() save(d, nil, drop) end, primary = true } } }
end

-- The window is gone by the time we hear of it, so ask then, and open it again if need be.
local function closed()
	a = nil
	local l = {}
	for _, d in ipairs(docs) do if dirty(d) then l[#l + 1] = d end end
	if #l == 0 then quit() end
	local names = {}
	for i, d in ipairs(l) do names[i] = short(d) end
	local answered
	local q = xf.ask{ title = "Save Changes", icon = "warning", stay = true, head = "Save the changes before closing?", text = table.concat(names, ", "), buttons = { { "Don't Save", function() answered = true quit() end }, { "Cancel", function() answered = true openwindow() end },
		{ "Save", function() answered = true openwindow() local function nextone() local d = table.remove(l) if not d then quit() end save(d, nil, nextone) end nextone() end, primary = true } } }
	local was = q.closed
	function q.closed() was() after(0, function() if not answered then openwindow() end end) end
end

local function openfile()
	local dir = D().name and D().name:match("^(.*)/") or xf.home
	local s, e, files, w = { sel = 1 }, xf.entry(), nil, nil
	local kinds = dofile(xf.dir .. "/kinds.lua")(xf)
	local function go(d) dir = d files = kinds.list(d, false) if d ~= "/" then table.insert(files, 1, { name = "..", path = d:match("^(.+)/[^/]*$") or "/", dir = true }) end s.sel, s.top = 1, 0 end
	go(dir)
	local function pick(f) if f.dir then go(f.path) else w:close() open(f.path) a:redraw() end end
	w = xf.app{ title = "Open File", size = { 560, 420 }, draw = function(u)
		u:text(12, 20, xf.short(dir), { bold = true, width = u.w - 24 })
		u:rows(10, 38, u.w - 20, u.h - 122, s, { n = #files, row = 24, draw = function(i, x, y, ww, h, on)
			local f = files[i]
			xf.icon(u.c, kinds.icon(f), x + 6, y + 4, 16)
			u:text(x + 28, y + 12, f.name, { width = ww - 130, color = on and theme.ink or nil })
			if not f.dir then u:text(x + ww - 8, y + 12, xf.bytes(f.size), { align = "right", color = on and theme.ink or theme.dim }) end
		end, open = function(i) pick(files[i]) end })
		u:entry(10, u.h - 74, u.w - 20, 28, e, { hint = "Or its name", enter = function(t) if t:match("^[/~]") then w:close() open(t) else w:close() open(dir .. "/" .. t) end a:redraw() end })
		u:button(u.w - 204, u.h - 38, 94, 28, "Cancel", function() w:close() end)
		u:button(u.w - 104, u.h - 38, 94, 28, "Open", function() if e.text ~= "" then e.o.enter(e.text) elseif files[s.sel] then pick(files[s.sel]) end end, { primary = true })
	end, key = function(k)
		if k == "escape" then w:close() return true end
		if k == "up" or k == "down" or k == "pageup" or k == "pagedown" then return xf.rowkey(s, #files, k) end
		if k == "return" and e.text == "" and files[s.sel] then pick(files[s.sel]) return true end
	end }
end

-- ---- find ----

local function search(d, back)
	local q = matchcase and find.text or find.text:lower()
	if q == "" then return false end
	local n = #d.lines
	local y0, x0, y1, x1 = mark(d)
	local y, x = d.y, d.x
	if y0 then if back then y, x = y0, x0 else y, x = y1, x1 end end
	for i = 0, n do
		local at = back and (y - 1 - i) % n + 1 or (y - 1 + i) % n + 1
		local l = matchcase and d.lines[at] or d.lines[at]:lower()
		local s
		if back then
			local lim, p = i == 0 and x or #l + 1, 1
			while true do
				local f = l:find(q, p, true)
				if not f or f + #q - 1 > lim then break end
				s, p = f, f + 1
			end
		else s = l:find(q, i == 0 and x + 1 or 1, true) end
		if s then
			d.my, d.mx, d.y, d.x, d.show = at, s - 1, at, s - 1 + #q, true
			return true
		end
	end
	return false
end
local function replace(d)
	local s = marked(d)
	if s and (s == find.text or not matchcase and s:lower() == find.text:lower()) then insert(d, with.text) end
	return search(d)
end
local function replaceall(d)
	local q = matchcase and find.text or find.text:lower()
	if q == "" then return end
	local t, n = {}, 0
	for y, l in ipairs(d.lines) do
		local low = matchcase and l or l:lower()
		local out, at = {}, 1
		while true do
			local s = low:find(q, at, true)
			if not s then break end
			out[#out + 1] = l:sub(at, s - 1)
			out[#out + 1] = with.text
			at, n = s + #q, n + 1
		end
		out[#out + 1] = l:sub(at)
		t[y] = table.concat(out)
	end
	if n > 0 then change(d, 1, #d.lines, t, min(d.y, #t), 0) end
	a.said = n .. (n == 1 and " occurrence" or " occurrences") .. " replaced"
end

-- ---- colours of code: comments, strings, numbers, and words that are the language's ----

local words = {}
for k, s in pairs{
	c = "auto break case char const continue default do double else enum extern float for goto if inline int long register return short signed sizeof static struct switch typedef union unsigned void volatile while NULL nil bool true false class new delete public private template namespace using",
	go = "break case chan const continue default defer else fallthrough for func go goto if import interface map package range return select struct switch type var nil true false string int error byte bool",
	lua = "and break do else elseif end false for function if in local nil not or repeat return then true until while self",
	py = "and as assert break class continue def del elif else except False finally for from global if import in is lambda None nonlocal not or pass raise return True try while with yield self",
	sh = "if then else elif fi for while until do done case esac in function return exit export local shift set unset echo exec eval trap test",
	rs = "as break const continue crate else enum extern false fn for if impl in let loop match mod move mut pub ref return self static struct super trait true type unsafe use where while",
	js = "async await break case catch class const continue default delete do else export extends false finally for function if import in instanceof let new null of return static super switch this throw true try typeof undefined var void while yield",
	scm = "define lambda let let* letrec if cond else case begin set! use-modules quote list #t #f and or not",
} do local t = {} for w in s:gmatch("%S+") do t[w] = true end words[k] = t end
local langs = { c = "c", h = "c", cc = "c", cpp = "c", hpp = "c", java = "c", go = "go", lua = "lua", py = "py", sh = "sh", bash = "sh", rs = "rs", js = "js", ts = "js", scm = "scm", el = "scm", lisp = "scm" }
local comments = { c = "//", go = "//", rs = "//", js = "//", lua = "--", py = "#", sh = "#", scm = ";" }

local function pieces(l, lang)	-- { text, colour }, ... of a line
	if not lang then return { { l } } end
	local dark = theme.base < "8"
	local kc, sc, cc, nc = dark and "7ab6f0" or "1f5fae", dark and "9fd07e" or "3a8030", theme.dim, dark and "e0a060" or "a8561c"
	local t, at, plain, mark2 = {}, 1, 1, comments[lang]
	local function put(e, s, k)	-- what is before, then s in k
		if e > plain then t[#t + 1] = { l:sub(plain, e - 1) } end
		t[#t + 1] = { s, k }
		plain = e + #s
		at = plain
	end
	while at <= #l do
		local ch = l:sub(at, at)
		if l:sub(at, at + #mark2 - 1) == mark2 and (lang ~= "sh" or at == 1 or l:sub(at - 1, at - 1):match("%s")) then put(at, l:sub(at), cc) break
		elseif ch == '"' or ch == "'" and lang ~= "scm" and lang ~= "rs" or ch == "`" and (lang == "go" or lang == "js") then
			local e = at + 1
			while e <= #l and l:sub(e, e) ~= ch do if l:sub(e, e) == "\\" then e = e + 1 end e = e + 1 end
			put(at, l:sub(at, e), sc)
		elseif ch:match("[%a_#]") then
			local w = l:match("^[%w_#!%*]+", at) or ch
			if lang ~= "scm" then w = l:match("^[%w_]+", at) or ch end
			if words[lang][w] then put(at, w, kc) else at = at + #w end
		elseif ch:match("%d") then put(at, l:match("^[%w%.]+", at), nc)
		else at = at + 1 end
	end
	if plain <= #l then t[#t + 1] = { l:sub(plain) } end
	return t
end

-- ---- the picture ----

local cw, lh, size	-- a letter's width, a line's height
local function measure()
	size = xf.conf["editor.size"]
	cw = textwidth(("0"):rep(100), { size = size, font = theme.mono }) / 100
	lh = floor(size * 1.4 + 0.5)
end
measure()

local function column(l, x)	-- on the screen, in letters, of byte x
	local n, tab = 0, xf.conf["editor.tab"]
	for ch in l:sub(1, x):gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = ch == "\t" and n + tab - n % tab or n + 1 end
	return n
end
local function byteat(l, col)	-- the byte that is nearest to that
	local n, x, tab = 0, 0, xf.conf["editor.tab"]
	for ch in l:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
		local m = ch == "\t" and n + tab - n % tab or n + 1
		if col < (n + m) / 2 then return x end
		n, x = m, x + #ch
	end
	return #l
end

local rows, area = 1, { 0, 0, 0, 0 }
local function at(px, py)
	local d = D()
	local y = max(1, min(#d.lines, d.top + floor((py - area[2]) / lh) + 1))
	return y, byteat(d.lines[y], (px - area[1]) / cw + d.left)
end

local function wordaround(d)
	local l = d.lines[d.y]
	local x0, x1 = d.x, d.x
	while x0 > 0 and l:sub(x0, x0):match("[%w_\128-\255]") do x0 = x0 - 1 end
	while x1 < #l and l:sub(x1 + 1, x1 + 1):match("[%w_\128-\255]") do x1 = x1 + 1 end
	if x1 > x0 then d.my, d.mx, d.x = d.y, x0, x1 end
end

local function stats(d)
	local n, w = 0, 0
	for _, l in ipairs(d.lines) do n = n + #xf.chars(l) + 1 for _ in l:gmatch("%S+") do w = w + 1 end end
	xf.ask{ title = "Statistics", icon = "about", head = short(d), text = ("Lines: %d\nWords: %d\nCharacters: %d"):format(#d.lines, w, n - 1) }
end

local function act(fn) return function() fn(D()) if a then a:redraw() end end end
local function eachline(fn) return act(function(d)
	local y0, x0, y1, x1 = mark(d)
	if not y0 then y0, y1 = d.y, d.y elseif x1 == 0 and y1 > y0 then y1 = y1 - 1 end
	local t = {}
	for y = y0, y1 do t[#t + 1] = d.lines[y] end
	t = fn(t)
	change(d, y0, y1, t, y0 + #t - 1, #t[#t])
	d.my, d.mx = y0, 0
end) end
local indent = eachline(function(t) for i, l in ipairs(t) do t[i] = l ~= "" and "\t" .. l or l end return t end)
local unindent = eachline(function(t) for i, l in ipairs(t) do t[i] = l:gsub("^\t", "", 1) if t[i] == l then t[i] = l:gsub("^ ? ? ? ?", "", 1) end end return t end)

local function selectall(d) d.my, d.mx, d.y, d.x = 1, 0, #d.lines, #d.lines[#d.lines] end
local function editmenu()
	local d = D()
	local m = mark(d) ~= nil
	return { { "Undo", act(function(z) undo(z, z.undo, z.redo) end), icon = "undo", key = "Ctrl+Z", off = #d.undo == 0 }, { "Redo", act(function(z) undo(z, z.redo, z.undo) end), icon = "redo", key = "Ctrl+Y", off = #d.redo == 0 }, "-",
		{ "Cut", act(function(z) if copy(z) then insert(z, "") end end), icon = "cut", key = "Ctrl+X", off = not m }, { "Copy", act(copy), icon = "copy", key = "Ctrl+C", off = not m }, { "Paste", act(paste), icon = "paste", key = "Ctrl+V" },
		{ "Delete", act(function(z) insert(z, "") end), off = not m }, "-", { "Select All", act(selectall), key = "Ctrl+A" }, "-",
		{ "Convert", sub = { { "To Uppercase", act(function(z) local s = marked(z) if s then insert(z, s:upper()) end end), off = not m }, { "To Lowercase", act(function(z) local s = marked(z) if s then insert(z, s:lower()) end end), off = not m }, "-",
			{ "Strip Trailing Spaces", act(function(z) local t = {} for i, l in ipairs(z.lines) do t[i] = l:gsub("%s+$", "") end change(z, 1, #z.lines, t, z.y, min(z.x, #t[z.y])) end) },
			{ "Sort Lines", eachline(function(t) table.sort(t) return t end), off = not m } } },
		{ "Duplicate Line", act(function(z) change(z, z.y, z.y, { z.lines[z.y], z.lines[z.y] }, z.y + 1, z.x) end), key = "Ctrl+D" }, { "Increase Indent", indent }, { "Decrease Indent", unindent } }
end
local function openbar(k) return act(function(d) bar = k local s = marked(d) if k ~= "line" and s and not s:find("\n", 1, true) then xf.setentry(find, s) find.all = true end a.entry = k == "line" and goline or find end) end

local function menus()
	local c = xf.conf
	return {
		{ "File", function() return { { "New", function() adddoc(new()) a:redraw() end, icon = "new", key = "Ctrl+N" }, { "New Window", function() xf.run("mousepad") end }, { "Open...", openfile, icon = "open", key = "Ctrl+O" }, "-",
			{ "Save", act(save), icon = "save", key = "Ctrl+S" }, { "Save As...", act(function(d) local n = d.name d.dir = n and n:match("^(.*)/") d.name = nil d.number = d.number or 1 local q = save(d) d.name = n return q end) },
			{ "Save All", act(function() for _, d in ipairs(docs) do if dirty(d) then save(d) end end end) }, { "Revert", act(function(d) if d.name then local s = xf.readfile(d.name) if s then change(d, 1, #d.lines, new(nil, s).lines, 1, 0) d.saved, d.stamp = d.n, stamp(d.name) retitle() end end end), off = not D().name }, "-",
			{ "Close Tab", function() close() end, key = "Ctrl+W", icon = "close" }, { "Quit", function() a:close() end, key = "Ctrl+Q" } } end },
		{ "Edit", editmenu },
		{ "Search", function() return { { "Find", openbar("find"), icon = "find", key = "Ctrl+F" }, { "Find Next", act(function(d) search(d) end), key = "F3" }, { "Find Previous", act(function(d) search(d, true) end) }, { "Find and Replace...", openbar("replace"), key = "Ctrl+R" }, "-", { "Go to...", openbar("line"), key = "Ctrl+G" } } end },
		{ "View", function() return { { "Line Numbers", function() xf.save("editor.numbers", not c["editor.numbers"]) end, check = c["editor.numbers"] }, { "Auto Indent", function() xf.save("editor.indent", not c["editor.indent"]) end, check = c["editor.indent"] }, "-",
			{ "Larger Text", function() xf.save("editor.size", min(40, c["editor.size"] + 1)) end, icon = "zoom-in", key = "Ctrl++" }, { "Smaller Text", function() xf.save("editor.size", max(8, c["editor.size"] - 1)) end, icon = "zoom-out", key = "Ctrl+-" }, { "Normal Size", function() xf.save("editor.size", nil) end }, "-",
			{ "Tab Width", sub = { { "2", function() xf.save("editor.tab", 2) end, radio = c["editor.tab"] == 2 }, { "4", function() xf.save("editor.tab", 4) end, radio = c["editor.tab"] == 4 }, { "8", function() xf.save("editor.tab", 8) end, radio = c["editor.tab"] == 8 } } } } end },
		{ "Document", function() local t = { { "Statistics...", act(stats) }, { "Line Ending", sub = { { "Unix (LF)", act(function(d) if d.crlf then d.crlf = false versions = versions + 1 d.n = versions retitle() end end), radio = not D().crlf }, { "DOS/Windows (CR LF)", act(function(d) if not d.crlf then d.crlf = true versions = versions + 1 d.n = versions retitle() end end), radio = D().crlf } } }, "-" }
			for i, d in ipairs(docs) do t[#t + 1] = { short(d), function() cur = i retitle() a:redraw() end, radio = i == cur } end return t end },
		{ "Help", function() return { { "Contents", function() xf.ask{ title = "Mousepad", icon = "editor", head = "Keys", text = "shift with the arrows or a click marks, as a drag and two clicks do; ctrl with the arrows goes by words.\nctrl-f find, f3 the next, ctrl-r replace, ctrl-g a line\nctrl-d the line again" } end }, { "About", function() xf.run("settings about") end, icon = "about" } } end },
	}
end

local function draw(u)
	local d, c = D(), u.c
	local y = u:menubar(menus())
	if #docs > 1 then
		local tw = min(190, u.w / #docs)
		for i, q in ipairs(docs) do
			local x = (i - 1) * tw
			u:at(x, y, tw, 27, { click = function() cur = i retitle() end, middle = function() close(i) end })
			c:rect(x, y, tw - 1, 27, { color = i == cur and theme.base or theme.bg })
			if i == cur then c:rect(x, y, tw - 1, 2, { color = theme.accent }) end
			u:text(x + 10, y + 14, (dirty(q) and "*" or "") .. short(q), { width = tw - 36, color = i ~= cur and theme.dim or nil })
			u:button(x + tw - 24, y + 4, 19, 19, "", function() close(i) end, { icon = "close", flat = true, isize = 11 })
		end
		y = y + 27
	end
	local bottom = u.h - 24
	if bar then
		bottom = bottom - (bar == "replace" and 70 or 36)
		local by = bottom + 4
		c:line(0, bottom + 0.5, u.w, bottom + 0.5, { color = theme.border })
		u:button(6, by, 28, 28, "", function() bar = nil end, { icon = "close", flat = true })
		if bar == "line" then
			u:entry(40, by, 160, 28, goline, { hint = "Line number", enter = function(s) local n = tonumber(s) if n then d.y, d.x, d.my, d.show = max(1, min(#d.lines, floor(n))), 0, nil, true end bar = nil end })
		else
			u:entry(40, by, min(300, u.w - 300), 28, find, { hint = "Search for", icon = "find", enter = function() a.said = not search(d) and find.text ~= "" and "Not found" or nil end })
			local x = 46 + min(300, u.w - 300)
			u:button(x, by, 30, 28, "", function() search(d, true) end, { icon = "up" })
			u:button(x + 32, by, 30, 28, "", function() a.said = not search(d) and "Not found" or nil end, { icon = "down" })
			u:check(x + 72, by + 14, "Match case", matchcase, function(v) matchcase = v end)
			if bar == "replace" then
				u:entry(40, by + 33, min(300, u.w - 300), 28, with, { hint = "Replace with", enter = function() replace(d) end })
				u:button(x, by + 33, 84, 28, "Replace", function() replace(d) end)
				u:button(x + 88, by + 33, 100, 28, "Replace All", function() replaceall(d) end)
			end
		end
	end
	-- the text
	c:rect(0, y, u.w, bottom - y, { color = theme.base })
	local digits = #tostring(#d.lines)
	local margin = xf.conf["editor.numbers"] and max(3, digits) * cw + 14 or 6
	rows = max(1, floor((bottom - y - 4) / lh))
	area = { margin + 4, y + 2, u.w - margin - 18, bottom - y }
	local wide = floor(area[3] / cw)
	if d.show then
		if d.y <= d.top then d.top = d.y - 1 elseif d.y > d.top + rows then d.top = d.y - rows end
		local col = column(d.lines[d.y], d.x)
		if col < d.left then d.left = max(0, col - 10) elseif col > d.left + wide - 1 then d.left = col - wide + 10 end
		d.show = nil
	end
	d.top = max(0, min(d.top, #d.lines - rows))
	local function wheel(k, m)
		if m.ctrl then return xf.save("editor.size", max(8, min(40, xf.conf["editor.size"] - k))) end
		d.top = max(0, min(#d.lines - rows, d.top + 3 * k)) a:redraw() end
	local id = "text"
	u:at(0, y, u.w - 13, bottom - y, { wheel = wheel, press = function(px, py, m)
		a.entry, a.dragged = nil, m.shift
		if m.shift and not d.my then d.my, d.mx = d.y, d.x end
		d.y, d.x = at(px, py)
		if not m.shift then d.my, d.mx = d.y, d.x end
	end, drag = function(px, py)
		d.y, d.x = at(px, py)
		if py < y then d.top = max(0, d.top - 1) elseif py > bottom then d.top = d.top + 1 end
		a.dragged = true
		a:redraw()
	end, double = function() wordaround(d) end, click = function() if not a.dragged then d.my = nil end end,
	middle = function(px, py) d.y, d.x = at(px, py) d.my = nil paste(d) end,
	right = function(px, py) if not mark(d) then d.y, d.x = at(px, py) end xf.menu{ p = a, x = px, y = py, items = editmenu() } end }, id)
	if xf.conf["editor.numbers"] then c:rect(0, y, margin, bottom - y, { color = theme.bg }) end
	local y0, x0, y1, x1 = mark(d)
	local lang = d.name and langs[(d.name:match("%.([^%./]+)$") or ""):lower()] or d.lines[1]:match("^#!.*sh") and "sh"
	for i = d.top + 1, min(#d.lines, d.top + rows) do
		local l = d.lines[i]
		local ly = y + 2 + (i - d.top - 1) * lh
		if i == d.y and not a.entry then c:rect(margin, ly, u.w - margin - 13, lh, { color = theme.hover }) end
		if y0 and i >= y0 and i <= y1 then
			local s, e = i == y0 and column(l, x0) or 0, i == y1 and column(l, x1) or column(l, #l) + 1
			s, e = max(0, s - d.left), min(wide + 1, e - d.left)
			if e > s then c:rect(area[1] + s * cw, ly, (e - s) * cw, lh, { color = theme.accent .. "60" }) end
		end
		if xf.conf["editor.numbers"] then c:text(margin - 6, ly + lh / 2, i, { size = size - 1, font = theme.mono, align = "right", color = theme.dim }) end
		local col, tab = 0, xf.conf["editor.tab"]
		-- each piece where it belongs; what is left or right of the window isn't drawn
		for _, p in ipairs(#l < 4000 and pieces(l, lang) or { { l } }) do
			local run, from = {}, col
			local function flush()
				if #run > 0 then
					local s = table.concat(run)
					if s:find("%S") then c:text(area[1] + (from - d.left) * cw, ly + lh / 2, s, { size = size, font = theme.mono, color = p[2] or theme.fg }) end
				end
				run = {}
			end
			for ch in p[1]:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
				if col > d.left + wide then break end
				if ch == "\t" then
					flush()
					col = col + tab - col % tab
					from = col
				else
					if col >= d.left then if #run == 0 then from = col end run[#run + 1] = ch:byte() < 32 and "?" or ch end
					col = col + 1
				end
			end
			flush()
		end
		if i == d.y and not a.entry then
			local k = column(l, d.x) - d.left
			if k >= 0 and k <= wide then c:rect(area[1] + k * cw - 0.5, ly + 1, 1.6, lh - 2, { color = a.focused and theme.fg or theme.dim }) end
		end
	end
	u:scroll(u.w - 13, y, bottom - y, #d.lines, rows, d.top, function(t) d.top = t end)
	c:line(0, u.h - 23.5, u.w, u.h - 23.5, { color = theme.border })
	u:text(10, u.h - 11, a.said or d.name and xf.short(d.name) or "", { width = u.w - 230, color = theme.dim })
	u:text(u.w - 12, u.h - 11, ("%sLine: %d  Column: %d"):format(d.crlf and "CRLF   " or "", d.y, column(d.lines[d.y], d.x) + 1), { align = "right" })
end

local function key(k, m)
	local d = D()
	a.said = nil
	local always = { ["ctrl-s"] = save, ["ctrl-n"] = function() adddoc(new()) end, ["ctrl-o"] = openfile, ["ctrl-w"] = function() close() end, ["ctrl-q"] = function() a:close() end,
		["ctrl-f"] = openbar("find"), ["ctrl-r"] = openbar("replace"), ["ctrl-g"] = openbar("line"), ["ctrl-h"] = openbar("replace"), ["ctrl-0"] = function() xf.save("editor.size", nil) end,
		["ctrl-+"] = function() xf.save("editor.size", min(40, xf.conf["editor.size"] + 1)) end, ["ctrl-="] = function() xf.save("editor.size", min(40, xf.conf["editor.size"] + 1)) end, ["ctrl--"] = function() xf.save("editor.size", max(8, xf.conf["editor.size"] - 1)) end, f3 = function() a.said = not search(d, m.shift) and "Not found" or nil end }
	if always[k] then always[k](d) return true end
	if a.entry then
		if k == "escape" then bar, a.entry = nil, nil return true end
		return false
	end
	local l = d.lines[d.y]
	local y, x = d.y, d.x
	local goes = k == "left" or k == "right" or k == "up" or k == "down" or k == "home" or k == "end" or k == "pageup" or k == "pagedown"
	if goes and m.shift and not d.my then d.my, d.mx = y, x end
	local function unmark() if not m.shift then d.my = nil end end
	local function is(b) return l:sub(b, b):match("[%w_\128-\255]") ~= nil end
	if m.ctrl and k == "home" then y, x = 1, 0
	elseif m.ctrl and k == "end" then y, x = #d.lines, #d.lines[#d.lines]
	elseif m.ctrl and k == "left" and x > 0 then
		while x > 0 and not is(x) do x = x - 1 end
		while x > 0 and is(x) do x = x - 1 end
	elseif m.ctrl and k == "right" and x < #l then
		while x < #l and not is(x + 1) do x = x + 1 end
		while x < #l and is(x + 1) do x = x + 1 end
	elseif k == "left" then if x > 0 then x = before(l, x) elseif y > 1 then y = y - 1 x = #d.lines[y] end
	elseif k == "right" then if x < #l then x = behind(l, x) elseif y < #d.lines then y, x = y + 1, 0 end
	elseif k == "up" or k == "down" or k == "pageup" or k == "pagedown" then
		local col = d.want or column(l, x)
		y = max(1, min(#d.lines, y + ({ up = -1, down = 1, pageup = -rows, pagedown = rows })[k]))
		x = byteat(d.lines[y], col)
		d.y, d.x, d.show, d.want = y, x, true, col
		unmark()
		return true
	elseif k == "home" then local s = #l:match("^%s*") x = x == s and 0 or s
	elseif k == "end" then x = #l
	else y = nil end
	d.want = nil
	if y then
		d.y, d.x, d.show = y, x, true
		unmark()
		return true
	end
	if k == "escape" then d.my = nil bar = nil
	elseif k == "return" then insert(d, "\n" .. (xf.conf["editor.indent"] and l:sub(1, d.x):match("^[ \t]*") or ""))
	elseif k == "tab" and m.shift then unindent()
	elseif k == "tab" then local y0, _, y1 = mark(d) if y0 and y1 > y0 then indent() else insert(d, "\t", "type") end
	elseif k == "backspace" then
		if mark(d) then insert(d, "")
		elseif d.x > 0 then local p = before(l, d.x) change(d, d.y, d.y, { l:sub(1, p) .. l:sub(d.x + 1) }, d.y, p, "type")
		elseif d.y > 1 then local o = d.lines[d.y - 1] change(d, d.y - 1, d.y, { o .. l }, d.y - 1, #o) end
	elseif k == "delete" then
		if mark(d) then insert(d, "")
		elseif d.x < #l then change(d, d.y, d.y, { l:sub(1, d.x) .. l:sub(behind(l, d.x) + 1) }, d.y, d.x, "type")
		elseif d.y < #d.lines then change(d, d.y, d.y + 1, { l .. d.lines[d.y + 1] }, d.y, d.x) end
	elseif k == "ctrl-z" then undo(d, d.undo, d.redo) elseif k == "ctrl-y" then undo(d, d.redo, d.undo)
	elseif k == "ctrl-a" then selectall(d) elseif k == "ctrl-c" then copy(d) elseif k == "ctrl-x" then if copy(d) then insert(d, "") end elseif k == "ctrl-v" then paste(d)
	elseif k == "ctrl-d" then change(d, d.y, d.y, { l, l }, d.y + 1, d.x)
	elseif k == "space" then insert(d, " ", "type")
	elseif k:match("^[\32-\126]$") or k:match("^[\194-\244][\128-\191]+$") then insert(d, k, "type")
	else return false end
	d.show = true
	return true
end

function openwindow()
	titled = title()
	a = xf.app{ title = titled, size = { 740, 540 }, draw = draw, key = key, closed = closed }
end

for _, f in ipairs(arg) do
	f = f:gsub("^file://", "")
	if f:sub(1, 1) ~= "/" and f:sub(1, 1) ~= "~" then f = xf.trim(xf.sh("pwd")) .. "/" .. f end
	open(f)
end
if #docs == 0 then adddoc(new()) end
openwindow()
xf.listen(function(what) if what == "config" then measure() if a then a:redraw() end end end)
