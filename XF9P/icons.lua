-- XF9P's icons, drawn: each is a list of { path, colour, width }, 24 by 24, the
-- last on top; without a width it is filled. "fg" is the colour asked for.

local paper, edge, fold = "fbfbfb", "8d939a", "d5d9dd"
local blue, dblue, lblue = "4a90d9", "2f6cab", "9cc6ee"
local wood, dwood = "e8b75a", "b98529"
local red, green, dark, grey = "d9534f", "5fa84c", "3b4148", "9aa1a8"

local function page(...)
	return { { "M5 2 H15 L19 6 V22 H5 Z", paper }, { "M5 2 H15 L19 6 V22 H5 Z", edge, 1 }, { "M15 2 V6 H19 Z", fold }, { "M15 2 V6 H19", edge, 1 }, ... }
end
local function folder(...)
	return { { "M2 5 H9 L11 7 H22 V20 H2 Z", dblue }, { "M2 9 H22 V20 H2 Z", blue }, { "M2.5 9.5 H21.5", lblue, 1 }, ... }
end
local function round(k, ...) return { { "M12 2 A10 10 0 1 1 12 22 A10 10 0 1 1 12 2 Z", k }, ... } end
local function screen(...)
	return { { "M2 4 H22 V17 H2 Z", dark }, { "M3.5 5.5 H20.5 V15.5 H3.5 Z", blue }, { "M9 17 H15 L16 21 H8 Z", grey }, ... }
end

