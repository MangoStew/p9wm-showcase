-- xfce4-session-logout: log out, restart, shut down, suspend, hibernate.
--	p9ui logout.lua [--ask] [logout | restart | shutdown | suspend | hibernate]
-- By loginctl or, without a logind, by sudo, which then has to allow it (p9ui :power says how).
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
local ask, only
for _, a in ipairs(arg) do if a == "--ask" then ask = true else only = a end end

local function system(verb, plain)
	return function()
		local out = xf.sh("if command -v loginctl >/dev/null; then loginctl " .. verb .. "; else " .. plain .. "; fi && echo ok", true)
		if out:match("ok%s*$") then quit() end
		xf.error("Failed to " .. verb, xf.trim(out))
	end
end
local function logout()
	xf.tell("xf9p quit")
	if not pcall(wm.write, "session/ctl", "logout") then pcall(wm.write, "ctl", "quit") end
	quit()
end
local actions = {
	{ "logout", "Log Out", "logout", logout },
	{ "restart", "Restart", "restart", system("reboot", "sudo -n reboot") },
	{ "shutdown", "Shut Down", "shutdown", system("poweroff", "sudo -n poweroff") },
	{ "suspend", "Suspend", "suspend", system("suspend", "echo mem | sudo -n tee /sys/power/state >/dev/null") },
	{ "hibernate", "Hibernate", "hibernate", system("hibernate", "echo disk | sudo -n tee /sys/power/state >/dev/null") },
}

if only then
	for _, a in ipairs(actions) do
		if a[1] == only then
			if not ask then
				a[4]()
				return
			end
			xf.ask{ title = a[2], icon = "question", head = "Are you sure you want to " .. a[2]:lower() .. "?", text = "Programs that are open are ended, and what isn't saved is lost.",
				buttons = { { "Cancel" }, { a[2], a[4], primary = true } } }
			return
		end
	end
end

-- The whole monitor goes dark, as with Xfce's
local o = xf.output()
local W, H = 420, 250
local p = panel{ size = { 0, 0 }, output = o.name, reserve = -1, keyboard = true }
local sel = 1
local function place(i)	-- three above, two below
	local x0, y0 = (p.w - W) / 2, (p.h - H) / 2
	if i <= 3 then return x0 + 20 + (i - 1) * 130, y0 + 56, 120, 64 end
	return x0 + 85 + (i - 4) * 130, y0 + 130, 120, 64
end
function p.draw(c)
	local x0, y0 = (p.w - W) / 2, (p.h - H) / 2
	c:rect(0, 0, p.w, p.h, { color = "00000090" })
	c:rect(x0, y0, W, H, { radius = 5, color = theme.bg, click = "box" })
	c:rect(x0, y0, W, H, { radius = 5, color = theme.border, border = 1 })
	c:text(p.w / 2, y0 + 28, "Log out " .. (os.getenv("USER") or ""), { size = theme.size + 4, font = theme.bold, align = "center" })
	for i, a in ipairs(actions) do
		local x, y, w, h = place(i)
		c:rect(x, y, w, h, { radius = 3, color = i == sel and theme.accent or theme.button, click = "a" .. i })
		c:rect(x, y, w, h, { radius = 3, color = theme.border, border = 1 })
		local ink = i == sel and theme.ink or theme.fg
		xf.icon(c, a[3], x + w / 2 - 12, y + 9, 24, ink)
		c:text(x + w / 2, y + 48, a[2], { size = theme.size, align = "center", color = ink })
	end
	local x, y = x0 + W - 106, y0 + H - 42
	c:rect(x, y, 90, 28, { radius = 3, color = theme.button, click = "cancel" })
	c:rect(x, y, 90, 28, { radius = 3, color = p.over == "cancel" and theme.accent or theme.border, border = 1 })
	c:text(x + 45, y + 14, "Cancel", { size = theme.size, align = "center" })
end
local function choose(i) after(0, function() end) p:close() actions[i][4]() end
function p.enter(name) local i = tonumber(name:match("^a(%d)$")) if i then sel = i end p:redraw() end
function p.leave() p:redraw() end
function p.click(name)
	local i = tonumber(name:match("^a(%d)$"))
	if i then choose(i) elseif name ~= "box" then quit() end
end
function p.key(k)
	if k == "escape" then quit()
	elseif k == "right" or k == "tab" or k == "down" then sel = sel % #actions + 1 p:redraw()
	elseif k == "left" or k == "up" then sel = (sel - 2) % #actions + 1 p:redraw()
	elseif k == "return" or k == "space" then choose(sel) end
end
