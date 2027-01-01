-- The whole script in a small stand-in for the game: the match screen in German, a match, and the number of steps of every call (VISE stops at 120000).
local function H(n) return n .. string.rep("x", 16 - #n) end
local E, ME, now, queue, calls, unknown = {}, H("me"), 0, {}, {}, {}
E[ME] = { p = { 100, 100, 11 }, yaw = 0, m = "ME" }
local made = 0
local N = setmetatable({}, { __index = function(_, k) unknown[k] = true return nil end })
local function e(f) return function(h, ...) local x = E[h] if x then return f(x, ...) end end end
N["PLAYER::PLAYER_PED_ID"] = function() return ME end
N["PLAYER::GET_PLAYER_WANTED_LEVEL"] = function() return 0 end
N["PLAYER::_GET_PLAYER_CHARACTER_HASH"] = function() return 0x072B3FF4 end
N["MISC::GET_GAME_TIMER"] = function() return math.floor(now * 1000) end
N["LOCALIZATION::GET_CURRENT_LANGUAGE"] = function() return 5 end
N["ENTITY::DOES_ENTITY_EXIST"] = function(h) return E[h] ~= nil end
N["ENTITY::IS_ENTITY_DEAD"] = function() return false end
N["PED::GET_VEHICLE_PED_IS_USING"] = function() return string.rep("\0", 16) end
N["VISE::_IS_MISSION_ACTIVE"] = function() return false end
N["ENTITY::GET_ENTITY_COORDS"] = e(function(x) return x.p[1], x.p[2], x.p[3] end)
N["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"] = e(function(x, a, b, c) assert(a == a and b == b and c == c) x.p = { a, b, c } end)
N["ENTITY::SET_ENTITY_COORDS"] = N["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"]
N["ENTITY::GET_ENTITY_HEADING"] = e(function(x) return x.yaw end)
N["ENTITY::SET_ENTITY_HEADING"] = e(function(x, y) assert(y == y) x.yaw = y end)
N["ENTITY::GET_ENTITY_FORWARD_VECTOR"] = e(function(x) return -math.sin(x.yaw), math.cos(x.yaw), 0 end)
N["ENTITY::GET_ENTITY_MODEL"] = e(function(x) return x.m end)
N["ENTITY::GET_ENTITY_VELOCITY"] = function() return 0, 0, 0 end
N["ENTITY::GET_ENTITY_SPEED"] = function() return 0 end
N["ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS"] = e(function(x, a, b, c) local s, k = math.sin(x.yaw), math.cos(x.yaw) return x.p[1] + a * k - b * s, x.p[2] + a * s + b * k, x.p[3] + c end)
N["ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE"] = e(function(x) return x.p[1], x.p[2], x.p[3] end)
N["PED::GET_PED_BONE_COORDS"] = N["ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE"]
N["PED::GET_PED_BONE_INDEX"] = function() return 9 end
N["CAMERA::GET_GAMEPLAY_CAM_COORD"] = function() return 100, 90, 14 end
N["CAMERA::GET_GAMEPLAY_CAM_ROT"] = function() return 0, 0, 0 end
N["CAMERA::GET_FINAL_RENDERED_CAM_COORD"] = N["CAMERA::GET_GAMEPLAY_CAM_COORD"]
N["CAMERA::CREATE_CAMERA_WITH_PARAMS"] = function() return 7 end
N["CLOCK::GET_CLOCK_HOURS"] = function() return 12 end
N["CLOCK::GET_CLOCK_MINUTES"] = function() return 0 end
N["MISC::_GET_RAIN_PUDDLE_LEVEL"] = function() return 0 end
N["MISC::GET_RAIN_LEVEL"] = function() return 0 end
N["MISC::GET_MODEL_DIMENSIONS"] = function(_, a, b) for i, v in { 6.4, 0.1, 0.5 } do buffer.writef32(a, i * 4 - 4, -v) buffer.writef32(b, i * 4 - 4, v) end end
N["GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD"] = function(_, _, _, a, b) buffer.writef32(a, 0, 0.5) buffer.writef32(b, 0, 0.5) return true end
N["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"] = function(_, _, _, a) buffer.writef32(a, 0, 10) return true end
N["PATH::IS_POINT_ON_ROAD"] = function() return false end
local ray
N["SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE"] = function(...) ray = { ... } return 5 end
N["SHAPETEST::GET_SHAPE_TEST_RESULT"] = function(_, hit, at, up) if ray[6] < 10 and ray[3] >= 10 then local t = (ray[3] - 10) / (ray[3] - ray[6]) buffer.writeu32(hit, 0, 1)
	for i = 1, 3 do buffer.writef32(at, i * 4 - 4, ray[i] + (ray[i + 3] - ray[i]) * t) end buffer.writef32(up, 8, 1) end return 2 end
local function spawn(k) return function(m, x, y, z, w) table.insert(queue, { p = { x, y, z }, yaw = type(w) == "number" and w or 0, m = m, k = k }) return 1 end end
N["VISE::_CREATE_PED"], N["VISE::_CREATE_OBJECT"] = spawn("ped"), spawn("obj")
local function near(kind) return function(x, y, z, r, m) for h, o in E do if o.k == kind and (o.p[1] - x) ^ 2 + (o.p[2] - y) ^ 2 < r * r and (m == nil or kind == "ped" or o.m == m) then return h end end return string.rep("\0", 16) end end
N["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"] = near("obj")
N["PED::GET_CLOSEST_PED"] = function(x, y, _, r, _, _, out) for h, o in E do if o.k == "ped" and (o.p[1] - x) ^ 2 + (o.p[2] - y) ^ 2 < r * r then buffer.writestring(out, 0, h) return true end end return false end
N["WEAPON::GET_SELECTED_PED_WEAPON"] = function() return 0x7B806ACE end
N["WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX"] = function() return ME end
N["WEAPON::HAS_PED_GOT_WEAPON"] = function() return true end
N["WEAPON::IS_PED_CARRYING_WEAPON"] = function() return true end
N["PED::GET_PED_NEARBY_PEDS"] = function(_, b) buffer.writeu32(b, 0, 0x1000) return 1 end
local ticks, shown, store, hit = {}, {}, {}, {}
local function see(t) if t and not shown[t] then shown[t] = true if SHOW then print("  " .. t) end end end
vise = { log = function(t) if t:find("error") or LOG then print("LOG", t) ERR = ERR or t:find("error") and t end end, joaat = function(s) return s == "de" and 5 or #s * 7919 end, mm3_64 = function(s) return "0X" .. s:upper() end, mm = function(s) return "0X" .. s:upper() end,
	native = { available = function() return true end, handle_valid = function(h) return E[h] ~= nil end, call = function(n, sig, ...)
		local want = 0 for t in sig:match("^(.-)%->"):gmatch("[^,]+") do want += t:match("^v3") and 3 or 1 end
		assert(want == select("#", ...), n .. " Angaben " .. select("#", ...) .. " statt " .. want) calls[n] = (calls[n] or 0) + 1 local f = N[n] if f then return f(...) end end },
	memory = { read = function(_, s) local b = buffer.create(s) local i = 0 for h, o in E do if o.k == "ped" and (i + 1) * 16 <= s and s > 16 then buffer.writestring(b, i * 16, h) i += 1 end end if s <= 16 then local c = 0 for _, o in E do if o.k == "ped" then c += 1 end end buffer.writeu32(b, 8, c) end return b end },
	storage = { get = function(k) return store[k] end, set = function(k, v) store[k] = v return true end },
	anim = { play = function() return true end, stop = function() end, request_dict = function() end, has_dict_loaded = function() return true end, ik_flags = function() return 0 end },
	audio = { play_at = function() return 1 end, listener = function() return 0, 0, 0 end },
	subtitle = { show = see }, gameui = { notice = function(_, _, t) see(t) return 1 end, cancel = function() end },
	events = { emit = function() end, on = function() end },
	ui = { on_hud = function(f) HUD = f end },
	input = { just_pressed = function(k) return hit[k] == true end, is_down = function() return false end, pad_axis = function() return 0 end, pad_is_down = function() return false end, pad_just_pressed = function() return false end },
	on_tick = function(f) table.insert(ticks, f) end, on_unload = function(f) UNLOAD = f end }
limit(1e9) reset() require("tennis_anyone") print("Laden", steps(), "Schritte")
local top, where = 0, ""
local function run(sec) for _ = 1, sec * 30 do now += 1 / 30
	for _, q in queue do made += 1 E[H(q.k .. made)] = q end queue = {}
	for _, f in ticks do reset() f(1 / 30) if steps() > top then top, where = steps(), "tick bei " .. math.floor(now) end end
	if HUD then reset() HUD(1 / 30) if steps() > top then top, where = steps(), "hud bei " .. math.floor(now) end end hit = {} end end
if STEP then STEP({ run = run, hit = hit, N = N, E = E, ME = ME, store = store, press = function(k) hit[k] = true end, most = function() return top end }) return end -- tests/money.luau plays here
run(8) hit.T = true run(LONG or 240)
print("hoechste Schritte", top, where) local n = 0 for _ in shown do n += 1 end print("Texte gezeigt", n) for t in shown do print("  ", t) end
if LOG then for k in unknown do print("ohne Nachbau", k) end end
reset() UNLOAD("reload") print("fehler", ERR)
