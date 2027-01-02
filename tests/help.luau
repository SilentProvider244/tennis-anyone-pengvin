-- The overview of the controls with the real ui_kit of VISE: tests/help.sh COUNTER VISE-LIB
local keys, pads, store, loaded, lines = {}, {}, {}, {}, {}
local pressed_last = {}
vise = {
	log = function(t) table.insert(lines, t) end,
	joaat = function(s) return s:find("controls") and s or #s end,
	storage = { get = function(k) return store[k] end, set = function(k, v) store[k] = v end },
	input = { is_down = function(k) return keys[k] == true end, pad_is_down = function(b) return pads[b] == true end, pad_axis = function() return 0 end },
	gameui = { picture_load = function(path, name) if NO_PICTURE then return nil, "gone" end loaded[path] = name return "0x1" end },
	native = { available = function() return false end, call = function() return nil end },
}
limit(1e9) reset()
local UI = require("ui_kit")
limit(120000)
local words = { de = true, get = function(t) return ({ Controls = "Steuerung", Back = "Zurück" })[t] or t end }
local help = require("tennis_help").setup(words, "tennis_anyone/", vise.log)
local n = 0
local function is(a, b, what) n += 1 if a ~= b then error((what or "") .. ": " .. tostring(a) .. " instead of " .. tostring(b), 2) end end
local top = 0
local function tick(k) for _ = 1, k or 3 do reset() UI.tick(1 / 30) top = math.max(top, steps()) end end
local function key(k) keys[k] = true tick(1) keys[k] = nil tick(2) end
local function pad(k) tick(12) pads[k] = true tick(1) pads[k] = nil tick(12) end
local function pictures() -- what is drawn now
	local out = {}
	for _, p in UI.draw.state.record do for _, v in p do if type(v) == "string" and v:find("controls") then table.insert(out, v) end end end
	return out
end
local closed, played = 0, 0
local function open()
	local rows = { UI.action("Spielen", function(menu) played += 1 menu:close() end), UI.choice("Sätze", { "1", "2", "3" }, 1, nil, { id = "sets" }), UI.choice("Modus", { "a", "b" }, 1, nil, { id = "mode" }) }
	help.row(UI, rows)
	local menu = UI.menu("Tennis", rows, { save = "t", blur = false, on_close = function() closed += 1 end })
	UI.focus(menu) tick()
	return menu
end

-- 1. The row is the second one. In, and back with the same settings and without closing the match screen.
local menu = open()
is(menu.rows[2].label, "Steuerung") is(menu.rows[2].kind, "submenu") is(#menu.rows, 4)
menu:set_value("sets", 3) menu:set_value("mode", 2)
key("DOWN") is(menu:current().label, "Steuerung") is(help.shown, false)
key("RETURN") is(help.shown, true, "open") is(menu.is_open, false) is(closed, 0) is(loaded["tennis_anyone/controls-de-keys.png"] ~= nil, true) is(#pictures() > 0, true, "drawn") is(pictures()[1]:find("keys") ~= nil, true)
tick(30) is(help.shown, true, "stays")
key("BACK") is(help.shown, false, "back") is(menu.is_open, true) is(closed, 0) is(UI.busy(), true) is(#pictures(), 0)
is(select(2, menu:value("sets")), 3) is(select(2, menu:value("mode")), 2) is(menu:current().label, "Steuerung")
-- 2. With a controller its buttons are shown, and it changes while the picture is up.
pad("A") is(help.shown, true) is(pictures()[1]:find("pad") ~= nil, true, "pad")
key("UP") is(pictures()[1]:find("keys") ~= nil, true, "keyboard again")
pad("DPAD_UP") is(pictures()[1]:find("pad") ~= nil, true) pad("B") is(help.shown, false) is(closed, 0)
words.de = false key("RETURN") is(pictures()[1]:find("en_keys") ~= nil, true, "English: " .. tostring(pictures()[1])) key("RETURN") is(help.shown, false) words.de = true
-- 3. Play still works, and back on the match screen closes it once.
key("UP") key("RETURN") is(played, 1) is(closed, 1) is(UI.busy(), false)
menu = open() key("BACK") is(closed, 2) is(UI.busy(), false)
-- 4. The match screen goes away while the picture is up (T, the police, a mission): nothing keeps the controls.
menu = open() key("DOWN") key("RETURN") is(help.shown, true) UI.unfocus(menu) is(UI.busy(), true) help.close() tick() is(UI.busy(), false) is(help.shown, false) help.close()
menu = open() is(menu.is_open, true) key("BACK")
-- Another mod opens a menu of its own, and the kit closes everything of ours: the match screen hears of it, once.
menu = open() local before = closed key("DOWN") key("RETURN") is(help.shown, true) UI.close_all() tick() is(closed, before + 1, "the match screen hears of it") is(help.shown, false) is(UI.busy(), false)
-- 5. In the match: a press of C is the camera, held it is the picture, and never during a rally.
local function hold(c, lob, free, ticks) local shown, short for _ = 1, ticks do shown, short = help.hold(c, lob, free, 1 / 30) end return shown, short end
is(hold(true, "Y", true, 3), false) is(select(2, hold(false, "Y", true, 1)), true, "short") is(select(2, hold(false, "Y", true, 1)), false, "once")
is(hold(true, "Y", true, 15), true, "held") is(help.shown, true) is(hold(true, "Y", false, 1), false, "the rally begins") is(hold(true, "Y", true, 30), false, "only after letting go") is(select(2, hold(false, "Y", true, 1)), false, "no camera") is(help.shown, false)
is(select(2, hold(true, "Y", false, 3)), false) is(select(2, hold(false, "Y", false, 1)), true, "the camera in a rally")
pads.Y = true is(hold(false, "Y", true, 15), true, "pad") is(hold(false, false, true, 1), false, "not in a match") pads.Y = nil is(select(2, hold(false, "Y", true, 1)), false)
pads.Y = true hold(false, "Y", true, 3) pads.Y = nil is(select(2, hold(false, "Y", true, 1)), false, "a short Y is no camera")
-- 6. Without the picture there is no row, and no empty screen.
NO_PICTURE = true UI.draw.state.forced = nil
local bare = {} local fake = setmetatable({ draw = { picture = function() return nil end } }, { __index = UI }) help.row(fake, bare) is(#bare, 0) is(help.paint(fake.draw, true), false)
for _, t in lines do assert(not t:find("failed"), t) end
assert(top < 120000) print("help ok", n, "most steps", top)