return {
	folder = folder(),
	["folder-home"] = folder({ "M12 10.5 L17 14.5 H15.5 V18.5 H8.5 V14.5 H7 Z", "ffffff" }),
	["folder-desktop"] = folder({ "M8 11.5 H16 V17 H8 Z", "ffffff", 1.3 }),
	["folder-documents"] = folder({ "M9 11 H15 M9 13.5 H15 M9 16 H13", "ffffff", 1.3 }),
	["folder-download"] = folder({ "M12 10.5 V17 M9 14.2 L12 17.2 L15 14.2", "ffffff", 1.6 }),
	["folder-music"] = folder({ "M10 17 V11.5 L15 10.5 V16", "ffffff", 1.3 }, { "M8.8 15.8 A1.3 1.3 0 1 1 8.8 18.2 A1.3 1.3 0 1 1 8.8 15.8 Z", "ffffff" }),
	["folder-pictures"] = folder({ "M8 17 L11 13 L13 15 L14.5 13.5 L17 17 Z", "ffffff" }),
	["folder-videos"] = folder({ "M10 11 L15.5 14.2 L10 17.4 Z", "ffffff" }),
	["folder-open"] = folder(),
	home = { { "M4 11 V21 H20 V11 L12 4 Z", paper }, { "M4 11 V21 H20 V11", edge, 1 }, { "M1.5 12 L12 3 L22.5 12", red, 2.2 }, { "M10 21 V14 H14 V21 Z", dwood } },
	trash = { { "M5 7 H19 L17.5 22 H6.5 Z", "b9c0c6" }, { "M4 7 H20 M9.5 6.5 V4 H14.5 V6.5", dark, 1.6 }, { "M9 10 L9.6 19 M12 10 V19 M15 10 L14.4 19", "7d858d", 1.3 } },
	["trash-full"] = { { "M7 7 L9 2 L13 4 L16 1.5 L18 7 Z", paper }, { "M7 7 L9 2 L13 4 L16 1.5 L18 7", edge, 1 }, { "M5 7 H19 L17.5 22 H6.5 Z", "b9c0c6" }, { "M4 7 H20", dark, 1.6 }, { "M9 10 L9.6 19 M12 10 V19 M15 10 L14.4 19", "7d858d", 1.3 } },
	drive = { { "M4 5 H20 L22 15 H2 Z", "c4cad0" }, { "M2 15 H22 V20 H2 Z", "7d858d" }, { "M18 17.5 H20", "8fe07a", 1.8 } },
	usb = { { "M8 2 H16 V8 H8 Z", "c4cad0" }, { "M6 8 H18 V20 A2 2 0 0 1 16 22 H8 A2 2 0 0 1 6 20 Z", dark }, { "M10 4.5 V6 M14 4.5 V6", dark, 1.4 } },
	network = round(blue, { "M2 12 H22 M12 2 V22 M12 2 A14 14 0 0 1 12 22 M12 2 A14 14 0 0 0 12 22", "dcebfa", 1.2 }),
	file = page(),
	text = page({ "M8 9 H16 M8 12 H16 M8 15 H16 M8 18 H13", grey, 1.2 }),
	code = page({ "M10.5 10 L7.5 13.5 L10.5 17 M13.5 10 L16.5 13.5 L13.5 17", dblue, 1.5 }),
	image = { { "M2 4 H22 V20 H2 Z", paper }, { "M2.5 4.5 H21.5 V19.5 H2.5 Z", edge, 1 }, { "M4 6 H20 V18 H4 Z", lblue }, { "M4 18 L10 10 L14 15 L16 13 L20 18 Z", green }, { "M16 7.5 A1.6 1.6 0 1 1 16 10.7 A1.6 1.6 0 1 1 16 7.5 Z", "f7d35c" } },
	audio = page({ "M10 17.5 V10.5 L16 9.3 V16.3", "8a5bb5", 1.5 }, { "M8.6 16 A1.6 1.6 0 1 1 8.6 19.2 A1.6 1.6 0 1 1 8.6 16 Z M14.6 14.8 A1.6 1.6 0 1 1 14.6 18 A1.6 1.6 0 1 1 14.6 14.8 Z", "8a5bb5" }),
	video = { { "M2 4 H22 V20 H2 Z", dark }, { "M4 6 V18 M20 6 V18", "e8eaec", 1.6 }, { "M9.5 8 L16 12 L9.5 16 Z", "e8eaec" } },
	pdf = page({ "M7 12 H17 V18 H7 Z", red }, { "M9 16.5 V13.7 H10.6 V15.2 H9 M12 13.7 V16.3 H13 V13.7 H12 M14.8 16.6 V13.7 H16.3", "ffffff", 0.8 }),
	archive = { { "M3 4 H21 V21 H3 Z", wood }, { "M3 4 H21 V8 H3 Z", dwood }, { "M12 4 V13", paper, 2.4 }, { "M10 12 H14 V16 H10 Z", paper } },
	exec = { { "M2 4 H22 V20 H2 Z", paper }, { "M2 4 H22 V8 H2 Z", dblue }, { "M2.5 4.5 H21.5 V19.5 H2.5 Z", edge, 1 }, { "M12 10 A4 4 0 1 1 12 18 A4 4 0 1 1 12 10 Z", grey }, { "M12 12.5 A1.5 1.5 0 1 1 12 15.5 A1.5 1.5 0 1 1 12 12.5 Z", paper } },
	terminal = { { "M2 3 H22 V21 H2 Z", "23272b" }, { "M2.5 3.5 H21.5 V20.5 H2.5 Z", grey, 1 }, { "M6 8 L10 11.5 L6 15 M11.5 15.5 H17", "e8eaec", 1.7 } },
	web = round("3f87d6", { "M5 6 L10 5 L12 9 L9 12 L10 17 L7 18 L3.5 12 Z M14 4 L19 7 L20.5 12 L17 15 L14 11 Z", "7cc36a" }),
	mail = { { "M2 5 H22 V19 H2 Z", paper }, { "M2.5 5.5 H21.5 V18.5 H2.5 Z", edge, 1 }, { "M2.5 6 L12 14 L21.5 6", dblue, 1.6 } },
	search = { { "M10 3 A7 7 0 1 1 10 17 A7 7 0 1 1 10 3 Z", "dcebfa" }, { "M10 3 A7 7 0 1 1 10 17 A7 7 0 1 1 10 3 Z", dark, 2 }, { "M15.3 15.3 L21 21", dwood, 3 } },
	settings = { { "M3 3 H21 V21 H3 Z", "e3e7ea" }, { "M3.5 3.5 H20.5 V20.5 H3.5 Z", edge, 1 }, { "M8 6 V18 M12 6 V18 M16 6 V18", grey, 1.6 }, { "M6 8 H10 V11 H6 Z M10 13 H14 V16 H10 Z M14 7 H18 V10 H14 Z", blue } },
	appearance = { { "M2 4 H22 V20 H2 Z", paper }, { "M2.5 4.5 H21.5 V19.5 H2.5 Z", edge, 1 }, { "M4 6 H9 V18 H4 Z", red }, { "M9 6 H14.5 V18 H9 Z", wood }, { "M14.5 6 H20 V18 H14.5 Z", blue } },
	windows = { { "M2 3 H17 V15 H2 Z", grey }, { "M6 8 H22 V21 H6 Z", paper }, { "M6 8 H22 V12 H6 Z", dblue }, { "M6.5 8.5 H21.5 V20.5 H6.5 Z", dark, 1 } },
	tweaks = { { "M2 3 H22 V18 H2 Z", paper }, { "M2 3 H22 V7 H2 Z", dblue }, { "M2.5 3.5 H21.5 V17.5 H2.5 Z", dark, 1 }, { "M21 11 L13 19 L10 22 L9 18 Z", wood } },
	workspaces = { { "M2 4 H11 V11 H2 Z", blue }, { "M13 4 H22 V11 H13 Z M2 13 H11 V20 H2 Z M13 13 H22 V20 H13 Z", grey } },
	desktop = screen({ "M5 7 H8 V10 H5 Z M5 11.5 H8 V14.5 H5 Z", "ffffff" }),
	display = screen(),
	panel = { { "M2 4 H22 V20 H2 Z", blue }, { "M2 4 H22 V8 H2 Z", dark }, { "M4 6 H8 M18 6 H20", "ffffff", 1.4 }, { "M7 16 H17 V20 H7 Z", dark } },
	keyboard = { { "M1 7 H23 V19 H1 Z", "d5d9dd" }, { "M1.5 7.5 H22.5 V18.5 H1.5 Z", edge, 1 }, { "M4 10.5 H20 M4 13 H20", dark, 1.4 }, { "M7 16 H17", dark, 1.4 } },
	mouse = { { "M12 2 A6 6 0 0 1 18 8 V16 A6 6 0 0 1 6 16 V8 A6 6 0 0 1 12 2 Z", "d5d9dd" }, { "M12 2 A6 6 0 0 1 18 8 V16 A6 6 0 0 1 6 16 V8 A6 6 0 0 1 12 2 Z M6 10 H18 M12 2 V10", dark, 1.2 } },
	notification = { { "M12 3 A6 6 0 0 1 18 9 V15 L20 18 H4 L6 15 V9 A6 6 0 0 1 12 3 Z", "f0c24b" }, { "M10 19.5 A2 2 0 0 0 14 19.5 Z", dwood } },
	power = { { "M7 5 H17 V22 H7 Z", dark }, { "M10 2.5 H14 V5 H10 Z", grey }, { "M8.5 11 H15.5 V20.5 H8.5 Z", "7cc36a" }, { "M8.5 7 H15.5 V11 H8.5 Z", "5a626a" } },
	session = round(blue, { "M12 6 V12 L16 14.5", "ffffff", 2 }),
	defaults = round(green, { "M7 12.5 L10.7 16 L17 8.5", "ffffff", 2.4 }),
	editor = { { "M3 3 H18 V21 H3 Z", paper }, { "M3.5 3.5 H17.5 V20.5 H3.5 Z", edge, 1 }, { "M6 7 H15 M6 10 H15 M6 13 H11", grey, 1.2 }, { "M21.5 8 L12 17.5 L10.5 20 L13.3 19 L22.8 9.6 Z", wood } },
	registry = { { "M3 3 H21 V21 H3 Z", paper }, { "M3.5 3.5 H20.5 V20.5 H3.5 Z M3.5 8 H20.5 M3.5 12 H20.5 M3.5 16 H20.5 M10 3.5 V20.5", edge, 1 }, { "M4 4 H20 V7.5 H4 Z", dblue } },
	viewer = { { "M2 3 H22 V17 H2 Z", lblue }, { "M2 17 L9 8 L13 13 L16 10 L22 17 Z", green }, { "M2.5 3.5 H21.5 V16.5 H2.5 Z", dark, 1 }, { "M15 12 A4 4 0 1 1 15 20 A4 4 0 1 1 15 12 Z", "ffffffa0" }, { "M15 12 A4 4 0 1 1 15 20 A4 4 0 1 1 15 12 Z M18 19 L21 22", dark, 1.7 } },
	tasks = { { "M2 3 H22 V21 H2 Z", "23272b" }, { "M4 16 L8 12 L11 14 L15 7 L20 11", "8fe07a", 1.7 }, { "M2.5 3.5 H21.5 V20.5 H2.5 Z", grey, 1 } },
	camera = { { "M2 7 H7 L9 4 H15 L17 7 H22 V20 H2 Z", dark }, { "M12 9 A4.2 4.2 0 1 1 12 17.4 A4.2 4.2 0 1 1 12 9 Z", lblue }, { "M12 9 A4.2 4.2 0 1 1 12 17.4 A4.2 4.2 0 1 1 12 9 Z", "ffffff", 1.4 } },
	media = round("8a5bb5", { "M9.5 7 L17 12 L9.5 17 Z", "ffffff" }),
	run = { { "M12 2 A10 10 0 1 1 12 22 A10 10 0 1 1 12 2 Z", grey }, { "M12 7.5 A4.5 4.5 0 1 1 12 16.5 A4.5 4.5 0 1 1 12 7.5 Z", paper }, { "M12 2 V5 M12 19 V22 M2 12 H5 M19 12 H22 M5 5 L7 7 M17 17 L19 19 M5 19 L7 17 M17 7 L19 5", dark, 2 } },
	apps = { { "M4 4 H10 V10 H4 Z", blue }, { "M14 4 H20 V10 H14 Z", green }, { "M4 14 H10 V20 H4 Z", wood }, { "M14 14 H20 V20 H14 Z", red } },
	development = { { "M14.5 3 A5.5 5.5 0 0 0 9.5 10.5 L3 17 L7 21 L13.5 14.5 A5.5 5.5 0 0 0 21 9 L17.5 11 L13.5 9.5 L13.5 6 Z", grey }, { "M5.5 18.5 L6 18", dark, 2 } },
	graphics = { { "M12 3 A9 9 0 1 0 12 21 C15 21 13 17 15 16 C17 15 21 17 21 12 A9 9 0 0 0 12 3 Z", wood }, { "M8 8 A1.4 1.4 0 1 1 8 10.8 A1.4 1.4 0 1 1 8 8 Z", red }, { "M14 6 A1.4 1.4 0 1 1 14 8.8 A1.4 1.4 0 1 1 14 6 Z", blue }, { "M7 13 A1.4 1.4 0 1 1 7 15.8 A1.4 1.4 0 1 1 7 13 Z", green } },
	games = { { "M7 7 H17 A5 5 0 0 1 22 13 V17 A2.5 2.5 0 0 1 17.5 18.5 L15.5 15.5 H8.5 L6.5 18.5 A2.5 2.5 0 0 1 2 17 V13 A5 5 0 0 1 7 7 Z", dark }, { "M7.5 9 V13.5 M5.2 11.2 H9.8", "ffffff", 1.4 }, { "M16.5 9.8 A1.2 1.2 0 1 1 16.5 12.2 A1.2 1.2 0 1 1 16.5 9.8 Z", red } },
	office = { { "M5 2 H19 V22 H5 Z", paper }, { "M5.5 2.5 H18.5 V21.5 H5.5 Z", edge, 1 }, { "M8 17 V12 M11 17 V8 M14 17 V10 M17 17 V6", green, 1.8 } },
	about = round(blue, { "M12 10.5 V17.5", "ffffff", 2.4 }, { "M12 5.6 A1.4 1.4 0 1 1 12 8.4 A1.4 1.4 0 1 1 12 5.6 Z", "ffffff" }),
	warning = { { "M12 2.5 L23 21.5 H1 Z", "f0b83b" }, { "M12 9 V15", dark, 2.2 }, { "M12 17 A1.2 1.2 0 1 1 12 19.4 A1.2 1.2 0 1 1 12 17 Z", dark } },
	question = round(blue, { "M8.8 9.3 A3.2 3.2 0 1 1 12 12.5 V14.5", "ffffff", 2 }, { "M12 16.4 A1.2 1.2 0 1 1 12 18.8 A1.2 1.2 0 1 1 12 16.4 Z", "ffffff" }),
	-- the mouse, and Glenda's ears
	xfce = { { "M3 14 C3 9 8 8 11 9 C12 5 14 2 16 2.5 C17.5 3 16.5 6.5 15.5 8.5 C18 5.5 20.5 4.5 21.5 5.8 C22.4 7.2 20 9.5 18 11 C20 12.5 21 14.5 20.5 16 C20 18.5 16 20 11 20 C6 20 3 18 3 14 Z", "fg" }, { "M17.2 13.2 A1 1 0 1 1 17.2 15.2 A1 1 0 1 1 17.2 13.2 Z", "bg" }, { "M3.5 16 C1 17 1 21 4.5 21.5 H9", "fg", 1.4 } },

	-- plain ones, in one colour
	lock = { { "M7 11 V7.5 A5 5 0 0 1 17 7.5 V11", "fg", 2 }, { "M5 11 H19 V21 H5 Z", "fg" } },
	logout = { { "M10 21 H4 V3 H10 M15 7 L20 12 L15 17 M20 12 H9", "fg", 2 } },
	restart = { { "M20 13 A8 8 0 1 1 17.7 6.3 L20 8.5 M20 3.5 V8.5 H15", "fg", 2 } },
	shutdown = { { "M12 3 V12 M17.7 6.3 A8 8 0 1 1 6.3 6.3", "fg", 2 } },
	suspend = { { "M21 13 A9 9 0 1 1 11 3 A7 7 0 0 0 21 13 Z", "fg", 2 } },
	hibernate = { { "M12 2 V22 M3.5 7 L20.5 17 M3.5 17 L20.5 7", "fg", 1.8 } },
	switch = { { "M9 4 A3.5 3.5 0 1 1 9 11 A3.5 3.5 0 1 1 9 4 Z M3 20 C3 15 6 13.5 9 13.5 C12 13.5 15 15 15 20 M17 8 H22 M19.5 5.5 L22 8 L19.5 10.5", "fg", 1.8 } },
	back = { { "M14.5 5 L8 12 L14.5 19", "fg", 2.2 } }, forward = { { "M9.5 5 L16 12 L9.5 19", "fg", 2.2 } },
	up = { { "M5 14.5 L12 8 L19 14.5", "fg", 2.2 } }, down = { { "M5 9.5 L12 16 L19 9.5", "fg", 2.2 } },
	["go-home"] = { { "M3 12 L12 4 L21 12 M6 10 V20 H18 V10", "fg", 2 } },
	close = { { "M6 6 L18 18 M18 6 L6 18", "fg", 2.2 } }, maximize = { { "M5.5 5.5 H18.5 V18.5 H5.5 Z", "fg", 2 } },
	restore = { { "M4.5 8.5 H15.5 V19.5 H4.5 Z M8.5 8 V4.5 H19.5 V15.5 H16", "fg", 1.8 } },
	minimize = { { "M5.5 17.5 H18.5", "fg", 2.4 } }, shade = { { "M5.5 6 H18.5 M7 17 L12 12 L17 17", "fg", 2 } },
	unshade = { { "M5.5 6 H18.5 M7 11.5 L12 16.5 L17 11.5", "fg", 2 } },
	stick = { { "M12 8.5 A3.5 3.5 0 1 1 12 15.5 A3.5 3.5 0 1 1 12 8.5 Z", "fg" } }, unstick = { { "M12 8.5 A3.5 3.5 0 1 1 12 15.5 A3.5 3.5 0 1 1 12 8.5 Z", "fg", 1.8 } },
	menu = { { "M7 10 L12 15 L17 10", "fg", 2.2 } }, plus = { { "M12 5 V19 M5 12 H19", "fg", 2 } }, minus = { { "M5 12 H19", "fg", 2 } },
	check = { { "M5 12.5 L10 17.5 L19 7", "fg", 2.4 } }, save = { { "M4 4 H17 L20 7 V20 H4 Z M8 4 V9 H15 V4 M7 20 V13 H17 V20", "fg", 1.7 } },
	open = { { "M3 19 V5 H9 L11 7 H19 V10 M3 19 L6 10 H22 L19 19 Z", "fg", 1.7 } }, new = { { "M6 3 H14 L18 7 V21 H6 Z M12 10 V17 M8.5 13.5 H15.5", "fg", 1.7 } },
	undo = { { "M8 5 L4 9 L8 13 M4 9 H14 A5 5 0 0 1 14 19 H9", "fg", 1.9 } }, redo = { { "M16 5 L20 9 L16 13 M20 9 H10 A5 5 0 0 0 10 19 H15", "fg", 1.9 } },
	cut = { { "M8 16 L18 4 M16 16 L6 4 M6.5 15.5 A2.5 2.5 0 1 1 6.5 20.5 A2.5 2.5 0 1 1 6.5 15.5 Z M17.5 15.5 A2.5 2.5 0 1 1 17.5 20.5 A2.5 2.5 0 1 1 17.5 15.5 Z", "fg", 1.6 } },
	copy = { { "M4 4 H14 V16 H4 Z M14 8 H20 V20 H10 V16", "fg", 1.7 } }, paste = { { "M5 5 H19 V21 H5 Z M9 3 H15 V7 H9 Z M9 12 H15 M9 16 H15", "fg", 1.7 } },
	find = { { "M10 4 A6 6 0 1 1 10 16 A6 6 0 1 1 10 4 Z M14.5 14.5 L20 20", "fg", 2 } },
	["zoom-in"] = { { "M10 4 A6 6 0 1 1 10 16 A6 6 0 1 1 10 4 Z M14.5 14.5 L20 20 M10 7.5 V12.5 M7.5 10 H12.5", "fg", 1.8 } },
	["zoom-out"] = { { "M10 4 A6 6 0 1 1 10 16 A6 6 0 1 1 10 4 Z M14.5 14.5 L20 20 M7.5 10 H12.5", "fg", 1.8 } },
	["zoom-fit"] = { { "M4 9 V4 H9 M15 4 H20 V9 M20 15 V20 H15 M9 20 H4 V15", "fg", 1.9 } }, ["zoom-1"] = { { "M4 5 H20 V19 H4 Z M9 9 V15 M15 9 V15", "fg", 1.8 } },
	fullscreen = { { "M4 9 V4 H9 M15 4 H20 V9 M20 15 V20 H15 M9 20 H4 V15 M4 4 L9 9 M20 4 L15 9 M20 20 L15 15 M4 20 L9 15", "fg", 1.6 } },
	["rotate-left"] = { { "M4 11 A8 8 0 1 1 6.3 17.7 M4 5 V11 H10", "fg", 1.9 } }, ["rotate-right"] = { { "M20 11 A8 8 0 1 0 17.7 17.7 M20 5 V11 H14", "fg", 1.9 } },
	play = { { "M8 5 L19 12 L8 19 Z", "fg" } }, pause = { { "M7 5 H10 V19 H7 Z M14 5 H17 V19 H14 Z", "fg" } },
	["show-desktop"] = { { "M3 4 H21 V18 H3 Z M3 14.5 H21", "fg", 1.8 }, { "M8 21 H16", "fg", 1.8 } },
	bell = { { "M12 4 A5.5 5.5 0 0 1 17.5 9.5 V14.5 L19.5 17.5 H4.5 L6.5 14.5 V9.5 A5.5 5.5 0 0 1 12 4 Z M10 20 H14", "fg", 1.8 } },
	["bell-off"] = { { "M12 4 A5.5 5.5 0 0 1 17.5 9.5 V14.5 L19.5 17.5 H4.5 L6.5 14.5 V9.5 A5.5 5.5 0 0 1 12 4 Z M10 20 H14 M4 4 L20 21", "fg", 1.8 } },
	volume = { { "M4 9 H8 L13 5 V19 L8 15 H4 Z", "fg" }, { "M16 9 A4 4 0 0 1 16 15 M18.5 6.5 A8 8 0 0 1 18.5 17.5", "fg", 1.8 } },
	["volume-low"] = { { "M4 9 H8 L13 5 V19 L8 15 H4 Z", "fg" }, { "M16 9 A4 4 0 0 1 16 15", "fg", 1.8 } },
	["volume-off"] = { { "M4 9 H8 L13 5 V19 L8 15 H4 Z", "fg" }, { "M16 9.5 L21 14.5 M21 9.5 L16 14.5", "fg", 1.8 } },
	wired = { { "M9 3 H15 V8 H9 Z M3 16 H9 V21 H3 Z M15 16 H21 V21 H15 Z M12 8 V12 M6 16 V12 H18 V16", "fg", 1.7 } },
	wifi = { { "M2.5 9.5 A13.5 13.5 0 0 1 21.5 9.5 M5.8 13 A8.8 8.8 0 0 1 18.2 13 M9 16.4 A4.3 4.3 0 0 1 15 16.4", "fg", 1.9 }, { "M12 17.6 A1.5 1.5 0 1 1 12 20.6 A1.5 1.5 0 1 1 12 17.6 Z", "fg" } },
	offline = { { "M2.5 9.5 A13.5 13.5 0 0 1 21.5 9.5 M5.8 13 A8.8 8.8 0 0 1 18.2 13 M4 20 L20 4", "fg", 1.9 } },
	brightness = { { "M12 8 A4 4 0 1 1 12 16 A4 4 0 1 1 12 8 M12 2 V4 M12 20 V22 M2 12 H4 M20 12 H22 M5 5 L6.4 6.4 M17.6 17.6 L19 19 M5 19 L6.4 17.6 M17.6 6.4 L19 5", "fg", 1.8 } },
	clipboard = { { "M5 5 H19 V21 H5 Z M9 3 H15 V7 H9 Z", "fg", 1.8 } },
	list = { { "M4 6 H20 M4 12 H20 M4 18 H20", "fg", 2 } }, grid = { { "M4 4 H10 V10 H4 Z M14 4 H20 V10 H14 Z M4 14 H10 V20 H4 Z M14 14 H20 V20 H14 Z", "fg", 1.7 } },
	user = { { "M12 3 A4.5 4.5 0 1 1 12 12 A4.5 4.5 0 1 1 12 3 Z M3.5 21 C3.5 16 7 14 12 14 C17 14 20.5 16 20.5 21 Z", "fg" } },
}
