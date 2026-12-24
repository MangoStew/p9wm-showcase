-- xfce4-session: what begins with the desktop, once: the programs of ~/.config/autostart and
-- /etc/xdg/autostart, but those that are switched off in Session and Startup.
local xf = dofile((arg[0]:match("^(.*)/") or ".") .. "/xf.lua")
if not xf.conf["session.autostart"] then quit() end
local off = ";" .. xf.conf["session.off"] .. ";"
for _, a in ipairs(dofile(xf.dir .. "/autostart.lua")(xf)) do
	if a.on and not off:find(";" .. a.id .. ";", 1, true) then xf.launch(a) end
end
quit()
