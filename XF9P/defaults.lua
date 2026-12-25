-- What the settings are until you change them (~/.config/xf9p/rc, "KEY=VALUE"
-- lines; the Settings Manager writes them). For init.lua and the programs both.
return {
	theme = "Greybird", accent = "", font = "sans", monofont = "monospace", fontsize = 13,

	["wm.border"] = 3, ["wm.title"] = 25, ["wm.buttons"] = "O|SHMC",	-- menu, stick, shade, hide, maximize, close
	["wm.titlealign"] = "center", ["wm.double"] = "maximize",	-- or shade, hide, nothing
	["wm.placement"] = "smart",	-- or center
	["wm.focus"] = "click",	-- or follow: the window that the pointer goes into
	["wm.raise"] = 0,	-- that one comes up after so many ms; 0: it does not
	["wm.tilemove"] = true,	-- dragged to an edge of the screen, it is tiled
	["wm.cyclehidden"] = true, ["wm.cycleall"] = false, ["wm.wrap"] = false, ["wm.opacity"] = 100, ["wm.anim"] = 0,
	["ws.count"] = 4, ["ws.names"] = "",

	["panel.position"] = "top", ["panel.size"] = 28, ["panel.clock"] = "%d %b, %H:%M", ["panel.labels"] = true, ["panel.allworkspaces"] = false,
	["panel.menu"] = "Applications", ["panel.battery"] = true, ["panel.volume"] = true, ["panel.network"] = true, ["panel.clipman"] = true, ["panel.tray"] = true,
	["dock"] = true, ["dock.size"] = 48, ["dock.hide"] = "intelligently",	-- or never, always
	["dock.items"] = "show-desktop | terminal thunar browser appfinder | home",	-- or a desktop file's name: firefox.desktop

	["desk.wallpaper"] = ":xf9p", ["desk.color"] = "2a5f8f", ["desk.style"] = "zoomed",	-- or stretched, none
	["desk.home"] = true, ["desk.filesystem"] = true, ["desk.trash"] = true, ["desk.files"] = true, ["desk.iconsize"] = 48, ["desk.single"] = false,

	["files.view"] = "icons", ["files.hidden"] = false, ["files.single"] = false, ["files.side"] = "places", ["files.sort"] = "name", ["files.zoom"] = 48, ["files.thumbs"] = true,
	["editor.numbers"] = true, ["editor.tab"] = 8, ["editor.indent"] = true, ["editor.size"] = 14,

	["app.terminal"] = "", ["app.browser"] = "", ["app.files"] = "", ["app.editor"] = "",	-- "": ours
	["notify.dnd"] = false, ["power.lock"] = 10, ["session.autostart"] = true, ["session.off"] = "",

	["mouse.speed"] = 0, ["mouse.natural"] = false, ["mouse.scroll"] = 1,
	["touchpad.speed"] = 0, ["touchpad.natural"] = false, ["touchpad.tap"] = true, ["touchpad.scroll"] = 1,
	["display.scale"] = "",	-- "eDP-1 1.5 DP-1 1"

	-- "KEYS COMMAND;KEYS COMMAND": see init.lua for the words
	["keys.commands"] = "alt-f2 appfinder --collapsed;alt-f3 appfinder;alt-f1 menu;ctl-esc menu;super-p display;super-e thunar;super-r appfinder --collapsed;"
		.. "super-t terminal;ctl-alt-t terminal;super-w browser;super-f thunar;ctl-alt-f thunar;ctl-alt-delete logout;ctl-shift-esc taskmanager;ctl-alt-esc xkill;"
		.. "ctl-alt-l lock;super-l lock;super-s screenshooter;super-shift-s screenshooter -r",

	-- the Settings Manager's: page, name, icon, words
	pages = {
		{ "appearance", "Appearance", "appearance", "Customize the look of your desktop" },
		{ "desktop", "Desktop", "desktop", "Set desktop background and menu and icon behavior" },
		{ "panel", "Panel", "panel", "Customize the panel" },
		{ "wm", "Window Manager", "windows", "Configure window behavior and shortcuts" },
		{ "tweaks", "Window Manager Tweaks", "tweaks", "Fine-tune window behavior and effects" },
		{ "workspaces", "Workspaces", "workspaces", "Configure layout, names and margins" },
		{ "display", "Display", "display", "Configure screen settings and layout" },
		{ "keyboard", "Keyboard", "keyboard", "Edit application shortcuts" },
		{ "mouse", "Mouse and Touchpad", "mouse", "Configure pointer device behavior and appearance" },
		{ "notifications", "Notifications", "notification", "Customize how notifications appear on your screen" },
		{ "power", "Power Manager", "power", "Settings for the Xfce Power Manager" },
		{ "session", "Session and Startup", "session", "Customize desktop startup and splash screen" },
		{ "defaults", "Default Applications", "defaults", "Default applications for the various services" },
		{ "editor", "Settings Editor", "registry", "Graphical settings editor for XF9P" },
		{ "about", "About XF9P", "about", "Information about this desktop" },
	},
}
