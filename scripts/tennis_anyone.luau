-- Tennis, Anyone? 0.1.1 for GTA VI 1.0.2.1 (story mode, VISE 1.0.0 or newer)
--
-- Tennis was planned for GTA VI and cut. The courts, the rackets and the balls are still there, so here is the game. Step into the yellow circle at a
-- court or under the canopy of the stadium in Courtland Park, or press T anywhere: a screen asks who you play, how long and how hard. Jason or Lucia
-- can come too. Away from a court it puts up a net where there is room.
-- Settings: change them right here, save the file, and the game takes them at once.

local KEY = "T" -- opens the match screen, and stops a match
local SWING_KEYS = { 1, "X", "SPACE" } -- 1 is the left mouse button
local SWING_PAD = { "RT", "X" }
local SLICE_KEYS, SLICE_PAD = { 2, "R" }, { "LT", "B" } -- a slice stays low. With S held it's a drop shot. 2 is the right mouse button
local LOB_KEYS, LOB_PAD = { "Q" }, { "Y" } -- over somebody who stands at the net
local GAMES = 3 -- so many games win a set
local SETS = 1 -- the match is the best of so many sets: 1, 3 or 5
local LEVEL = 2 -- how good the other player is: 0 very easy, 1 easy, 2 medium, 3 hard, 4 pro. What that means is in lib/tennis_levels.luau
local LOUD = 1.0
local CROWD = 84 -- so many of a hundred seats that the camera sees are taken when the stands are full
local PEOPLE = 160 -- the game has room for about 190 people in the whole city, and quietly takes others away for every one more
local OFFICIALS = true -- an umpire and line judges
local CLAP, CLAP_BIG = "1_polite_few", "4_bright_hands" -- the sounds of the crowd: names of files in the folder tennis_anyone. "" is no sound
local VOICES = true -- you, Jason and Lucia say something now and then, with the game's own recordings
local START = true -- a yellow circle where a match starts
local RAIN = true -- no match on a wet court: you come back later, or wait there until the next day
local CUTS = true -- between the points other cameras show the players and the crowd, like on television. A swing skips it
local FLOODLIGHTS = true -- the four masts of the stadium light up the court from the late afternoon on
local OUTFIT, BOARD = 1, 1 -- what the match screen shows first: your tennis clothes, and the look of the scoreboard. Both are lists on that screen
local MAP = true -- courts on the map
local TENNIS_CAMERA = true -- a camera behind your baseline, C switches it
local DEMO = false -- two others play and you watch
local PRACTICE = false -- the demo begins with a list of moves

-- The strokes --------------------------------------------------------------------------------------------------------------------------
-- There's hardly any tennis left in the game's own moves, so all ten strokes are ours, copied from slow motion pictures of professionals. They are in
-- lib/tennis_swings.luau: every bone, the fingers and the grip, too. contact: seconds from the start to the hit. right, front, up: where the middle of
-- the strings is then, from the middle of the body, metres. ready: until then the racket goes back while the ball is still on its way.
local STANCE = "gameplay@sports@tennis@proto@loco@idle"
local PRO = "scripted@complex_character_strands@csc_stu_stadm@ig5_landing"
local moves = { pcall(require, "tennis_swings") }
moves = moves[1] == true and type(moves[2]) == "table" and moves[2] or nil
local STROKES = {}
for name, s in pairs(moves ~= nil and moves.list or {}) do
    STROKES[name] = { name = name, contact = s.hit, long = s.long, right = s.right, front = s.front, up = s.up, bevel = s.bevel, low = s.low, top = s.top, ready = s.hit * 0.27, out = name == "serve" and 0.5 or 0.36, follow = math.min(s.long - s.hit, 0.8) - 0.02 }
end


local RACKET = 0x7B806ACE
local BALL, NET = vise.mm3_64("prop_am_tennis_ball_01a"), vise.mm3_64("prop_am_tennis_net_01a")
local RIVAL = vise.mm3_64("a_f_x_aa_activeweartennis_sport_mixed_mid_00")
local LEFT_HAND, RIGHT_HAND = vise.joaat("SKEL_L_Hand"), vise.joaat("SKEL_R_Hand")
local SPRINT = vise.joaat("INPUT_SPRINT")
local BLOCKED = {}
for _, name in ipairs({ "INPUT_ATTACK", "INPUT_ATTACK2", "INPUT_AIM", "INPUT_MELEE_ATTACK", "INPUT_MELEE_ATTACK_LIGHT", "INPUT_MELEE_ATTACK_HEAVY", "INPUT_JUMP", "INPUT_RELOAD",
    "INPUT_COVER", "INPUT_ENTER", "INPUT_MELEE_BLOCK" }) do
    BLOCKED[#BLOCKED + 1] = vise.joaat(name)
end
local SOUNDS = "tennis_anyone/"
local NONE = string.rep("\0", 16)
local NAMES = { -- the name on the board and the country, too
    { "Marisol", "VARELA", "CUB" }, { "Bianca", "FERRANTE", "ITA" }, { "Odette", "LACROIX", "FRA" }, { "Trish", "HOLLOWAY", "USA" },
    { "Yolanda", "PRUITT", "USA" }, { "Renata", "KOVAC", "CRO" }, { "Paulette", "BAPTISTE", "HAI" }, { "Ingrid", "SANDBERG", "SWE" },
}
NAMES.Jason, NAMES.Lucia = { "Jason", "DUVAL", "USA" }, { "Lucia", "CAMINOS", "USA" }

-- The court, metres: LONG from the net to the baseline, WIDE from the middle to the side line, BOX from the net to the service line.
local LONG, WIDE, BOX, NET_HIGH = 11.885, 4.115, 6.4, 0.95
local G, RADIUS, BOUNCE, GRIP = 9.8, 0.045, 0.74, 0.72
local levels = require("tennis_levels")

local lobby = { dark = 0.0, awake = 0.0 } -- the match screen, see below
local cup = { ROUNDS = { "Quarter-final", "Semi-final", "Final" }, run = 0 } -- the Leonida Open and practice, see below

-- What you chose on the match screen. The numbers above are where it starts.
local rules = { games = GAMES, sets = SETS, level = LEVEL, crowd = CROWD, people = 20, officials = OFFICIALS, partner = false, hour = nil, cuts = CUTS, mode = 1 } -- mode: 1 a match, 2 the Leonida Open, 3 practice

local clock, next_beat, next_look, errors = 0.0, 0.0, 3.0, 0
local state, since = "off", 0.0 -- off, lobby, dims, loads, pause, yours, hers, rally, point, over
local me, before = nil, nil
local court, net, ball, you, her = nil, nil, nil, nil, nil
local shot, score = nil, nil
local book = {} -- everything that needs no name of its own
local deleted, warned = {}, {}
local record = { won = 0, lost = 0, titles = 0, best = 0 }
local view = {} -- what is drawn on the screen
local next_hint = 0.0
local swings = 0
local paths = {} -- lines for the log, one each tick, because it swallows lines that come all at once

local function log(text)
    vise.log(("[tennis] " .. text):sub(1, 250))
end

local function call(name, signature, ...)
    local ok, a, b, c = pcall(vise.native.call, name, signature, ...)
    if not ok then
        if not warned[name] then
            warned[name] = true
            log("failed: " .. name .. ": " .. tostring(a))
        end
        return nil
    end
    return a, b, c
end

local function exists(handle)
    return type(handle) == "string" and handle ~= NONE and not deleted[handle] and vise.native.handle_valid(handle) == true
        and call("ENTITY::DOES_ENTITY_EXIST", "h->b", handle) == true
end

local function at(handle)
    return call("ENTITY::GET_ENTITY_COORDS", "h,b->v3", handle, true)
end

do -- PengVIn port: German words, see lib/tennis_words.luau
    local ok, words = pcall(require, "tennis_words")
    lobby.words = ok and type(words) == "table" and words or { get = function(t) return t end, board = function(t) return t end, kit = function(k) return k end, tick = function() end }
    -- PengVIn port: prize money and bets, see lib/tennis_money.luau. Without the file there are none.
    local there, money = pcall(require, "tennis_money")
    lobby.money = there and type(money) == "table" and money.setup(call, log, lobby.words.get) or setmetatable({}, { __index = function() return function() end end })
    lobby.help = require("tennis_help").setup(lobby.words, "tennis_anyone/", log) -- and the controls at a glance
end

local function tip(text, seconds)
    text = lobby.words.get(text)
    if type(vise.gameui) == "table" and type(vise.gameui.notice) == "function" then
        local ok, id = pcall(vise.gameui.notice, "tip", "Tennis, Anyone?", text, nil, seconds)
        return ok and type(id) == "number" and id or nil
    end
    return nil
end

-- How to play, for a controller and for the keyboard. Whoever picks up the other one while it's still there gets the other text.
function lobby.teach(pad, keys, seconds)
    lobby.taught = { pad = pad, keys = keys, ends = clock + seconds, on = lobby.pad == true, id = tip(lobby.pad and pad or keys, seconds) }
end

function lobby.swaps()
    local one = lobby.taught
    if one == nil or one.on == (lobby.pad == true) then
        return
    end
    local left = one.ends - clock
    lobby.taught = nil
    if left > 0.5 then
        if one.id ~= nil and type(vise.gameui.cancel) == "function" then
            pcall(vise.gameui.cancel, one.id)
        end
        lobby.teach(one.pad, one.keys, math.max(left, 4.0))
    end
end

-- With a controller the tips show its buttons: the game draws them itself for the name of an input between two ~.
-- What you play with is whatever you touched last: IS_USING_KEYBOARD_AND_MOUSE always says no here.
-- Some runners hand the keyboard to the game as a controller (Return is A, X is RT), up to a frame late. So right after a key no button counts.
function lobby.touch()
    for _, name in ipairs({ "W", "A", "S", "D", "E", "F", "Q", "R", "X", "C", "T", "SPACE", "RETURN", "UP", "DOWN", "LEFT", "RIGHT", 1, 2 }) do
        local ok, down = pcall(vise.input.is_down, name)
        if ok and down == true then
            lobby.pad, lobby.typed = false, clock
            return
        end
    end
    if clock - (lobby.typed or -1.0) < 0.2 then
        return
    end
    for _, name in ipairs({ "LX", "LY", "RX", "RY" }) do
        local ok, much = pcall(vise.input.pad_axis, name)
        if ok and type(much) == "number" and math.abs(much) > 0.4 then
            lobby.pad = true
            return
        end
    end
    for _, name in ipairs({ "A", "B", "X", "Y", "RT", "LT", "DPAD_UP", "DPAD_DOWN" }) do
        local ok, down = pcall(vise.input.pad_is_down, name)
        if ok and down == true then
            lobby.pad = true
            return
        end
    end
end

local function say(text, seconds)
    log(text)
    if type(vise.subtitle) == "table" then
        pcall(vise.subtitle.show, lobby.words.get(text), math.floor((seconds or 2.0) * 1000))
    end
end

-- The recordings of hits, bounces and swishes: { <what> = { loudness, "<file>", "<file>" .. } }. Never the same one twice in a row. Whoever has a set of their own
-- puts it into lib/tennis_sounds_own.luau, and it's used instead.
local takes = {}
for _, name in ipairs({ "tennis_sounds_own", "tennis_sounds" }) do
    local ok, list = pcall(require, name)
    if ok and type(list) == "table" then
        takes = list
        break
    end
end

local function take_of(what)
    local list = takes[what]
    if list == nil or #list < 2 then
        return nil
    end
    local i = math.random(2, #list)
    if i == list.last and #list > 2 then
        i = i % #list + 1
        i = i < 2 and 2 or i
    end
    list.last = i
    return list[i], list[1]
end

local function hit_of(kind, box, good) -- which kind of hit is it?
    good = good or 0.8
    if box ~= nil then
        return good > 0.9 and "serve_perfect" or good > 0.5 and "serve_good" or "serve_late"
    elseif good < 0.12 then
        return "frame"
    elseif kind == "lob" then
        return "lob"
    elseif kind == "slice" or kind == "drop" then
        return kind == "slice" and good > 0.9 and "slice_hard" or good > 0.5 and "slice_soft" or "slice_late"
    end
    return good > 0.9 and "top_hard" or good > 0.5 and "top_soft" or "top_soft_late"
end

local function sound(name, x, y, z, much, near, far, what)
    local file, loud = take_of(what or name)
    if file ~= nil then
        name, much = file, math.min((much or 1.0) * loud, 1.0)
    end
    if type(vise.audio) ~= "table" or type(vise.audio.play_at) ~= "function" or warned.sound then
        return
    end
    local cx, cy, cz = call("CAMERA::GET_GAMEPLAY_CAM_COORD", "->v3")
    local _, _, turn = call("CAMERA::GET_GAMEPLAY_CAM_ROT", "i32->v3", 2)
    if cx ~= nil and turn ~= nil then
        pcall(vise.audio.listener, cx, cy, cz, turn)
    end
    local ok, id = pcall(vise.audio.play_at, SOUNDS .. name .. ".wav", x, y, z, { volume = LOUD * (much or 1.0), near = near or 8.0, far = far or 60.0 })
    if not ok or type(id) ~= "number" then
        warned.sound = true
        log("no sound: is the folder tennis_anyone in the scripts folder?")
    end
end

local function between(low, high)
    return low + (high - low) * math.random(1000) / 1000
end

local function ground(x, y, z)
    local out, slope = buffer.create(4), buffer.create(16)
    if call("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "v3,buf,buf->b", x, y, z + 1.5, out, slope) == true then
        return buffer.readf32(out, 0)
    end
    return nil
end

local function delete(handle, name)
    if exists(handle) then
        local cell = buffer.fromstring(handle)
        call(name, "buf->", cell)
        if buffer.readi32(cell, 0) == 0 and buffer.readi32(cell, 4) == 0 then
            deleted[handle] = true
        end
    end
end

-- The court ------------------------------------------------------------------------------------------------------------------------
-- Places on it are u (from the net, yours is below 0, the other side above 0), w (to the right as you look at the net) and h (above the ground).

local function floor_at(u)
    local c = court
    local share = math.min(math.abs(u) / LONG, 3.0)
    return c.z + ((u < 0.0 and c.z_you or c.z_her) - c.z) * share
end

local function world(u, w, h)
    local c = court
    return c.x + c.ax * u + c.ay * w, c.y + c.ay * u - c.ax * w, floor_at(u) + h
end

local function on_court(x, y, z)
    local c = court
    local dx, dy = x - c.x, y - c.y
    local u = dx * c.ax + dy * c.ay
    return u, dx * c.ay - dy * c.ax, z - floor_at(u)
end

-- 0 looks to +Y, and a quarter turn looks to -X. This one looks to the other side.
local function facing(side)
    return math.atan2(court.ax * side, -court.ay * side) % (2.0 * math.pi)
end

-- A court from its middle and the way you look over the net. Nil if the ground isn't flat enough.
local function make_court(x, y, z, ax, ay)
    local c = { x = x, y = y, ax = ax, ay = ay }
    c.z = ground(x, y, z)
    c.z_you = c.z and ground(x - ax * LONG, y - ay * LONG, c.z)
    c.z_her = c.z and ground(x + ax * LONG, y + ay * LONG, c.z)
    if c.z == nil or c.z_you == nil or c.z_her == nil or math.abs(c.z_you - c.z) > 0.7 or math.abs(c.z_her - c.z) > 0.7 then
        return nil
    end
    return c
end

-- The nets of the city can't be found by their name, only by looking: rays from the hip in all directions.
local function find_net(radius, rays, first)
    local x, y, z = at(me)
    if x == nil then
        return nil
    end
    local best, found = 1e9, nil
    for i = 0, rays - 1 do
        local a = (first or 0.0) + i / rays * 2.0 * math.pi
        local id = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", x, y, z - 0.5, x + math.cos(a) * radius, y + math.sin(a) * radius, z - 0.5, 511, me, 4)
        local hit, spot, slope, entity = buffer.create(4), buffer.create(16), buffer.create(16), buffer.create(16)
        if id ~= nil and call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, spot, slope, entity, false) == 2 and buffer.readi32(hit, 0) ~= 0 then
            local handle = buffer.readstring(entity, 0, 16)
            if exists(handle) and tostring(call("ENTITY::GET_ENTITY_MODEL", "h->u64", handle)):upper() == tostring(NET):upper() then
                local far = (buffer.readf32(spot, 0) - x) ^ 2 + (buffer.readf32(spot, 4) - y) ^ 2
                if far < best then
                    best, found = far, handle
                end
            end
        end
    end
    return found
end

-- The middle of a net and the direction along it, from its own size.
local function net_place(handle)
    local low, high = buffer.create(16), buffer.create(16)
    call("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", NET, low, high)
    local ax, ay, bx, by = buffer.readf32(low, 0), buffer.readf32(low, 4), buffer.readf32(high, 0), buffer.readf32(high, 4)
    local mx, my = (ax + bx) / 2.0, (ay + by) / 2.0
    local along_x = bx - ax >= by - ay
    local x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", handle, mx, my, 0.0)
    local qx, qy = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", handle, mx + (along_x and 1.0 or 0.0), my + (along_x and 0.0 or 1.0), 0.0)
    if x == nil or qx == nil then
        return nil
    end
    local dx, dy = qx - x, qy - y
    local long = math.sqrt(dx * dx + dy * dy)
    if long < 0.5 then
        return nil
    end
    return x, y, z, dx / long, dy / long, along_x, -buffer.readf32(low, 8)
end

local function free_way(ax, ay, az, bx, by, bz)
    local id = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", ax, ay, az, bx, by, bz, 19, me, 4)
    if id == nil then
        return true
    end
    local hit, place, slope, entity = buffer.create(4), buffer.create(16), buffer.create(16), buffer.create(16)
    return call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, place, slope, entity, false) ~= 2 or buffer.readi32(hit, 0) == 0
end

-- Does this court have enough room, and no cars that drive over it?
local function has_room(c, roads)
    for _, u in ipairs(roads and {} or { -LONG, -LONG / 2.0, 0.0, LONG / 2.0, LONG }) do
        for _, w in ipairs({ -WIDE, WIDE }) do
            if call("PATH::IS_POINT_ON_ROAD", "v3->b", c.x + c.ax * u + c.ay * w, c.y + c.ay * u - c.ax * w, c.z) == true then
                return false
            end
        end
    end
    local far = LONG + 1.0
    for _, w in ipairs({ -4.0, -2.0, 0.0, 2.0, 4.0 }) do
        local x, y = c.x + c.ay * w, c.y - c.ax * w
        if not free_way(x - c.ax * far, y - c.ay * far, c.z_you + 0.6, x + c.ax * far, y + c.ay * far, c.z_her + 0.6)
            or not free_way(x - c.ax * far, y - c.ay * far, c.z_you + 1.6, x + c.ax * far, y + c.ay * far, c.z_her + 1.6) then
            return false
        end
    end
    return true
end

-- You stand at your baseline. It looks where you look first, then around, and it takes a road only when nothing else is there.
local function find_room()
    local x, y, z = at(me)
    local fx, fy = call("ENTITY::GET_ENTITY_FORWARD_VECTOR", "h->v3", me)
    if x == nil or fx == nil then
        return nil
    end
    local first = math.atan2(fy, fx)
    if DEMO then -- somewhere around
        for _, far in ipairs({ 18.0, 32.0, 48.0, 66.0, 85.0 }) do
            for i = 0, 9 do
                local a = first + i * 0.628
                for k = 0, 3 do
                    local b = first + k * 0.785
                    local c = make_court(x + math.cos(a) * far, y + math.sin(a) * far, z + 1.0, math.cos(b), math.sin(b))
                    if c ~= nil and has_room(c, false) then
                        return c
                    end
                end
            end
        end
    end
    for _, roads in ipairs({ false, true }) do
        for _, turn in ipairs({ 0.0, 0.35, -0.35, 0.8, -0.8, 1.57, -1.57, 2.4, -2.4, 3.14 }) do
            local ax, ay = math.cos(first + turn), math.sin(first + turn)
            local c = make_court(x + ax * LONG, y + ay * LONG, z, ax, ay)
            if c ~= nil and has_room(c, roads) then
                return c
            end
        end
    end
    return nil
end

-- Things of our own ----------------------------------------------------------------------------------------------------------------

local function claim(what, handle)
    if exists(handle) and handle ~= me then
        what.handle = handle
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", handle, true, true)
        return true
    end
    return false
end

local function ask_for(what, model, x, y, z)
    what.x, what.y, what.z, what.model = x, y, z, model
    call("VISE::_CREATE_OBJECT", "u64,v3,b->i32", model, x, y, z, false)
end

local function find_object(what)
    return what.handle ~= nil or claim(what, call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", what.x, what.y, what.z, 3.0, what.model, 0, false))
end

local function find_player(who)
    local out = buffer.create(16)
    if call("PED::GET_CLOSEST_PED", "v3,f32,b,b,buf,b,b,b,b->b", who.x, who.y, who.z, 2.5, true, true, out, false, false, false, false) ~= true then
        return false
    end
    local handle = buffer.readstring(out, 0, 16)
    if handle == me or not exists(handle) or tostring(call("ENTITY::GET_ENTITY_MODEL", "h->u64", handle)):upper() ~= tostring(who.model or RIVAL):upper() then
        return false
    end
    who.ped = handle
    call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", handle, true, true)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", handle, true)
    call("PED::SET_PED_KEEP_TASK", "h,b->", handle, true)
    if DEMO then
        log("they came: visible " .. tostring(call("ENTITY::IS_ENTITY_VISIBLE", "h->b", handle)) .. ", alpha " .. tostring(call("ENTITY::GET_ENTITY_ALPHA", "h->i32", handle)))
    end
    -- People from this function can arrive invisible.
    call("ENTITY::RESET_ENTITY_ALPHA", "h->", handle)
    call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", handle, true)
    call("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", handle, 255, false)
    return true
end

local function arm(ped)
    if call("WEAPON::IS_PED_CARRYING_WEAPON", "h,u32->b", ped, RACKET) ~= true then
        call("VISE::_GIVE_ITEM_TO_PED", "h,u32,i32,i32->i32", ped, RACKET, 1, 0)
    end
    call("WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->", ped, RACKET, true, 0, false, false, 0)
end

local function armed(ped)
    return call("WEAPON::GET_SELECTED_PED_WEAPON", "h->u32", ped) == RACKET
end

-- The strings of somebody's racket.
local function strings(who)
    local racket = call("WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX", "h,i32->h", who.ped, 0)
    if exists(racket) then
        local x, y, z = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", racket, 0.0, 0.0, 0.34)
        if x ~= nil then
            return x, y, z
        end
    end
    local x, y, z = at(who.ped)
    if x == nil then
        return nil
    end
    return x + court.ax * -who.side * 0.6, y + court.ay * -who.side * 0.6, z + 0.1
end

local function place(who)
    local x, y, z = at(who.ped)
    if x == nil then
        return who.u or who.side * LONG, who.w or 0.0
    end
    who.u, who.w = on_court(x, y, z)
    return who.u, who.w
end

local function ends_move(who, blend) -- the stance and the strokes: the animation of the game that is on
    who.stance = false
    if who.clip ~= nil then
        pcall(vise.anim.stop, who.ped, who.clip.dict, who.clip.name, blend)
        who.clip = nil
    end
    if who.base ~= nil then
        pcall(vise.anim.stop, who.ped, who.base.dict, who.base.name, blend)
        who.base = nil
    end
    pcall(vise.anim.stop, who.ped, STANCE, "idle", blend)
end

-- The first steps are the game's own run starts, captured from people: one for every 45 degrees, and the turn is in them. Forced to run at once instead,
-- the whole body is in another pose from one frame to the next (hands 60 cm, feet 50 cm), and left alone the legs need half a second.
local OFF = { "gameplay@locomotion@male_character@jason@jog@standing@run_start@stance_neutral", "gameplay@locomotion@female_character@lucia@jog@standing@run_start@stance_neutral" }
local function sets_off(who, turn, way, soft)
    local man = who.body ~= nil and who.body.man
    local dict = OFF[man and 1 or 2]
    if vise.anim.has_dict_loaded(dict) ~= true then
        pcall(vise.anim.request_dict, dict)
        return nil
    end
    local now = call("ENTITY::GET_ENTITY_HEADING", "h->f32", who.ped) or turn
    local right = -math.deg((turn - now + math.pi) % (2.0 * math.pi) - math.pi)
    local step = math.clamp(math.floor(right / 45.0 + 0.5) * 45, -180, 180)
    local side, foot = "right", "rf"
    if step < 0 then
        side, foot = "left", "lf"
    end
    local name = string.format("start_fwd_%s_%d", foot, step)
    if math.abs(step) >= 135 then
        name = string.format(man and "start_back_%s_%s_%d" or "back_%s_%s_%d", side, foot, step)
    elseif math.abs(step) == 90 then
        name = string.format("start_%s_%s_%d", side, foot, step)
    end
    local rate = 1.15 -- back to the middle: no hurry. To the ball: as fast as there is time
    if who.plan ~= nil and who.plan.t ~= nil and not who.plan.done then
        rate = math.clamp((0.95 + 0.30 * way) / math.max(who.plan.t - clock - 0.5, 0.2), 1.3, 2.0)
    end
    if not pcall(vise.anim.play, who.ped, dict, name, { blend_in = soft, blend_out = 0.2, rate = rate, timeout = 0.5 }) then
        return nil
    end
    return { at = clock, ends = clock + 1.8 / rate, rest = -math.rad(right - step), name = name, rate = rate }
end

local function run_to(who, u, w, speed)
    if who.goal ~= nil and math.abs(who.goal.u - u) + math.abs(who.goal.w - w) < 0.25 then
        return
    end
    local x, y, z = world(u, w, 0.0)
    who.goal, who.stands = { u = u, w = w, at = clock }, false
    if who.clip ~= nil and who.swing ~= nil and who.swing.played then -- first the stroke: legs can't do two animations
        who.goal.speed = speed
        return
    end
    local pu, pw = place(who)
    local way = math.sqrt((u - pu) ^ 2 + (w - pw) ^ 2)
    if who.ai and (who.stance or who.clip ~= nil) and way < 4.5 then -- not far, or time enough: small steps, and they keep looking at the net
        local time = who.plan ~= nil and who.plan.t ~= nil and not who.plan.done and who.plan.t - STROKES.fore.contact - clock or nil
        local need = time ~= nil and way / math.max(time - 0.15, 0.1) or 2.4
        if need < 2.9 and (time ~= nil and way < 2.4 or time == nil) or time ~= nil and way < 2.6 then -- PengVIn port: up to 2.6 metres always, they move at once
            who.goal.steps, who.stance = math.clamp(need * 1.1, 1.7, time ~= nil and 3.8 or 2.9), true
            return
        end
    end
    local dashes, deep = who.ai and speed >= 2.0 and way >= 0.6, who.clip ~= nil or (who.much or 0.0) > 0.3
    if (who.stance or who.clip ~= nil) and not dashes then
        ends_move(who, 0.12)
    end
    local soon = who.plan ~= nil and who.plan.t ~= nil and not who.plan.done and who.plan.t - STROKES.fore.contact - clock < 0.3
    if dashes and soon and way < 1.0 then -- too late for new steps: three animations at once, and a foot jumped 50 cm. They brake, and the stroke does the rest
        if not who.stance then
            who.stance = true
            book.waits(who, 0.25)
        end
        return
    end
    if dashes then -- left alone, their legs need half a second to begin, and then they walk a bow. book.dash is faster
        local px, py = world(pu, pw, 0.0)
        who.goal.turn, who.goal.pace = math.atan2(px - x, y - py) % (2.0 * math.pi), way < 1.6 and 1.0 or speed
        who.goal.off = sets_off(who, who.goal.turn, way, deep and 0.32 or 0.15) -- it takes the place of the stroke. With a stop in between, the head flew 17 cm in one frame
        if who.goal.off ~= nil then
            who.stance, who.clip, who.base = false, nil, nil
        else
            ends_move(who, 0.2)
        end
        return
    end
    call("TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", who.ped, x, y, z, speed, NONE, false, 0, -1.0)
end

-- Slides somebody a little, on top of what their feet do: the last step to the ball, so that the racket really meets it.
local function glide(who, u, w, most)
    local pu, pw = place(who)
    local far = math.sqrt((u - pu) ^ 2 + (w - pw) ^ 2)
    if far < 0.02 or most <= 0.0 then
        return
    end
    local share = math.min(most / far, 1.0)
    local x, y, z = at(who.ped)
    if x ~= nil then
        local du, dw = (u - pu) * share, (w - pw) * share
        call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", who.ped, x + court.ax * du + court.ay * dw, y + court.ay * du - court.ax * dw, z, true, false, true, 0.0) -- the first switch lets their moves go on
    end
end

-- The ball -------------------------------------------------------------------------------------------------------------------------
-- A flight is a list of arcs, each from one touch of the ground to the next, so it's known where the ball is at any time.

local function add_arc(flight, t, u, w, h, vu, vw, vh)
    local fall = (vh + math.sqrt(math.max(vh * vh + 2.0 * G * math.max(h - RADIUS, 0.0), 0.0))) / G
    flight.arcs[#flight.arcs + 1] = { t = t, u = u, w = w, h = h, vu = vu, vw = vw, vh = vh, ends = t + math.max(fall, 0.02) }
    return flight.arcs[#flight.arcs]
end

local function arc_at(a, t)
    local s = t - a.t
    return a.u + a.vu * s, a.w + a.vw * s, math.max(a.h + a.vh * s - 0.5 * G * s * s, RADIUS)
end

local function next_arc(flight)
    local a = flight.arcs[#flight.arcs]
    local u, w = arc_at(a, a.ends)
    local down = a.vh - G * (a.ends - a.t)
    local spin = #flight.arcs == flight.first and flight.spin or { BOUNCE, GRIP } -- the spin only counts for the first bounce
    return add_arc(flight, a.ends, u, w, RADIUS, a.vu * spin[2], a.vw * spin[2], math.max(-down * spin[1], 0.0))
end

local function ball_at(flight, t)
    for _, a in ipairs(flight.arcs) do
        if t <= a.ends then
            return arc_at(a, t)
        end
    end
    local a = flight.arcs[#flight.arcs]
    return arc_at(a, a.ends)
end

-- What a shot does when it comes down: how much of its height and of its speed is left.
local SPINS = { top = { 0.78, 0.74 }, slice = { 0.52, 0.82 }, drop = { 0.5, 0.42 }, lob = { 0.66, 0.6 } }

-- From a place to a landing point in so many seconds. If the net is in the way it goes higher, unless it's meant to hit the net.
local function make_flight(u, w, h, land_u, land_w, seconds, into_net, spin)
    h = math.clamp(h, 0.25, 3.2)
    local flight = { arcs = {}, from = clock, land_u = land_u, land_w = land_w, spin = SPINS[spin] }
    if into_net then
        seconds = seconds * 0.8
    end
    for _ = 1, 40 do
        local vu, vw = (land_u - u) / seconds, (land_w - w) / seconds
        local vh = (RADIUS - h + 0.5 * G * seconds * seconds) / seconds
        local cross = -u / vu
        local over = (cross > 0.0 and cross < seconds) and h + vh * cross - 0.5 * G * cross * cross or 9.0
        if into_net and cross > 0.0 and cross < seconds then
            vh = vh - math.max(over - 0.55, 0.0) / cross -- just into the net
            add_arc(flight, clock, u, w, h, vu, vw, vh).ends = clock + cross
            local _, nw, nh = arc_at(flight.arcs[1], clock + cross)
            flight.net_at = clock + cross
            add_arc(flight, clock + cross, u < 0.0 and -0.12 or 0.12, nw, nh, vu * -0.06, vw * 0.2, 0.0)
            break
        elseif over > NET_HIGH + 0.18 or into_net then
            add_arc(flight, clock, u, w, h, vu, vw, vh)
            break
        end
        seconds = seconds + 0.05
    end
    if #flight.arcs == 0 then
        add_arc(flight, clock, u, w, h, (land_u - u) / 1.8, (land_w - w) / 1.8, (RADIUS - h + 0.5 * G * 1.8 * 1.8) / 1.8)
    end
    flight.first = flight.net_at and 2 or 1 -- the arc that ends with the first touch of the ground
    for _ = 1, 9 do
        next_arc(flight)
    end
    return flight
end

local function put_ball(x, y, z)
    if ball ~= nil and exists(ball.handle) then
        call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", ball.handle, x, y, z, false, false, false, 0.0)
        if not ball.shown then
            ball.shown = true
            call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ball.handle, true)
        end
        ball.x, ball.y, ball.z = x, y, z
    end
end

local function hide_ball()
    if ball ~= nil and exists(ball.handle) and ball.shown ~= false then
        ball.shown = false
        call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", ball.handle, false)
        call("TASK::MAKE_OBJECT_NOT_CARRIABLE", "h->", ball.handle) -- PengVIn port: once at the start wasn't enough, the game still offered it
    end
    view.trail = nil
end

-- What people say. All of it is recorded by the game for Jason and Lucia, most of it for the pool table. Strangers only have a few of these. ---------

local voice = { queue = {}, free = 0.0 }
voice.LINES = {
    won = 0xE452046C, lost = 0xE5E7FC3F, -- "So, how does it feel being a loser?", "Yeah yeah, congratulations."
    invite = 0xC02F8EE4, accept = 0xABC34618, focus = 0x8EA66EA3, -- "You down for a game?", ..., "Okay... focus."
    yes = 0x947A61EC, bam = 0x48CC8304, wow = 0xD94B56AA, why = 0x9887FC01, curse = 0xE49E566B, -- "Okay, yes!", "Bam!", "Not bad!", "Why? Just why?", ...
    smug = 0xBFFA9C8F, did = 0xF99B4E36, high = 0xD24FF087, -- "Damn right!", "You really thought you did something there.", "This is bullshit!"
    shock = 0x080AD4ED, thanks = 0x5D3AF41E, taunt = 0x7544FF0B, bye = 0x9AE2B3FC, -- "Wait, what?", "Aw, thank you...", "Think you can take me?", "Peace."
    praise = 0x48CC8304, -- the same as "bam", but Jason praises somebody else with it: "Good shit.", "Alright, killer."
}
-- "did" is made for fights, "invite" for the pool table. These recordings fit on a court. Strangers have others of "did" that don't, so they never say it.
voice.FIT = { invite = { Lucia = { 1 }, Jason = { 2 }}, accept = { Lucia = { 2 }, Jason = { 2 } },
    did = { Lucia = { 3, 4, 6, 7 }, Jason = { 1, 2 } }, bam = { Lucia = { 1, 2, 3, 4 } }, praise = { Jason = { 1, 2, 3 } } }

function voice.say(who, line, wait)
    if VOICES and who ~= nil and who.ped ~= nil and #voice.queue < 3 then
        local fit = voice.FIT[line] and voice.FIT[line][who.name]
        if line == "praise" and (who == you and her or you).name == "Lucia" then
            fit = { 1, 2, 3, 4 } -- "My girl."
        end
        voice.queue[#voice.queue + 1] = { ped = who.ped, line = line, take = fit and fit[math.random(#fit)] or -1, at = clock + (wait or 0.0), to = who == you and her or you }
    end
end

-- One of these, but only one that this voice has, and not one of the last two again.
function voice.any(who, lines, wait)
    if not VOICES or who == nil or who.ped == nil then
        return nil
    end
    who.said = who.said or {}
    local can, other, fresh = {}, {}, {}
    for _, line in ipairs(lines) do
        if (voice.FIT[line] == nil or voice.FIT[line][who.name] ~= nil) and call("AUDIO::DOES_CONTEXT_EXIST_FOR_THIS_PED", "h,u32,b->b", who.ped, voice.LINES[line], false) == true then
            can[#can + 1] = line
            if line ~= who.said[1] then
                other[#other + 1] = line
                if line ~= who.said[2] then
                    fresh[#fresh + 1] = line
                end
            end
        end
    end
    can = #fresh > 0 and fresh or #other > 0 and other or can
    if #can == 0 then
        return nil
    end
    local line = can[math.random(#can)]
    who.said = { line, who.said[1] }
    voice.say(who, line, wait)
    return line
end

function voice.work()
    local one = voice.queue[1]
    if one == nil or clock < one.at or clock < voice.free then
        return
    end
    table.remove(voice.queue, 1)
    if clock > one.at + 4.0 or not exists(one.ped) or call("AUDIO::DOES_CONTEXT_EXIST_FOR_THIS_PED", "h,u32,b->b", one.ped, voice.LINES[one.line], false) ~= true then
        return
    end
    local request = buffer.create(0x60)
    buffer.writeu32(request, 0x10, voice.LINES[one.line])
    buffer.writei32(request, 0x18, one.take) -- which recording, -1 is any
    buffer.writeu32(request, 0x1C, 0xF85DD899) -- say it now
    buffer.writei32(request, 0x24, 4)
    buffer.writei32(request, 0x28, 1)
    buffer.writestring(request, 0x2C, one.to ~= nil and one.to.ped or NONE)
    buffer.writei32(request, 0x3C, 2)
    buffer.writei32(request, 0x40, 2)
    buffer.writeu32(request, 0x44, 0x00010101)
    buffer.writei32(request, 0x48, 1)
    call("AUDIO::PLAY_PED_AMBIENT_SPEECH_NATIVE", "h,sbuf->b", one.ped, request)
    voice.free = clock + 2.2
end

-- After a point, but not after every one. how: the same words as in point_to.
function voice.point(winner, loser, game, rally, how)
    local chance = (how == "aces" and 80 or how == "winners" and 65 or 45) + rally * 4
    if not game and math.random(100) > chance then
        return
    end
    local gift = how == "errors" or how == "doubles" -- nobody is proud of those
    if math.random(100) <= (gift and 35 or 60) then
        voice.any(winner, gift and { "yes", "smug" } or game and { "yes", "bam", "smug", "did", "taunt" } or { "yes", "bam", "smug", "did" }, 1.0)
        if game and math.random(2) == 1 then
            voice.any(loser, { "why", "curse", "high" }, 3.4)
        end
    elseif gift then
        voice.any(loser, { "why", "curse", "high" }, 0.8)
    else
        local said = voice.any(loser, rally >= 5 and { "wow", "praise", "shock" } or { "shock", "why", "curse", "wow", "praise" }, 0.9)
        if (said == "wow" or said == "praise") and math.random(3) > 1 then
            voice.any(winner, { "thanks" }, 3.3) -- a nice word gets an answer
        end
    end
end

-- The score ------------------------------------------------------------------------------------------------------------------------

local WORDS = { [0] = "0", "15", "30", "40" }
local CALLS = { [0] = "Love", "Fifteen", "Thirty", "Forty" }

local function family(name) -- the name and the country on the board
    for _, one in pairs(NAMES) do
        if one[1] == name then
            return one[2], one[3]
        end
    end
    return name:upper(), "USA"
end

-- What the statistics after the match are made of.

function book.count(who, what)
    local list = score.stats[who]
    list[what] = (list[what] or 0) + 1
end

function book.surname(who) -- the umpire only uses these
    local name = family((who == "you" and you or her).name)
    return name:sub(1, 1) .. name:sub(2):lower()
end

-- The score as the umpire says it: whoever serves comes first.
local function points_text()
    local mine = score.server == "you"
    local a, b = mine and score.you or score.her, mine and score.her or score.you
    if score.tie then
        return a == b and a .. " all" or math.max(a, b) .. " - " .. math.min(a, b) .. ", " .. book.surname(score.you > score.her and "you" or "her")
    elseif a >= 3 and b >= 3 then
        return a == b and "Deuce" or "Advantage, " .. book.surname(score.you > score.her and "you" or "her")
    end
    return a == b and CALLS[a] .. " all" or CALLS[a] .. " - " .. CALLS[b]:lower()
end

-- What the next point would decide, as the television says it.
local function big_point()
    local function wins(p, q, games, others, sets)
        if p < (score.tie and 6 or 3) or p <= q then
            return 0
        elseif score.tie then
            return (sets + 1) * 2 > rules.sets and 3 or 2
        elseif games + 1 < rules.games or (rules.games >= 6 and games + 1 - others < 2 and games + 1 <= 6) then
            return 1
        end
        return (sets + 1) * 2 > rules.sets and 3 or 2
    end
    local mine = wins(score.you, score.her, score.games_you, score.games_her, score.sets_you)
    local hers = wins(score.her, score.you, score.games_her, score.games_you, score.sets_her)
    local most, who = math.max(mine, hers), mine > hers and "you" or "her"
    if most == 0 or (most == 1 and score.server == who) then
        return nil
    end
    return ({ "BREAK POINT", "SET POINT", "MATCH POINT" })[most], who
end

local function board()
    if rules.mode == 3 then
        view.tab = nil
        view.board = { { name = "RALLY", country = "", sets = {}, points = tostring(cup.run) }, { name = "BEST", country = "", sets = {}, points = tostring(record.best) } }
        return
    end
    local a, b = score.you, score.her
    local x, y = WORDS[math.min(a, 3)], WORDS[math.min(b, 3)]
    if score.tie then
        x, y = tostring(a), tostring(b)
    elseif a >= 3 and b >= 3 and a ~= b then
        x, y = a > b and "AD" or "40", b > a and "AD" or "40"
    end
    if you.name == "You" then
        local mine = call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0)
        you.name = mine == 0x072B3FF4 and "Jason" or mine == 0xD058819F and "Lucia" or "Player"
    end
    local mine, hers = {}, {}
    for _, set in ipairs(score.past) do
        mine[#mine + 1], hers[#hers + 1] = { set[1], set[1] > set[2] }, { set[2], set[2] > set[1] }
    end
    if score.over == nil then
        mine[#mine + 1], hers[#hers + 1] = { score.games_you, false }, { score.games_her, false }
    else
        x, y = nil, nil
    end
    local name, country = family(you.name)
    local other_name, other_country = family(her.name)
    view.board = {
        { name = name, country = country, sets = mine, points = x, serving = score.over == nil and score.server == "you" },
        { name = other_name, country = other_country, sets = hers, points = y, serving = score.over == nil and score.server == "her" },
    }
    local tab, who = nil, nil
    if score.over == nil then
        tab, who = big_point()
    end
    if tab ~= nil then
        local key = tab .. who
        score.big[key] = (score.big[key] or 0) + 1
        tab = tab .. (score.big[key] > 1 and " #" .. score.big[key] or "")
    end
    view.tab = tab
end

local function go(what)
    state, since = what, clock
end

local crew = { all = {}, taken = {}, seats = {}, here = 0, half = 0, hurry = 0.0 } -- the people around the court, see below
local tv = {} -- the other cameras between the points, see below

-- how: what the statistics call it: aces, winners, errors or doubles.
local function point_to(who, why, how)
    if state ~= "rally" then
        return
    elseif rules.mode == 3 then
        cup.dead(who, why)
        return
    end
    local loser = who == "you" and "her" or "you"
    book.count((how == "errors" or how == "doubles") and loser or who, how)
    book.count(who, "points")
    score[who] = score[who] + 1
    score.second = false
    score.rally_best = math.max(score.rally_best or 0, shot and shot.count or 0)
    local a, b = score.you, score.her
    local text = why
    local rally = shot and shot.count or 0
    local game = math.max(a, b) >= (score.tie and 7 or 4) and math.abs(a - b) >= 2
    local set, flip = false, false
    if game then
        local name, games = book.surname(who), "games_" .. who
        score.you, score.her = 0, 0
        score[games] = score[games] + 1
        if score.tie then
            score.server, score.tie = score.tie == "you" and "her" or "you", nil
        else
            if score.server ~= who then
                book.count(who, "breaks")
            end
            score.server = score.server == "you" and "her" or "you"
        end
        flip = (score.games_you + score.games_her) % 2 == 1
        local high, low = math.max(score.games_you, score.games_her), math.min(score.games_you, score.games_her)
        if high >= rules.games and (rules.games < 6 or high - low >= 2 or high > 6) then
            set = true
            score["sets_" .. who] = score["sets_" .. who] + 1
            score.past[#score.past + 1] = { score.games_you, score.games_her }
            if math.max(score.sets_you, score.sets_her) * 2 > rules.sets then
                score.over = who
                cup.settle(who == "you")
                text = text .. " Game, set and match, " .. name .. "."
            else
                score.games_you, score.games_her = 0, 0
                text = text .. " Game and set, " .. name .. ". " .. high .. " - " .. low .. "."
            end
        else
            text = text .. " Game, " .. name .. ". " .. (high == low and high .. " all." or book.surname(score.games_you > score.games_her and "you" or "her") .. " leads " .. high .. " - " .. low .. ".")
            if high == low and high == rules.games then
                score.tie = score.server -- remembers who began it
                text = text .. " Tie-break."
            end
        end
    else
        if score.tie then -- one serve, and then two each
            if (a + b) % 2 == 1 then
                score.server = score.server == "you" and "her" or "you"
            end
            flip = (a + b) % 6 == 0
        end
        text = text .. " " .. points_text() .. "."
    end
    board()
    say(text, 2.6)
    local big = score.over ~= nil or set or rally >= 9
    crew.clap(big, game and 1.0 or math.min(0.35 + rally * 0.07, 0.9))
    crew.cheer(score.over ~= nil and 0.95 or set and 0.8 or game and 0.45 or rally >= 7 and 0.4 or how == "errors" and 0.04 or 0.15, big and 6.0 or 3.2)
    tv.plan(who, loser, rally, game, set, flip)
    if score.over == nil then
        voice.point(who == "you" and you or her, who == "you" and her or you, game, rally, how)
    end
    view.ring = nil
    her.plan, you.plan = nil, nil
    go("point")
end

-- The first serve wasn't in, or it touched the net on its way in.
function book.fault(let)
    if state ~= "rally" then
        return
    elseif not let and score.second then
        point_to(shot.by == you and "her" or "you", "Double fault.", "doubles")
        return
    end
    if not let then
        score.second = true
    end
    say((let and "Let. " or "Fault. ") .. (score.second and "Second serve." or "First serve."), 1.6)
    view.ring, her.plan, you.plan = nil, nil, nil
    go("fault")
end

-- Swinging -------------------------------------------------------------------------------------------------------------------------

local function turn_to(who, heading, dt)
    local now = call("ENTITY::GET_ENTITY_HEADING", "h->f32", who.ped)
    if now == nil then
        return
    end
    local way = (heading - now + math.pi) % (2.0 * math.pi) - math.pi
    local most = 14.0 * dt
    call("ENTITY::SET_ENTITY_HEADING", "h,f32->", who.ped, (now + math.clamp(way, -most, most)) % (2.0 * math.pi))
end

-- Between the strokes: the ready position, and small steps. Everything is on this table: name of the clip, when it began and how fast it runs.
function book.waits(who, soft, name, rate) -- "ready", "split" (a hop when the other one hits) or "go_" and a direction
    name, rate = name or "ready", rate or 1.0
    local b = who.base
    local dict, clip, long = nil, nil, nil
    if moves ~= nil and moves.step ~= nil then
        if who.body == nil or who.body.ped ~= who.ped or who.racket == nil then
            book.take(who, STROKES.fore)
        end
        local man = who.body ~= nil and who.body.man
        dict, clip, long = moves.step(name, not man)
    end
    if dict == nil or vise.anim.has_dict_loaded(dict) ~= true then -- without the files it's the one of the game
        if b == nil then
            who.base = { dict = STANCE, name = "idle", kind = "idle", at = clock, long = 7.1, rate = 1.0, from = 0.0 }
            pcall(vise.anim.play, who.ped, STANCE, "idle", { blend_in = soft, blend_out = 0.2, loop = true, timeout = 1.0 })
        end
        return
    end
    local loops, from = name ~= "split", 0.0
    if b ~= nil and b.name == clip and loops and math.abs(b.rate - rate) < 0.12 then
        return
    end
    if b ~= nil and string.sub(b.kind, 1, 3) == "go_" and string.sub(name, 1, 3) == "go_" then -- another way, the same foot goes on
        from = (b.from + (clock - b.at) * b.rate / b.long) % 1.0
    end
    who.base = { dict = dict, name = clip, kind = name, at = clock, long = long, rate = rate, from = from }
    pcall(vise.anim.play, who.ped, dict, clip, { blend_in = soft, blend_out = 0.2, loop = loops, hold_last_frame = not loops, rate = rate, start_phase = from, timeout = 1.0 })
end

-- Small steps, and the eyes stay on the net: sideways the feet close and open, as everybody does who is close to the ball already. right, front: where to, as the player
-- sees it. fast: metres a second. The clip stays in one place, so the player is moved from here, just as fast as the feet go.
book.SECTORS = { "go_f", "go_fr", "go_r", "go_br", "go_b", "go_bl", "go_l", "go_fl" }
function book.steps(who, right, front, fast, dt)
    local far = math.sqrt(right * right + front * front)
    if far < 0.001 or dt <= 0.0 then
        return
    end
    right, front = right / far, front / far
    local b = who.base
    local moving = b ~= nil and string.sub(b.kind, 1, 3) == "go_"
    local angle = math.deg(math.atan2(right, front)) % 360.0
    local sector = moving and who.sector or nil
    if sector == nil or math.abs((angle - sector * 45.0 + 180.0) % 360.0 - 180.0) > 30.0 then -- not back and forth between two of them
        sector = math.floor(angle / 45.0 + 0.5) % 8
        who.sector = sector
    end
    if not moving then -- out of a run it goes on as fast as they were
        who.pace = math.min(who.fast or 0.0, 4.5)
    end
    who.pace = math.clamp(fast, (who.pace or 0.0) - 14.0 * dt, (who.pace or 0.0) + 11.0 * dt)
    local name = book.SECTORS[sector + 1]
    local leg = who.body ~= nil and who.body.leg or 1.0
    local usual = moves ~= nil and moves.SPEED ~= nil and moves.SPEED[name] or 2.2
    who.stance = true
    book.waits(who, moving and 0.10 or 0.13, name, math.clamp(math.floor(fast / (usual * leg) * 8.0 + 0.5) / 8.0, 0.625, 1.5))
    turn_to(who, facing(who.side), dt * 0.7)
    local u, w = place(who)
    glide(who, u - front * who.side, w - right * who.side, who.pace * dt)
end

-- How the other hand, the fingers and the wrist are is all in those clips. And the grip is the one of a forehand, as with everybody who waits.
function book.based(who)
    if who.base == nil or who.base.kind == "idle" then
        return false
    end
    if who.base.kind == "split" and clock > who.base.at + who.base.long / who.base.rate - 0.12 then -- down again: they wait
        book.waits(who, 0.12)
    end
    return true
end

-- The other one is about to hit: a little hop, and they come down wide and low just after the ball has left the racket. From there it goes to every side.
function book.hops(who, other)
    local s = other.swing
    if s == nil or s.hit_at == nil or who.hopped == s.hit_at or who.base == nil or who.base.kind ~= "ready" or who.want ~= nil then
        return
    end
    local left = s.hit_at - clock
    if left < 0.30 and left > 0.05 then
        who.hopped = s.hit_at
        book.waits(who, 0.08, "split")
    end
end

-- hit_at: when the racket has to be at the ball. done(x, y, z) is called at that moment.
local function relax(who) -- out of the ready stance
    if who.stance or who.clip ~= nil then
        ends_move(who, 0.12)
    end
end

-- Where the middle of the strings is at the hit: to the right, to the front, over the court. And how much higher than usual, for a ball at height h.
function book.touch(who, s, h)
    local arm, leg, toe = 1.0, 1.0, 0.03
    if who.body ~= nil then
        arm, leg, toe = who.body.arm, who.body.leg, who.body.toe
    end
    local hips = 0.84 * leg + toe
    local lift = h ~= nil and s.low ~= nil and math.clamp((h - hips) / arm - s.up, s.low, s.top) or 0.0
    if lift ~= 0.0 and moves.files() then
        lift = select(4, moves.clip(s.name, lift))
    end
    local right, front, up = moves.contact(s.name, lift)
    return right * arm, front * arm, hips + up * arm, lift * arm
end

-- Where the middle of the strings will be at the hit. The racket itself can't be asked: the game only knows where it was a moment ago.
function book.meets(who, w)
    local u, ww = place(who)
    if w.to ~= nil and clock < w.hit_at then
        local far = math.sqrt((w.to.u - u) ^ 2 + (w.to.w - ww) ^ 2)
        local share = math.min(book.SLIDE * (w.hit_at - clock) / math.max(far, 0.001), 1.0)
        u, ww = u + (w.to.u - u) * share, ww + (w.to.w - ww) * share
    end
    local right, front, up = book.touch(who, w.s, w.high)
    local x, y = world(u - front * who.side, ww - right * who.side, 0.0)
    return x, y, (who.side < 0.0 and court.z_you or court.z_her) + up
end

book.SLIDE = 6.0 -- so many metres a second a player is moved at most in the last steps to the ball
local function swing(who, kind, hit_at, done, spot)
    local s = STROKES[kind]
    local to = nil
    if spot ~= nil then -- where you have to stand for it
        local right, front = book.touch(who, s, spot.h)
        to = { u = spot.u + front * who.side, w = spot.w + right * who.side }
    end
    who.swing = { to = to, kind = kind, s = s, hit_at = hit_at, hit_at0 = hit_at, high = spot and spot.h, starts = hit_at - s.contact, done = done }
    who.goal = nil
end

local function serve_swing(who, done)
    local s = STROKES.serve
    relax(who)
    local hit_at = clock + 0.35 + s.contact
    who.swing = { kind = "serve", s = s, starts = clock + 0.35, hit_at = hit_at, hit_at0 = hit_at, done = done, serve = true }
    who.goal = nil
end

local function hand(who)
    local x, y, z = call("PED::GET_PED_BONE_COORDS", "h,u32,v3->v3", who.ped, LEFT_HAND, 0.1, 0.012, 0.022 + RADIUS) -- in the fingers, on the side of the palm
    if x == nil then
        x, y, z = strings(who)
    end
    return x, y, z
end

-- In the hand a ball is as big as a real one. In the air it's bigger, or nobody sees it from the other end.
function book.grows(size)
    if exists(ball.handle) and math.abs((ball.size or 0.0) - size) > 0.01 then
        ball.size = size
        call("OBJECT::_SET_OBJECT_SCALE", "h,f32->", ball.handle, size)
    end
end

-- The ball goes with the hand of this very moment. The game itself only knows where the hand was a moment ago.
function book.carry(who, k)
    book.grows(1.0)
    local x, y, z = hand(who)
    if k >= 1.0 and who.body.last ~= nil then
        local p = who.body:palm(RADIUS)
        local a, b, c = call("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", who.ped, p[1], p[2], p[3])
        if a ~= nil then
            x, y, z = a, b, c
        end
    end
    if x ~= nil then
        put_ball(x, y, z)
    end
end

local next_note = 0.0
local function note()
    if #paths > 0 then
        log(table.remove(paths, 1))
    end
    if DEMO and clock >= next_note then
        next_note = clock + 0.5
        for _, who in ipairs({ you, her }) do
            if who.ped ~= nil then
                local u, w = place(who)
                log(string.format("%s %s at %.1f %.1f, goal %s%s", state, who == you and "near" or "far", u, w, who.goal and string.format("%.1f %.1f", who.goal.u, who.goal.w) or "none",
                    who.stance and ", stance" or who.swing and ", swing" or ""))
            end
        end
    end
end

-- The bodies ----------------------------------------------------------------------------------------------------------------------------
-- Whose arms and legs are how long: measured once, while somebody stands still. The racket goes into the hand with the grip of the stroke.
function book.take(who, s)
    if moves == nil or not exists(who.ped) then
        return
    end
    local _, _, z = at(who.ped)
    local still = (who.fast or 0.0) < 0.2
    if who.body == nil or who.body.ped ~= who.ped or still and (who.body.rough or z ~= nil and math.abs(z - who.body.z) > 0.02) then -- or they were still coming down to the ground, or running
        who.body = moves.body(who.ped, who.side < 0.0 and court.z_you or court.z_her)
        if who.body == nil then
            return
        end
        who.body.z, who.body.rough = z or 0.0, not still or who.body.flat > 35.0
        who.size = math.clamp(who.body.arm, 0.9, 1.25)
        log(string.format("%s: arms %.2f, legs %.2f, middle %.2f, toes %.3f high, feet %.0f, hands %.2f", who == you and "you" or "her", who.body.arm, who.body.leg, who.body.high, who.body.toe, who.body.flat, who.body.hand))
    end
    local racket = call("WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX", "h,i32->h", who.ped, 0)
    if exists(racket) then
        who.body:take(racket, s.bevel)
        who.racket = racket
    end
end

-- Another stroke, another grip: the handle turns in the hand while the racket goes back.
local function regrip(who, s)
    local b = who.body
    if b ~= nil and b.bevel ~= nil and who.racket ~= nil and math.abs(s.bevel - b.bevel) > 0.001 and exists(who.racket) then
        local step = 9.0 * math.min(who.dt or 0.016, 0.05)
        b:take(who.racket, b.bevel + math.clamp(s.bevel - b.bevel, -step, step))
    end
end

-- Professionals have the racket back early: after the turn of the shoulders it goes on slowly, and the fast swing takes over where the racket turns around.
-- t: where the stroke is now, left: seconds until the hit. Gives where it is next, and how fast that is.
function book.goes(who, s, t, left)
    local clean = s.contact - left
    if clean >= t then
        return clean, 1.0
    end
    local meets, speed = s.contact * 0.55, 0.32
    local slow = meets - (left - (s.contact - meets)) * speed
    if slow <= t - 0.002 then
        return t, 0.0
    elseif slow <= t then -- time stands still for a moment: no reason to start the animation again
        return t, speed
    elseif slow - t > 0.012 then -- it began late
        return math.min(t + 0.8 * math.min(who.dt or 0.016, 0.05), slow), 0.8
    end
    return slow, speed
end

-- A swing goes on from where the racket already is, and around the hit it goes to the height of the ball.
function book.lead(who, w)
    if who.body == nil then
        return
    end
    if w.lift == nil then
        local _, _, _, lift = book.touch(who, w.s, w.high)
        w.lift = lift
    end
    regrip(who, w.s)
    local rate = 1.0
    if w.hold ~= nil then
        w.hold, rate = book.goes(who, w.s, w.hold, w.hit_at0 - clock)
    end
    who.want = { name = w.s.name, t = w.hold or math.max(clock - (w.hit_at0 - w.s.contact), 0.0), high = w.lift, rate = rate }
    if clock > w.hit_at0 + w.s.out then
        w.up = true
    end
end

-- The stroke is an animation of the game: clothes, hair and caps only follow those. It has to be in time with the clock. Without the files the bones do it.
function book.under(who)
    local p, b = who.want, who.body
    if p == nil then
        if who.clip ~= nil then -- back to the stance
            who.clip = nil
            if who.stance and who.base == nil and exists(who.ped) then
                book.waits(who, 0.4)
            end
        end
        return
    end
    local dict, name, long = moves.clip(p.name, p.high / b.arm, not b.man)
    if vise.anim.has_dict_loaded(dict) ~= true then
        who.clip, b.quiet = nil, false
        return
    end
    local c, rate = who.clip, p.rate
    local t = math.min(p.t, long)
    if c ~= nil and c.name == name and c.rate == rate and math.abs(math.min(c.t + (clock - c.at) * rate, long) - t) < 0.05 then
        return
    end
    local soft = rate == 0.0 and 0.1 or 0.06
    if c ~= nil and c.stroke ~= p.name then -- another stroke after all: as softly as there is time before the hit
        soft = math.clamp((STROKES[p.name].contact - t) * 0.4, 0.06, 0.16)
    end
    who.clip = { dict = dict, name = name, t = t, at = clock, rate = rate, began = c ~= nil and c.began or clock, stroke = p.name, since = c ~= nil and c.stroke == p.name and c.since or clock }
    who.stance, b.quiet, who.base = true, true, nil
    pcall(vise.anim.play, who.ped, dict, name, { blend_in = c == nil and 0.15 or soft, blend_out = 0.2, hold_last_frame = true, rate = math.max(rate, 0.001),
        start_phase = math.clamp((t + (rate > 0.0 and 0.012 * rate or -0.02)) / long, 0.0, 0.999), timeout = 1.0 })
end

-- Every tick, after everything else: the body does what the stroke wants, softly in and softly out again. A stroke may end a step further to the front. Then
-- the player stays there, and only the middle comes after.
function book.limbs(who, dt)
    local b = who.body
    if b == nil or b.ped ~= who.ped or not exists(who.ped) then
        who.want, who.posed, who.much, who.clip = nil, nil, 0.0, nil
        if who.holds and exists(who.ped) then
            who.holds = nil
            book.carry(who, 0.0)
        end
        return
    end
    if who.goal ~= nil and who.goal.speed ~= nil and (who.swing == nil or not who.swing.played) then
        local g = who.goal
        who.goal, who.want = nil, nil
        run_to(who, g.u, g.w, g.speed)
    end
    local was = who.much or 0.0
    if b.rough and was == 0.0 and who.want == nil and (who.fast or 0.0) < 0.1 and clock > (b.again or 0.0) then
        b.again = clock + 0.5
        book.take(who, STROKES.fore)
        return
    end
    if who.want ~= nil then
        if was < 1.0 then
            b:begin((who.fast or 0.0) < 0.1)
        end
        who.much, who.posed = 1.0, who.want
    else
        who.much = math.max(was - dt / (who.stance and 0.5 or 0.3), 0.0) -- who stays there lets the racket sink slowly, who runs needs the arms
    end
    book.under(who)
    local k = who.much * who.much * (3.0 - 2.0 * who.much)
    -- The game's own arms know nothing of the racket: in a run it went through the legs. In the ready stance the other hand holds it, too, and the wrist is the animation's.
    local based = book.based(who)
    local free = who.want == nil and who.clip == nil and not based and (not who.stance or (who.fast or 0.0) > 0.8)
    who.wrist = who.want == nil and math.clamp((who.wrist or 0.0) + (free and dt / 0.15 or -dt / 0.3), 0.0, 1.0) or 0.0
    local turn = who.wrist * who.wrist * (3.0 - 2.0 * who.wrist)
    local runs = free and (state == "rally" or state == "hers") and (who.fast or 0.0) > ((who.run or 0.0) > 0.0 and 1.4 or 2.0)
    who.run = who.want == nil and math.clamp((who.run or 0.0) + (runs and dt / 0.22 or -dt / 0.25), 0.0, 1.0) or 0.0
    local run = who.run * who.run * (3.0 - 2.0 * who.run)
    if who.much > 0.0 and who.posed ~= nil then
        local p = who.posed
        b.young = who.clip ~= nil and clock - who.clip.since or nil
        b:pose(p.name, p.t, p.high, k, dt)
        if who.want == nil and b.at ~= nil and not (who == you and clock - (you.moved or 0.0) < 0.1) then
            local back = was * was * (3.0 - 2.0 * was) - k
            local u, w = place(who)
            glide(who, u - b.at[2] * back * who.side, w - b.at[1] * back * who.side, 1.0)
        end
    else
        if who.posed ~= nil then
            who.posed = nil
            b:clear()
        end
        if based and who.racket ~= nil then
            if who.fist then -- the arm goes over into the animation, not from one picture to the next
                who.let = math.max((who.let or 1.0) - dt / 0.16, 0.0)
                if who.let > 0.0 and who.led ~= nil then
                    b:closes(who.let)
                    b:carries(who.led[1], who.let, who.led[2])
                else
                    who.fist, who.let, who.led = false, nil, nil
                    b:opens()
                end
            end
            regrip(who, STROKES.fore)
        elseif who.racket ~= nil and armed(who.ped) then
            b:closes(1.0)
            who.fist = true
            who.let, who.led = nil, nil
            if who.wrist > 0.0 then
                b:carries(turn, 1.0, run)
                who.led = { turn, run }
            end
        end
    end
    if b.led then
        who.fist = true
    elseif who.fist and who.clip ~= nil and clock > who.clip.began + 0.16 then -- the animation has its own fingers
        who.fist = false
        b:opens()
    elseif b.quiet and not based and who.want == nil and k > 0.0 and who.racket ~= nil and armed(who.ped) then
        b:closes(1.0 - k)
        if who.wrist > 0.0 then
            b:carries(turn, 1.0 - k, run)
        end
        who.fist = true
    end
    if who.holds then
        who.holds = nil
        book.carry(who, k)
    end
    who.want = nil
end

-- To the net, spread over the time until just before the hit and slower at the end. It used to turn them twice in the frame in which a stroke begins: 40 degrees, and a foot jumped 50 cm.
function book.faces(who, w, dt)
    local now = call("ENTITY::GET_ENTITY_HEADING", "h->f32", who.ped)
    if now ~= nil and clock < w.hit_at0 then
        local way = math.abs((facing(who.side) - now + math.pi) % (2.0 * math.pi) - math.pi)
        turn_to(who, facing(who.side), dt * math.clamp(1.6 * way / math.max(w.hit_at0 - 0.2 - clock, 0.05), 2.0, 12.0) / 14.0)
    end
end

local function work_swing(who, dt)
    local w = who.swing
    if w == nil then
        return
    end
    book.faces(who, w, dt)
    if not w.played then
        if clock < w.starts then
            if w.serve then -- the first moment of the serve already now, with the ball in the hand
                who.holds = true
                if (who.much or 0.0) == 0.0 then
                    book.take(who, w.s)
                end
                who.want = { name = w.s.name, t = 0.0, high = 0.0, rate = 0.0 }
            end
            return
        end
        w.played, w.began = true, clock
        if who.prep ~= nil then
            w.hold = who.prep.t
        elseif who.body == nil or (who.much or 0.0) == 0.0 then
            book.take(who, w.s)
        end
        if DEMO then
            swings = swings + 1
            log(string.format("SWING %d %s %s, hit in %.2f s", swings, who == you and "near" or "far", w.kind, w.hit_at - clock))
        end
        who.stance = true
        local ok, answer = true, nil
        if who.clip == nil and not moves.files() then
            ok, answer = pcall(vise.anim.play, who.ped, STANCE, "idle", { blend_in = 0.15, blend_out = 0.2, loop = true, timeout = 1.0 }) -- the files of the strokes aren't there
        end
        if not ok and not warned.play then
            warned.play = true
            log("a move didn't play: " .. tostring(answer))
        end
        if not w.serve then
            local x, y, z = at(who.ped)
            if x ~= nil then
                sound("whoosh", x, y, z, 0.25)
            end
        end
    end
    book.lead(who, w)
    if w.to ~= nil and clock < w.hit_at and (who.clip ~= nil or who.base ~= nil or not moves.files()) then -- never slides on the legs of the game
        glide(who, w.to.u, w.to.w, math.min(math.sqrt((w.to.u - (who.u or w.to.u)) ^ 2 + (w.to.w - (who.w or w.to.w)) ^ 2) / math.max(w.hit_at - clock, dt), book.SLIDE) * dt)
    end
    local x, y, z = strings(who)
    if x == nil then
        who.swing = nil
        return
    end
    if DEMO and (w.next_path == nil or clock >= w.next_path) and who.ped ~= nil then
        w.next_path = clock + 0.06
        w.path = w.path or {}
        local px, py, pz = at(who.ped)
        if px ~= nil then
            local pu, pw = on_court(px, py, pz)
            local u, ww = on_court(x, y, z)
            w.path[#w.path + 1] = string.format("%.2f:%.1f,%.1f,%.1f", clock - w.began, (ww - pw) * -who.side, (u - pu) * -who.side, z - pz)
        end
    end
    if w.serve and not w.over then
        local px, py, pz = at(who.ped)
        local age, contact = clock - w.began, w.hit_at - w.starts
        w.over = clock >= w.hit_at
        if not w.over then
            local left = math.max(contact - age, 0.0)
            local arm_up = 0.87 -- seconds before the hit the ball leaves the hand
            if left > arm_up or px == nil then
                who.holds = true
            elseif ball.x ~= nil then
                if w.tx == nil then
                    w.tx, w.ty, w.tz = ball.x, ball.y, ball.z
                end
                local share = math.clamp(1.0 - left / arm_up, 0.0, 1.0)
                local right, front, up = book.touch(who, w.s)
                local ex, ey = px + court.ax * -who.side * front + court.ay * -who.side * right, py + court.ay * -who.side * front - court.ax * -who.side * right
                local ez = (who.side < 0.0 and court.z_you or court.z_her) + up
                book.grows(1.0 + 0.5 * share)
                put_ball(w.tx + (ex - w.tx) * share, w.ty + (ey - w.ty) * share, w.tz + (ez - w.tz) * share + 4.905 * arm_up * arm_up * share * (1.0 - share)) -- as the earth pulls
            end
            return
        end
        book.grows(1.5)
        w.done(book.meets(who, w))
        w.done, w.hit_at = nil, clock
    elseif not w.serve and w.done ~= nil and clock >= w.hit_at then
        w.done(book.meets(who, w))
        w.done = nil
    end
    -- How well does the hit fit the move? Only for the log.
    local u, ww, h = on_court(x, y, z)
    if w.last ~= nil and dt > 0.0 and not w.serve then
        local ahead = (u - w.last) / dt * -who.side
        if ahead > (w.fast or 0.0) then
            w.fast, w.fast_at, w.fast_h = ahead, clock - w.hit_at, h
        end
    end
    w.last = u
    local leaves = clock > w.hit_at + w.s.out and (who.goal ~= nil and clock - who.goal.at > 0.05 or w.leaves)
    if w.done == nil and (leaves or clock >= w.hit_at + w.s.follow) then
        if w.fast ~= nil and (who.told or 0) < 8 then
            who.told = (who.told or 0) + 1
            log(string.format("%s of %s: racket fastest to the net (%.1f m/s) %.2f s after the hit, %.2f m high", w.kind, who == you and "you" or "her", w.fast, w.fast_at, w.fast_h))
        end
        who.swing = nil
        who.stands = false
        if w.path ~= nil then -- seconds: right, front, up from the middle of the body
            for i = 1, #w.path, 11 do
                paths[#paths + 1] = "PATH " .. w.kind .. " " .. table.concat(w.path, " ", i, math.min(i + 10, #w.path))
            end
        end
    end
end

-- Hitting the ball -----------------------------------------------------------------------------------------------------------------

local function other(who)
    return who == you and her or you
end

-- box: only for a serve, the side of the service box that it has to go to.
local function start_shot(who, flight, x, y, z, kind, box, good)
    shot = { by = who, flight = flight, count = (shot and state == "rally" and shot.count or 0) + 1, arc = 1, kind = kind, box = box }
    view.trail = {}
    sound("hit", x, y, z, (kind == "drop" or kind == "lob") and 0.6 or 1.0, nil, nil, hit_of(kind, box, good))
    if box ~= nil then
        local a, side = flight.arcs[1], who == you and "you" or "her"
        local miles = math.floor(math.sqrt(a.vu ^ 2 + a.vw ^ 2) * 2.237 * 2.9 + 0.5) -- the ball flies slower than a real one, so that you can get it
        book.count(side, "serves")
        if not score.second then
            book.count(side, "firsts")
        end
        score.stats[side].fastest = math.max(score.stats[side].fastest or 0, miles)
        view.flash = { miles .. " MPH", clock + 2.2 }
    end
    local far = other(who)
    far.plan = nil
    if rules.mode == 3 and who == her and shot.count >= 3 then
        cup.counts((shot.count - 1) // 2) -- your last ball came back, so it was in
    end
end

local function key_down(name)
    local ok, down = pcall(vise.input.is_down, name)
    return ok and down == true
end

-- Where you want it: the way you run at the moment of the hit.
local function wish()
    local side = (key_down("D") and 1.0 or 0.0) - (key_down("A") and 1.0 or 0.0)
    local deep = (key_down("W") and 1.0 or 0.0) - (key_down("S") and 1.0 or 0.0)
    local ok, lx = pcall(vise.input.pad_axis, "LX")
    local ok2, ly = pcall(vise.input.pad_axis, "LY")
    if ok and type(lx) == "number" and math.abs(lx) > 0.3 then
        side = lx
    end
    if ok2 and type(ly) == "number" and math.abs(ly) > 0.3 then
        deep = ly
    end
    return side, deep
end

-- A serve that touches the net and still falls into the box. It's played again.
function book.cord(u, w, h, land_u, land_w)
    local flight = { arcs = {}, from = clock, land_u = land_u, land_w = land_w, cord = true, first = 2 }
    local t = math.abs(u) / 15.0
    add_arc(flight, clock, u, w, h, -u / t, (land_w - w) * 0.7 / t, (NET_HIGH + 0.03 - h + 0.5 * G * t * t) / t).ends = clock + t
    local _, nw, nh = arc_at(flight.arcs[1], clock + t)
    add_arc(flight, clock + t, u < 0.0 and 0.03 or -0.03, nw, nh, land_u / 0.9, (land_w - nw) / 0.9, (RADIUS - nh + 0.5 * G * 0.81) / 0.9)
    for _ = 1, 9 do
        next_arc(flight)
    end
    return flight
end

-- A serve of anybody. good: 0 to 1, how fast. miss: does it go wrong?
function book.serve(who, x, y, z, box, land_w, good, miss)
    local u, w, h = on_court(x, y, z)
    h = math.max(h, 2.0)
    go("rally")
    shot = nil
    local out = -who.side
    local flight
    if miss then
        local how = math.random(3)
        flight = make_flight(u, w, h, out * (how == 2 and between(6.75, 7.7) or between(4.8, 5.8)), how == 3 and box * between(4.35, 4.9) or land_w, 1.05, how == 1)
    elseif math.random(100) <= 4 then
        flight = book.cord(u, w, h, out * between(3.0, 4.5), land_w)
    else
        flight = make_flight(u, w, h, out * (between(4.7, 5.5) + 0.4 * good), land_w, 1.42 - 0.5 * good, false, "top")
    end
    start_shot(who, flight, x, y, z, "serve", box, good)
end

local function you_hit(quality, kind)
    return function(x, y, z)
        if state ~= "rally" or shot == nil or shot.by == you then
            return
        end
        local side, deep = wish()
        local u, w, h = on_court(x, y, z)
        local _, hw = place(her)
        local miss = (1.0 - quality) * 2.0
        local land_w = (math.abs(side) > 0.2 and side * (2.8 + 0.75 * quality) or (hw > 0.0 and -1.6 or 1.6)) + between(-miss, miss)
        local land_u = (deep > 0.2 and 10.6 or deep < -0.2 and 6.0 or 8.8) + between(-miss, miss) * 1.2
        local speed = deep < -0.2 and 12.0 or 14.5 + 7.5 * quality
        if kind == "slice" and deep < -0.2 then
            kind, land_u, speed = "drop", 2.6 + between(-miss, miss) * 0.5, 7.5
            land_w = land_w * 0.8
        elseif kind == "slice" then
            speed = 12.0 + 4.0 * quality
        elseif kind == "lob" then
            land_u, land_w = 10.3 + between(-miss, miss) * 1.1, land_w * 0.8
        end
        local far = math.sqrt((land_u - u) ^ 2 + (land_w - w) ^ 2)
        start_shot(you, make_flight(u, w, h, land_u, land_w, kind == "lob" and 2.15 or far / speed, quality < 0.12 and math.random(3) == 1, kind), x, y, z, kind, nil, quality)
    end
end

-- When is the ball best to hit for somebody who stands there? Returns the time, the distance and where the ball is.
local function best_moment(who, from, to)
    local pu, pw = place(who)
    local best, found = 1e9, nil
    local flight = shot.flight
    local second = flight.arcs[flight.first + 1]
    local t = shot.box and math.max(from, second.t + 0.05) or from -- nobody may hit a serve before it touches the ground
    while t <= math.min(to, second.ends - 0.03) do
        local u, w, h = ball_at(flight, t)
        if u * who.side > 0.2 and h < 2.9 then
            local far = math.sqrt((u - pu) ^ 2 + (w - pw) ^ 2)
            local value = math.max(far - 0.8, 0.0) + (h > 2.1 and 0.25 + math.abs(h - 2.5) or math.max(h - 1.22, 0.0) * 2.0) + math.max(0.5 - h, 0.0) * 1.5
            if value < best then
                best, found = value, { t = t, far = far, u = u, w = w, h = h, right = (w - pw) * -who.side }
            end
        end
        t = t + 0.03
    end
    return found
end

-- kind: how the ball is hit. stretched: there's hardly time to get there.
local function stroke_for(spot, kind, stretched)
    if spot.h > 2.1 then -- lower than that, nobody can hit it over the head
        return "smash"
    end
    local side = spot.right >= -0.1 and "fore" or "back"
    if kind == "lob" then
        return side .. "_lob"
    elseif spot.h < (stretched and 0.95 or 0.62) then
        return side .. "_reach"
    end
    return (kind == "slice" or kind == "drop") and side .. "_slice" or side
end

local function you_swing(kind)
    if state == "yours" then
        local toss = you.swing
        if toss ~= nil then -- the second press while the ball is in the air: how close to the hit is it?
            if toss.serve and toss.done ~= nil and toss.tap == nil and clock > toss.hit_at - 0.7 then
                toss.tap = toss.hit_at - clock
            end
            return
        end
        if kind == "lob" then -- held, it shows the controls
            return
        end
        local u, w = place(you)
        if u > -9.0 then
            tip("Go back to the baseline to serve.", 3)
            return
        end
        serve_swing(you, function(x, y, z)
            local box = w >= 0.0 and -1.0 or 1.0 -- across the middle
            local land_w = math.clamp(box * 2.0 + wish() * 1.4, box > 0.0 and 0.4 or -3.8, box > 0.0 and 3.8 or -0.4)
            -- Without the second press it's a safe serve. With a good one it's fast, and with a bad one it may not be in.
            local tap = you.swing ~= nil and you.swing.tap or nil
            local good, miss = score.second and 0.45 or 0.6, false
            if tap ~= nil then
                good = tap < 0.17 and 1.0 or tap < 0.32 and 0.85 or 0.7
                miss = tap >= 0.32 and math.random(100) <= 45
                view.word = { tap < 0.17 and "PERFECT" or tap < 0.32 and "GOOD" or "EARLY", clock, tap < 0.17 }
            end
            book.serve(you, x, y, z, box, land_w, good, miss)
        end)
        return
    end
    if state ~= "rally" or you.swing ~= nil or shot == nil or shot.by == you then
        return
    end
    local spot = best_moment(you, clock + 0.12, clock + 0.85)
    if spot == nil or spot.far > levels.REACH[rules.level] then
        local x, y, z = at(me)
        -- Too far away, too early or too late: still the side on which the ball goes past
        local seen = spot or best_moment(you, clock + 0.12, clock + 9.0)
        if seen == nil then
            local _, ball_w = ball_at(shot.flight, clock)
            seen = { right = (ball_w - select(2, place(you))) * -you.side }
        end
        swing(you, stroke_for({ h = 1.0, right = seen.right }, kind, false), clock + 0.3, function() end)
        if x ~= nil then
            log("you missed: " .. (spot and string.format("%.1f m away", spot.far) or "the ball isn't here yet"))
        end
        return
    end
    -- Best is a press about a third of a second before the ball arrives.
    local quality = math.clamp(1.15 - math.abs(spot.t - clock - 0.36) / levels.TIMING[rules.level] - math.max(spot.far - levels.NEAR[rules.level], 0.0) * 0.4, 0.0, 1.0)
    log(string.format("you swing: %s %s, %.2f s before the ball, %.1f m away, %.1f m high, quality %.2f", kind or "top", stroke_for(spot, kind, spot.far > 1.6), spot.t - clock, spot.far, spot.h, quality))
    local early = spot.t - clock - 0.36
    view.word = { early > 0.2 and "EARLY" or early < -0.16 and "LATE" or quality > 0.92 and "PERFECT" or "GOOD", clock, quality > 0.92 }
    swing(you, stroke_for(spot, kind, spot.far > 1.6), spot.t, you_hit(quality, kind or "top"), spot)
end

-- The other player -----------------------------------------------------------------------------------------------------------------

local HOME = 12.6
-- PengVIn port: played in the title, they stood and watched 7 of 8 good serves go by on Medium. So they reach further and try again, and Hard and Pro hit harder.

-- What kind of shot? Over your head when you stand at the net, short when you stand far behind the line, and low when there's no time.
local function ai_kind(who, spot, stretched)
    local yu, dice = math.abs(place(other(who))), math.random(100)
    if spot.h > 2.1 then
        return "top"
    elseif yu < 6.5 and dice <= 20 + 15 * rules.level then
        return "lob"
    elseif yu > 13.2 and dice <= 4 * rules.level then
        return "drop"
    end
    return (stretched and dice <= 60 or dice <= 8) and "slice" or "top"
end

local function ai_shot(who, stretched, kind)
    return function(x, y, z)
        if state ~= "rally" or shot == nil or shot.by == who then
            return
        end
        local u, w, h = on_court(x, y, z)
        local _, yw = place(other(who))
        local slip = rules.mode ~= 3 and math.random(100) <= levels.SLIPS[rules.level][1] + levels.SLIPS[rules.level][2] * shot.count + math.max(shot.count - 8, 0) * 2 + (stretched and levels.LUNGE[rules.level] or 0)
        local land_w = math.random(100) <= 30 + 12 * rules.level and (yw > 0.0 and between(-3.4, -1.0) or between(1.0, 3.4)) or between(-2.2, 2.2)
        land_w = levels.aim(rules.level, yw, land_w)
        local land_u = -who.side * between(7.4, 10.2)
        local into_net = false
        if slip then
            if math.random(2) == 1 then
                into_net = true
            elseif math.random(2) == 1 then
                land_u = -who.side * between(12.4, 14.0)
            else
                land_w = (land_w > 0.0 and 1.0 or -1.0) * between(4.5, 5.6)
            end
        end
        local speed = 12.0 + 1.6 * rules.level + levels.POWER[rules.level] + between(0.0, 1.5) + (rules.mode == 3 and math.min(cup.run, 40) * 0.08 - 1.5 or 0.0) -- practice begins slower
        if kind == "slice" then
            speed = speed - 2.0
        elseif kind == "lob" and not slip then
            land_u = -who.side * between(9.6, 11.2)
        elseif kind == "drop" and not slip then
            land_u, land_w, speed = -who.side * between(2.4, 3.6), land_w * 0.8, 7.5
        end
        local far = math.sqrt((land_u - u) ^ 2 + (land_w - w) ^ 2)
        start_shot(who, make_flight(u, w, h, land_u, land_w, kind == "lob" and 2.15 or far / speed, into_net, kind), x, y, z, kind, nil, into_net and 0.3 or between(0.6, 1.0))
    end
end

local function will_be_out(flight, box)
    if flight.net_at ~= nil then
        return true
    elseif box ~= nil then
        return math.abs(flight.land_u) > BOX + 0.05 or flight.land_w * box < -0.05 or math.abs(flight.land_w) > WIDE + 0.05
    end
    return math.abs(flight.land_u) > LONG or math.abs(flight.land_w) > WIDE
end

-- Looks once where the ball will be, runs there and swings when it comes.
local function make_plan(who)
    local flight = shot.flight
    if will_be_out(flight, shot.box) then
        who.plan = { leave = true }
        return
    end
    local pu, pw = place(who)
    local bounce, second = flight.arcs[flight.first].ends, flight.arcs[flight.first + 1]
    local best, plan = 1e9, nil
    local t = bounce + 0.18
    while t < second.ends - 0.08 do
        local u, w, h = ball_at(flight, t)
        for _, side in ipairs({ 1.0, -1.0 }) do
            local s = side > 0.0 and STROKES.fore or STROKES.back -- side 1: the ball is on the right
            local gu, gw = u + s.front * who.side, w + s.right * who.side
            local way = math.sqrt((gu - pu) ^ 2 + (gw - pw) ^ 2)
            local need = math.max(way - 0.6, 0.0) / levels.FEET[rules.mode == 3 and 3 or rules.level] + 0.45
            local have = t - clock
            local value = math.max(need - have, 0.0) * 20.0 + math.max(0.72 - h, 0.0) * 5.0 + math.max(h - 1.25, 0.0) * 4.0 + way * 0.3 + (side < 0.0 and 0.15 or 0.0)
            if value < best then
                best, plan = value, { t = t, u = gu, w = gw, stretched = need > have - 0.15 }
            end
        end
        t = t + 0.05
    end
    who.plan = plan or { leave = true }
    if plan ~= nil then
        run_to(who, plan.u, plan.w, 3.0)
    end
end

local function stance(who)
    if not who.stance and who.goal ~= nil and who.swing == nil then
        local u, w = place(who)
        local there = math.abs(u - who.goal.u) + math.abs(w - who.goal.w) < 0.7
        local k = who.goal.off
        if k ~= nil then -- the faster they come, the longer it takes to stop: the run fades out over a metre at full speed. And nobody runs on past the place
            local far = math.sqrt((u - who.goal.u) ^ 2 + (w - who.goal.w) ^ 2)
            k.near = math.min(k.near or far, far)
            there = there or far < (who.fast or 0.0) * 0.12 or far > k.near + 0.25 and k.near < 1.5
        end
        if there then -- the last metre in small steps, with the eyes on the net already
            who.goal.steps, who.goal.off, who.goal.turn = 2.6, nil, nil
            who.stance = true
        end
    end
end

-- Off to the ball: a quick turn, and then they run at once. 2.3 metres after 0.6 seconds, measured. Without this it was half a metre.
function book.dash(who, dt)
    local g = who.goal
    if g ~= nil and g.off ~= nil and who.swing == nil then -- the steps turn them by whole 45 degrees, the rest goes into the first 0.3 seconds
        local k = g.off
        local part = math.min(dt / 0.3, 1.0 - (k.turned or 0.0))
        g.turn, k.turned = nil, (k.turned or 0.0) + part
        local u, w = place(who)
        k.u, k.w = k.u or u, k.w or w
        local ran, due = math.sqrt((u - k.u) ^ 2 + (w - k.w) ^ 2), math.max(clock - k.at - 0.15, 0.0)
        if who.plan ~= nil and ran < 2.0 * math.min(due, 0.6) then -- PengVIn port: the run start doesn't always carry them in the title. Then it's done from here, half as fast as it should be at least
            glide(who, g.u, g.w, 3.2 * dt)
        end
        if part > 0.0 then
            local now = call("ENTITY::GET_ENTITY_HEADING", "h->f32", who.ped)
            if now ~= nil then
                call("ENTITY::SET_ENTITY_HEADING", "h,f32->", who.ped, (now + k.rest * part) % (2.0 * math.pi))
            end
        elseif not who.stance and (clock - k.at) * k.rate > 0.6 then -- the turn is over: from now on they keep their eye on the place, in a gentle curve
            local x, y = world(g.u, g.w, 0.0)
            local px, py = at(who.ped)
            local now = call("ENTITY::GET_ENTITY_HEADING", "h->f32", who.ped)
            if px ~= nil and now ~= nil and (x - px) ^ 2 + (y - py) ^ 2 > 0.4 then
                local off = (math.atan2(px - x, y - py) - now + math.pi) % (2.0 * math.pi) - math.pi
                call("ENTITY::SET_ENTITY_HEADING", "h,f32->", who.ped, (now + math.clamp(off, -3.0 * dt, 3.0 * dt)) % (2.0 * math.pi))
            end
        end
        if who.stance then -- there
            g.off = nil
        elseif clock > k.ends then -- a long way: from here on the game runs by itself
            g.off = nil
            local x, y, z = world(g.u, g.w, 0.0)
            call("TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", who.ped, x, y, z, g.pace, NONE, false, 0, -1.0)
        end
        return
    end
    if g == nil or g.turn == nil or who.swing ~= nil then
        return
    end
    turn_to(who, g.turn, dt * 1.3)
    local now = call("ENTITY::GET_ENTITY_HEADING", "h->f32", who.ped) or g.turn
    if math.abs((g.turn - now + math.pi) % (2.0 * math.pi) - math.pi) < 0.4 or clock > g.at + 0.3 then
        g.turn = nil
        local x, y, z = world(g.u, g.w, 0.0)
        call("TASK::TASK_GO_TO_COORD_ANY_MEANS", "h,v3,f32,h,b,u32,f32->", who.ped, x, y, z, g.pace, NONE, false, 0, -1.0)
        pcall(call, "PED::FORCE_PED_MOTION_STATE", "h,u32,b,i32,b->b", who.ped, vise.joaat(g.pace > 2.5 and "motionstate_sprint" or g.pace > 1.5 and "motionstate_run" or "motionstate_walk"), false, 0, false)
    end
end

-- The last steps to a place, and the ready stance there. True while it's small steps.
function book.walks(who, dt)
    if who.goal == nil or who.goal.steps == nil or who.swing ~= nil or who.want ~= nil then
        return false
    end
    local u, w = place(who)
    local du, dw = who.goal.u - u, who.goal.w - w
    local far = math.sqrt(du * du + dw * dw)
    if far > (who.pace ~= nil and who.base ~= nil and string.sub(who.base.kind, 1, 3) == "go_" and 0.07 or 0.2) then
        book.steps(who, dw * -who.side, du * -who.side, math.min(who.goal.steps, 0.9 + far * 5.0), dt)
    elseif who.base == nil or string.sub(who.base.kind, 1, 3) == "go_" then
        book.waits(who, 0.16)
    end
    return true
end

function book.looks(who, dt) -- to the net, as fast as people turn, and slower at the end
    local now = call("ENTITY::GET_ENTITY_HEADING", "h->f32", who.ped) or 0.0
    turn_to(who, facing(who.side), dt * math.clamp(6.0 * math.abs((facing(who.side) - now + math.pi) % (2.0 * math.pi) - math.pi), 1.5, 8.0) / 14.0)
end

-- PengVIn port: before a serve nobody did that. She stood there sideways with her arms down, and out of that the run start took 0.75 seconds to move her at all,
-- measured in the title. Now she's ready and looks at you, as in a rally.
function book.expects(who, dt)
    if who.goal == nil or who.swing ~= nil or who.want ~= nil or who.goal.speed ~= nil or not exists(who.ped) then
        return
    end
    stance(who)
    if who.stance then
        who.goal.steps = who.goal.steps or 2.6
        book.walks(who, dt)
        book.looks(who, dt)
    end
end

local function ai_turn(who, dt)
    book.dash(who, dt)
    if book.walks(who, dt) then
        -- small steps
    elseif who.goal ~= nil and who.goal.off == nil and who.swing == nil and clock > who.goal.at + 0.1 then -- moved from here, the steps lose their own way
        glide(who, who.goal.u, who.goal.w, 1.6 * dt)
    end
    if who.goal ~= nil and who.goal.turn == nil and who.swing == nil then -- nearly there: into the stance, and eyes to the net again
        stance(who)
        if who.stance then
            book.looks(who, dt)
        end
    end
    if shot.by == who then
        run_to(who, HOME * who.side, math.clamp(-(shot.flight.land_w or 0.0) * 0.15, -0.8, 0.8), 2.0)
        stance(who)
        return
    end
    if who.plan == nil and clock > shot.flight.from + levels.AWAKE[rules.mode == 3 and 4 or rules.level] - 0.15 then -- nobody reacts at once
        make_plan(who)
    end
    local p = who.plan
    if p ~= nil and not p.leave and not p.done and who.swing == nil and clock >= p.t - STROKES.fore.contact - 0.12 then
        local u, w, h = ball_at(shot.flight, p.t)
        local pu, pw = place(who)
        local far, gets = math.sqrt((u - pu) ^ 2 + (w - pw) ^ 2), levels.GETS[rules.level]
        if far > gets and clock < p.t - STROKES.fore.contact - 0.03 then -- still running: a few more steps
            return
        end
        if far > gets and (p.tries or 0) < 3 and (p.tries ~= nil or math.random(100) <= levels.AGAIN[rules.level]) then
            -- Too late for the place they wanted, but the ball still comes past them: they take it there. It used to end here, without a swing.
            p.tries = (p.tries or 0) + 1
            local late = best_moment(who, clock + STROKES.fore.contact + 0.08, clock + 2.0)
            if late ~= nil and late.t > p.t + 0.04 and late.far <= gets + 1.5 then
                p.t, p.stretched = late.t, true
                run_to(who, late.u + STROKES.fore.front * who.side, late.w + (late.right >= 0.0 and STROKES.fore or STROKES.back).right * who.side, 3.0)
                return
            end
        end
        p.done = true
        if shot.box ~= nil then
            log(string.format("the serve comes back: %s, %.1f m away %.2f s before the ball, %d more tries", far <= gets and "yes" or "no", far, p.t - clock, p.tries or 0))
        end
        local spot = { h = h, right = (w - pw) * -who.side, u = u, w = w }
        if far <= gets then
            local kind = ai_kind(who, spot, p.stretched)
            swing(who, stroke_for(spot, kind, p.stretched), p.t, ai_shot(who, p.stretched, kind), spot)
        end
    end
end

-- While the ball is on its way, the racket already goes back: beside the head for a forehand, with both hands behind the other shoulder for a backhand. So
-- you also see early what it will be. The swing takes over from there.
function book.prepare(who, dt)
    who.dt = dt
    local t, w, s = nil, nil, nil
    local x, y = at(who.ped)
    if x ~= nil and dt > 0.0 then -- nobody holds the racket back while they run, and the arms would go through the body
        local fast = who.px ~= nil and math.sqrt((x - who.px) ^ 2 + (y - who.py) ^ 2) / dt or 0.0
        who.fast = (who.fast or 0.0) + (math.min(fast, 9.0) - (who.fast or 0.0)) * math.min(dt * 12.0, 1.0)
        who.px, who.py = x, y
    end
    if state == "rally" and shot ~= nil and shot.by ~= who and exists(who.ped) then
        if who.swing ~= nil then
            if not who.swing.played then
                t, s = who.swing.hit_at, who.swing.s
            end
        elseif who.ai and who.plan ~= nil and not who.plan.leave and not who.plan.done then
            t, w = who.plan.t, who.plan.w
        elseif not who.ai and shot.spot ~= nil then
            t = shot.spot.t
            w = select(2, place(who))
        end
    end
    local left = t ~= nil and t - clock or 9.0
    local walks = who.swing == nil or not who.swing.played -- an animation would hold the legs
    if walks and who == you then
        walks = clock - (you.moved or -9.0) < 0.15
    elseif walks then
        local u, ww = place(who)
        walks = who.goal ~= nil and math.abs(u - who.goal.u) + math.abs(ww - who.goal.w) > 0.7
    end
    if walks or left > 0.95 or left < -0.1 or w == nil and s == nil or (who.fast or 0.0) > (who.ai and who.stance and 2.4 or who.prep ~= nil and 1.0 or 0.6) then -- the last steps into the right place are slow enough
        if who.swing == nil or who.swing.played then
            who.prep = nil
        end
        return
    end
    local p = who.prep
    if p == nil then
        if s == nil then
            local _, ball_w = ball_at(shot.flight, t)
            s = (ball_w - w) * -who.side >= -0.1 and STROKES.fore or STROKES.back
        end
        p = { s = s, began = clock }
        who.prep = p
        if (who.much or 0.0) == 0.0 then
            book.take(who, s)
        end
    end
    p.s = s or p.s
    if p.of ~= p.s then -- how high the ball will be is known already: both arms go back the way they will be needed, and nothing has to change over later
        local h = who.swing ~= nil and who.swing.high or nil
        if h == nil and shot ~= nil and shot.flight ~= nil then
            h = select(3, ball_at(shot.flight, t))
        end
        p.of, p.high = p.s, select(4, book.touch(who, p.s, h))
    end
    local much = math.clamp((clock - p.began) / 0.42, 0.0, 1.0)
    local rate = much < 1.0 and p.s.ready / 0.42 or 0.0
    if much < 1.0 or s == nil then
        p.t = math.max(p.s.ready * much, p.t or 0.0)
    else
        p.t, rate = book.goes(who, p.s, math.max(p.t or 0.0, p.s.ready), left)
    end
    regrip(who, p.s)
    who.want = { name = p.s.name, t = p.t, high = p.high, rate = rate }
end

-- The rally ------------------------------------------------------------------------------------------------------------------------

local function judge()
    local flight = shot.flight
    while flight.arcs[shot.arc] ~= nil and clock >= flight.arcs[shot.arc].ends do
        local a = flight.arcs[shot.arc]
        local u, w = arc_at(a, a.ends)
        if (flight.net_at ~= nil or flight.cord) and shot.arc == 1 then
            local x, y, z = world(u, w, 0.6)
            sound("net", x, y, z, flight.cord and 0.5 or 0.9)
        else
            if a.vh ~= 0.0 or a.h > 0.2 then
                local x, y, z = world(u, w, 0.0)
                sound("bounce", x, y, z, math.max(0.9 - 0.25 * (shot.arc - flight.first), 0.1))
            end
            local far = other(shot.by)
            local whose, theirs = shot.by == you and "you" or "her", shot.by == you and "her" or "you"
            if state == "rally" and shot.arc == flight.first then
                local long, wide = math.abs(u) - (shot.box and BOX or LONG), math.abs(w) - WIDE
                local miss = math.max(long, wide, shot.box and -w * shot.box or -9.0) -- how far behind a line the middle of the ball is
                local inside = u * far.side > 0.0 and miss <= 0.05
                if flight.net_at == nil and math.abs(miss - 0.05) < 0.1 then -- so close that everybody wants to see it again
                    shot.close = { flight = flight, t = a.ends, u = u, w = w, vu = a.vu, vw = a.vw, out = not inside, side = wide == miss or shot.box ~= nil and long ~= miss }
                end
                if shot.box ~= nil and inside then
                    if flight.cord then
                        book.fault(true)
                    elseif not score.second then
                        book.count(whose, "first_in")
                    end
                elseif shot.box ~= nil then
                    book.fault(false)
                elseif flight.net_at ~= nil then
                    point_to(theirs, "Net.", "errors")
                elseif not inside then
                    point_to(theirs, "Out!", "errors")
                end
            elseif state == "rally" and shot.arc == flight.first + 1 then
                if shot.count == 1 then
                    point_to(whose, "Ace!", "aces")
                else
                    point_to(whose, "Winner!", "winners")
                end
            end
        end
        shot.arc = shot.arc + 1
    end
end

local function show_ball()
    if shot == nil then
        return
    end
    local u, w, h = ball_at(shot.flight, clock)
    local x, y, z = world(u, w, h)
    -- In the last moment before a hit the few centimetres that are missing: it goes to where the strings will be.
    for _, who in ipairs({ you, her }) do
        local s = who.swing
        if s ~= nil and s.done ~= nil and not s.serve and s.played and shot.by ~= who and state == "rally" and s.hit_at - clock < 0.15 and s.hit_at > clock then
            local sx, sy, sz = book.meets(who, s)
            local hx, hy, hz = world(ball_at(shot.flight, s.hit_at))
            sx, sy, sz = x + sx - hx, y + sy - hy, z + sz - hz
            if (sx - x) ^ 2 + (sy - y) ^ 2 + (sz - z) ^ 2 < 9.0 then
                local share = 1.0 - (s.hit_at - clock) / 0.15
                x, y, z = x + (sx - x) * share, y + (sy - y) * share, z + (sz - z) * share
            end
        end
    end
    if math.abs(u) > LONG + 5.0 or math.abs(w) > WIDE + 4.0 then -- far outside the ground may rise
        z = math.max(z, (ground(x, y, z) or -999.0) + RADIUS)
    end
    put_ball(x, y, z)
end

-- What is drawn ---------------------------------------------------------------------------------------------------------------------
-- The scoreboard is built like the one of the US Open on television: navy, a yellow ball for the server, the sets, the points in a white box and
-- a yellow tab for the big points. The ring on the ground is the one of tennis in GTA V. VISE's ui_kit draws both with the game's own sprites,
-- because its overlay is much too bright beside the game's screens in HDR. Without the kit there is a plain board in the same colours.

-- Where the letters are in board.png (made by mod-tools/tennis-anyone/board_art.js): x, y, width, how far the letter starts before its place, how far to the next.
local ART = require("tennis_letters")
local hud = { WHITE = { 255, 255, 255, 1 }, YELLOW = { 255, 200, 30, 1 }, shown = 0.0, tab = 0.0 }
-- The looks of the scoreboard. Each has its own panel in boards.png, in the same order. ink: names and numbers. dim: the country. box: behind the
-- points, on_box: the points. win: a set that's won. tab: the label above it, on_tab: its letters. low, high: rows of the table, line: the line in it.
hud.STYLES = {
    { name = "US Open", ink = { 255, 255, 255, 1 }, dim = { 214, 226, 255, 1 }, box = { 255, 255, 255, 1 }, on_box = { 5, 17, 66, 1 }, win = { 255, 200, 30, 1 },
        tab = { 255, 200, 30, 1 }, on_tab = { 5, 17, 66, 1 }, low = { 5, 17, 66, 0.95 }, high = { 10, 27, 88, 0.95 }, line = { 255, 200, 30, 1 } },
    { name = "Australian Open", ink = { 255, 255, 255, 1 }, dim = { 208, 238, 255, 1 }, box = { 8, 34, 92, 1 }, on_box = { 255, 255, 255, 1 }, win = { 214, 255, 60, 1 },
        tab = { 214, 255, 60, 1 }, on_tab = { 8, 34, 92, 1 }, low = { 0, 94, 166, 0.95 }, high = { 0, 112, 192, 0.95 }, line = { 214, 255, 60, 1 } },
    { name = "Roland Garros", ink = { 255, 255, 255, 1 }, dim = { 255, 226, 208, 1 }, box = { 10, 74, 50, 1 }, on_box = { 255, 255, 255, 1 }, win = { 255, 228, 130, 1 },
        tab = { 10, 74, 50, 1 }, on_tab = { 255, 255, 255, 1 }, low = { 164, 60, 26, 0.95 }, high = { 184, 72, 34, 0.95 }, line = { 10, 74, 50, 1 } },
    { name = "Wimbledon", ink = { 255, 255, 255, 1 }, dim = { 200, 228, 206, 1 }, box = { 91, 42, 134, 1 }, on_box = { 255, 255, 255, 1 }, win = { 240, 216, 120, 1 },
        tab = { 91, 42, 134, 1 }, on_tab = { 255, 255, 255, 1 }, low = { 8, 58, 34, 0.95 }, high = { 12, 76, 46, 0.95 }, line = { 91, 42, 134, 1 } },
    { name = "Vice City", ink = { 255, 255, 255, 1 }, dim = { 255, 176, 226, 1 }, box = { 255, 45, 150, 1 }, on_box = { 255, 255, 255, 1 }, win = { 70, 238, 242, 1 },
        tab = { 53, 234, 240, 1 }, on_tab = { 40, 8, 80, 1 }, low = { 30, 8, 62, 0.95 }, high = { 46, 12, 86, 0.95 }, line = { 255, 45, 150, 1 } },
    { name = "Leonida Sunset", ink = { 255, 255, 255, 1 }, dim = { 255, 232, 214, 1 }, box = { 255, 255, 255, 1 }, on_box = { 142, 30, 106, 1 }, win = { 255, 236, 120, 1 },
        tab = { 255, 211, 106, 1 }, on_tab = { 112, 22, 92, 1 }, low = { 128, 34, 106, 0.95 }, high = { 150, 46, 116, 0.95 }, line = { 255, 146, 64, 1 } },
    { name = "TAA Tour", ink = { 255, 255, 255, 1 }, dim = { 208, 202, 246, 1 }, box = { 38, 190, 140, 1 }, on_box = { 28, 18, 70, 1 }, win = { 126, 244, 196, 1 },
        tab = { 38, 190, 140, 1 }, on_tab = { 28, 18, 70, 1 }, low = { 52, 40, 108, 0.95 }, high = { 66, 52, 130, 0.95 }, line = { 38, 190, 140, 1 } },
    { name = "Retro TV", ink = { 255, 236, 70, 1 }, dim = { 255, 255, 255, 1 }, box = { 206, 22, 34, 1 }, on_box = { 255, 255, 255, 1 }, win = { 255, 255, 255, 1 },
        tab = { 206, 22, 34, 1 }, on_tab = { 255, 255, 255, 1 }, low = { 14, 30, 148, 0.95 }, high = { 20, 40, 170, 0.95 }, line = { 255, 236, 70, 1 } },
}
hud.look = math.clamp(BOARD, 1, #hud.STYLES)
hud.SAMPLE = { { name = "CAMINOS", country = "USA", sets = { { 6, true }, { 5, false } }, points = "40", serving = true }, { name = "DUVAL", country = "USA", sets = { { 4, false }, { 4, false } }, points = "15" } }

function hud.ready()
    if hud.draw == nil and hud.failed == nil then
        local ok, draw = pcall(require, "ui_kit_draw")
        hud.draw = ok and type(draw) == "table" and type(draw.image) == "function" and draw or nil
        hud.failed = hud.draw == nil
        if hud.draw ~= nil then
            local fine, picture = pcall(hud.draw.picture, SOUNDS .. "board.png")
            hud.picture = fine and picture or nil
            if hud.picture == nil then
                log("no scoreboard picture. Is the folder tennis_anyone in the scripts folder?")
            end
            fine, picture = pcall(hud.draw.picture, SOUNDS .. "boards.png")
            hud.panels = fine and picture or nil
        end
    end
    return hud.draw ~= nil
end

-- A part of board.png.
function hud.part(x, y, w, h, colour, px, py, pw, ph)
    hud.draw.image(hud.picture, x, y, w, h, colour, { px / 1024, py / 1024, (px + pw) / 1024, (py + ph) / 1024 })
end

function hud.width(text, size)
    text = lobby.words.board(text)
    local long = 0.0
    for letter in text:gmatch(".") do
        local a = ART[letter] or ART[" "]
        long = long + a[5] * size / 64
    end
    return long
end

-- y is the top of the capitals. align: 0 left, 1 middle, 2 right.
function hud.text(text, x, y, size, colour, align)
    text = lobby.words.board(text)
    local k = size / 64
    x = x - hud.width(text, size) * (align or 0) / 2
    for letter in text:gmatch(".") do
        local a = ART[letter] or ART[" "]
        if letter ~= " " and a[3] > 6 then
            hud.part(x - a[4] * k, y - 11 * k, a[3] * k, 76 * k, colour, a[1], a[2], a[3], 76)
        end
        x = x + a[5] * k
    end
    return x
end

local function project(x, y, z)
    local sx, sy = buffer.create(4), buffer.create(4)
    if call("GRAPHICS::GET_SCREEN_COORD_FROM_WORLD_COORD", "v3,buf,buf->b", x, y, z, sx, sy) ~= true then
        return nil
    end
    return buffer.readf32(sx, 0), buffer.readf32(sy, 0)
end

-- A circle on the ground as the camera sees it: its middle and its size on the screen.
local function ring_at(u, w, size)
    local left, right, top, low = 1e9, -1e9, 1e9, -1e9
    for i = 0, 7 do
        local a = i / 4 * math.pi
        local x, y, z = world(u + math.cos(a) * size, w + math.sin(a) * size, 0.03)
        local sx, sy = project(x, y, z)
        if sx == nil then
            return nil
        end
        left, right, top, low = math.min(left, sx), math.max(right, sx), math.min(top, sy), math.max(low, sy)
    end
    return { x = left, y = top, w = right - left, h = low - top }
end

-- The game's own markers: solid things of light like the ones of its races, so your legs and your racket hide what's behind them. A script has to show
-- the game a record of its own for it, and that one can only be found by looking for it. If it isn't there, the ring is drawn on the screen instead.
local marks = { list = {} }

function marks.ready()
    if marks.record == nil and not marks.failed then
        marks.failed = true
        local base = call("VISE::_GAME_IMAGE_BASE", "->u64")
        if type(base) == "string" and #base == 18 and type(vise.memory) == "table" then
            local start = tonumber(base:sub(-8), 16) + tonumber(base:sub(3, -9), 16) * 4294967296
            for _, part in ipairs({ { 0x29EB2A7, 32 }, { 0x29EAA80, 4096 }, { 0x29EBA70, 4096 }, { 0x29ECA60, 4096 } }) do -- where it is in 1.0.2.1, and around it
                local ok, bytes = pcall(vise.memory.read, start + part[1], part[2])
                for i = 16, ok and bytes ~= nil and part[2] - 8 or 0 do
                    if buffer.readu32(bytes, i) == 0x474B79D6 and buffer.readu32(bytes, i + 4) == 0x5BEAAD65 then
                        marks.record = start + part[1] + i - 16
                        break
                    end
                end
                if marks.record ~= nil then
                    break
                end
            end
        end
        log("markers of the game: " .. tostring(marks.record ~= nil))
    end
    return marks.record ~= nil
end

function marks.drop(name)
    local one = marks.list[name]
    if one ~= nil then
        marks.list[name] = nil
        call("GRAPHICS::_REMOVE_MARKER", "i32->i32", one.id)
    end
end

-- A band of light around a place on the ground. wide is all of it, much 0 to 1. The game can't move one, so it's a new one whenever something changes.
function marks.put(name, x, y, z, wide, high, colour, much)
    local one = marks.list[name]
    if one ~= nil and one.colour == colour and math.abs(one.x - x) + math.abs(one.y - y) + math.abs(one.z - z) < 0.004 and math.abs(one.wide - wide) < 0.004 and math.abs(one.much - much) < 0.02 then
        return
    end
    marks.drop(name)
    local b = buffer.create(0x60)
    buffer.writeu32(b, 0x00, marks.record % 4294967296)
    buffer.writeu32(b, 0x04, math.floor(marks.record / 4294967296))
    buffer.writeu32(b, 0x08, vise.joaat("markertype_cylinder"))
    buffer.writef32(b, 0x18, x)
    buffer.writef32(b, 0x1C, y)
    buffer.writef32(b, 0x20, z)
    buffer.writeu32(b, 0x28, vise.joaat(colour))
    buffer.writef32(b, 0x48, wide)
    buffer.writef32(b, 0x4C, wide)
    buffer.writef32(b, 0x50, high)
    buffer.writef32(b, 0x58, much)
    local id = call("GRAPHICS::_CREATE_MARKER", "sbuf->i32", b)
    if type(id) == "number" and id > 0 then
        marks.list[name] = { id = id, x = x, y = y, z = z, wide = wide, much = much, colour = colour }
    end
end

-- Every tick: the ring of the match.
function marks.work()
    local r = view.ring
    if r == nil or court == nil or lobby.dark > 0.0 or not marks.ready() then
        marks.drop("ring")
        return
    end
    local x, y, z = world(r.u, r.w, 0.01)
    marks.put("ring", x, y, z, r.size * 2.0, 0.055, r.now and "COLOR_YELLOW_BRIGHT" or "COLOR_WHITE", math.floor((r.alpha or 1.0) * 8.0) / 8.0)
end

local function update_view()
    if state == "rally" and shot ~= nil and ball ~= nil and ball.x ~= nil then
        local world_trail = view.world_trail
        if world_trail == nil or view.trail_of ~= shot then
            world_trail, view.trail_of = {}, shot
        end
        world_trail[#world_trail + 1] = { ball.x, ball.y, ball.z }
        while #world_trail > 9 do
            table.remove(world_trail, 1)
        end
        local trail = {}
        for _, p in ipairs(world_trail) do
            local sx, sy = project(p[1], p[2], p[3])
            if sx ~= nil then
                trail[#trail + 1] = { sx, sy }
            end
        end
        view.world_trail, view.trail = world_trail, trail
    else
        view.trail, view.world_trail = nil, nil
    end
    local ring = nil
    if (state == "yours" or state == "hers") and not you.ai and you.wait ~= nil and you.swing == nil then
        local u, w = place(you)
        if (u - you.wait.u) ^ 2 + (w - you.wait.w) ^ 2 > 1.1 then -- only while you have to go there
            ring = { u = you.wait.u, w = you.wait.w, size = 0.55 }
        end
    elseif state == "rally" and shot ~= nil and shot.by == her and not you.ai and not will_be_out(shot.flight, shot.box) and you.swing == nil then
        if shot.spot == nil then
            -- Where the ball comes at a good height, not too far behind the line. The ring is beside it, on the side you come from.
            local flight = shot.flight
            local bounce, second = flight.arcs[flight.first].ends, flight.arcs[flight.first + 1]
            local pu, pw = place(you)
            local best, t = 1e9, bounce + 0.15
            while t < second.ends - 0.08 do
                local u, w, h = ball_at(flight, t)
                local s = pw > w + 0.3 and STROKES.back or STROKES.fore
                local way = math.sqrt((u - s.front - pu) ^ 2 + (w - s.right - pw) ^ 2)
                local value = math.max(math.abs(h - 1.05) - 0.25, 0.0) * 4.0 + math.max(-u - 14.0, 0.0) + way * 0.3 + math.max(way - 0.8 - (t - clock) * 4.5, 0.0) * 5.0
                if value < best then
                    best, shot.spot = value, { t = t, u = u - s.front, w = w - s.right }
                end
                t = t + 0.04
            end
            shot.spot = shot.spot or { t = bounce, u = -LONG, w = 0.0 }
        end
        local left = shot.spot.t - clock
        if left > 0.05 then
            -- One ring that closes until it's time to swing, and then it's as yellow as the ball.
            shot.seen = shot.seen or clock
            ring = { u = shot.spot.u, w = shot.spot.w, size = 0.5 + levels.RING[rules.level] + math.clamp(left - 0.6, 0.0, 1.0) * 0.35, now = left < 0.6, alpha = math.min((clock - shot.seen) / 0.15, 1.0) }
        end
    end
    if ring ~= nil and not marks.ready() then
        for k, v in pairs(ring_at(ring.u, ring.w, ring.size) or {}) do
            ring[({ x = "x", y = "y", w = "wide", h = "high" })[k]] = v
        end
    end
    view.ring = ring
end

-- The board: rows of { name, country, sets = { { games, won } }, points, serving }. sample: a word for the label, when it's only there to look at.
function hud.board(rows, dt, sample)
    local ROW, SIZE, COLUMN, BOX_WIDE = 42, 26, 36, 46
    local d, k, look = hud.draw, SIZE / 64, hud.STYLES[hud.look]
    hud.shown = math.min(hud.shown + dt / 0.3, 1.0)
    local wide = 0.0
    for _, row in ipairs(rows) do
        wide = math.max(wide, hud.width(row.name, SIZE) + 10 + hud.width(row.country, SIZE * 0.56))
    end
    wide = math.max(wide, 190.0)
    local sets = #rows[1].sets
    local ball_x = 18 + wide + 16
    local numbers = ball_x + 24 + 10
    local full = numbers + COLUMN * sets + (rows[1].points ~= nil and BOX_WIDE + 10 or 8)
    local x, y = sample and d.width() - 96 - full or 96, 1080 - 96 - ROW * #rows
    local much = hud.shown
    d.set_alpha(much)
    local tab = sample or view.flash ~= nil and clock < view.flash[2] and view.flash[1] or view.tab
    if tab ~= nil then
        hud.tab, hud.said = math.min(hud.tab + dt / 0.2, 1.0), tab
    else
        hud.tab = math.max(hud.tab - dt / 0.2, 0.0)
    end
    if hud.tab > 0.0 and hud.said ~= nil then
        local high = 34 * hud.tab
        d.clip({ x, y - high, full, high })
        d.rect(x + 8, y - high, hud.width(hud.said, 21) + 32, 34, look.tab)
        hud.text(hud.said, x + 24, y - high + 10, 21, look.on_tab)
        d.clip(nil)
    end
    if hud.panels ~= nil then
        local top = 4 + (hud.look - 1) * 127
        d.image(hud.panels, x, y, full, ROW * 2, hud.WHITE, { 4.5 / 1024, (top + 0.5) / 1024, 1003.5 / 1024, (top + 123.5) / 1024 })
    else
        d.rect(x, y, full, ROW, look.high)
        d.rect(x, y + ROW, full, ROW, look.low)
        d.rect(x, y + ROW * 2, full, 4, look.line)
    end
    for i, row in ipairs(rows) do
        local top = y + (i - 1) * ROW
        local capital = top + (ROW - 45 * k) / 2
        local after = hud.text(row.name, x + 18, capital, SIZE, look.ink)
        hud.text(row.country, after + 8, capital + 45 * k * 0.44, SIZE * 0.56, look.dim)
        if row.serving then
            hud.part(x + ball_x, top + (ROW - 22) / 2, 22, 22, hud.WHITE, 902, 442, 92, 92)
        end
        for n, set in ipairs(row.sets) do
            hud.text(tostring(set[1]), x + numbers + COLUMN * (n - 0.5), capital, SIZE, set[2] and look.win or look.ink, 1)
        end
        if row.points ~= nil then
            d.rect(x + full - BOX_WIDE - 5, top + 4, BOX_WIDE, ROW - 8, look.box)
            hud.text(row.points, x + full - BOX_WIDE / 2 - 5, capital, SIZE, look.on_box, 1)
        end
    end
    d.set_alpha(1)
end

-- The numbers after the match, in the middle: rows of { yours, what, hers }.
function hud.stats(s, dt)
    local d, ROW, SIZE, WIDE_ALL, look = hud.draw, 46, 24, 860, hud.STYLES[hud.look]
    s.shown = math.min((s.shown or 0.0) + dt / 0.35, 1.0)
    local x, y = d.width() / 2 - WIDE_ALL / 2, d.height() / 2 - (ROW * #s.rows + 74) / 2
    d.set_alpha(s.shown)
    d.rect(x, y, WIDE_ALL, 74, look.low)
    d.rect(x, y + 74, WIDE_ALL, 5, look.line)
    hud.text(s.names[1], x + 34, y + 25, 32, look.ink)
    hud.text(s.names[2], x + WIDE_ALL - 34, y + 25, 32, look.ink, 2)
    for i, row in ipairs(s.rows) do
        local top = y + 79 + (i - 1) * ROW
        d.rect(x, top, WIDE_ALL, ROW, i % 2 == 1 and look.low or look.high)
        local a, b = tonumber((row[1]:match("^%d+"))) or 0, tonumber((row[3]:match("^%d+"))) or 0
        if row.less then
            a, b = -a, -b
        end
        hud.text(row[1], x + 92, top + 15, SIZE, a > b and look.win or look.ink, 1)
        hud.text(row[2], x + WIDE_ALL / 2, top + 16, SIZE * 0.86, look.dim, 1)
        hud.text(row[3], x + WIDE_ALL - 92, top + 15, SIZE, b > a and look.win or look.ink, 1)
    end
    d.set_alpha(1)
end

-- The draw of the Leonida Open, like on television: everybody on the left, and the lines lead to the winner. The names get a column further when they win.
-- The game shows 360 pieces of a picture and each letter is one. Beside the menu it's smaller therefore: only your half in the first round, only from your round on later, and without the headings.
function hud.bracket(dt, small)
    local d, look, data = hud.draw, hud.STYLES[hud.look], cup.data
    local CELL, HIGH, GAP = 262, 40, 36
    hud.drawn = math.min((hud.drawn or 0.0) + dt / 0.35, 1.0)
    local first, last, skip = small and math.clamp(data.round - 1, 0, 2) or 0, 3, 0
    local rows = 8 // 2 ^ first
    if small and first == 0 then
        last, rows, skip = 2, 4, table.find(data.names, "you") > 4 and 4 or 0
    end
    local head = small and 100 or 138
    local spots = {}
    for i = 1, rows do
        spots[i] = 170 + head + (i - 1) * 50 + (i - 1) // 2 * 16
    end
    local full, tall = CELL * (last - first + 1) + GAP * (last - first) + 56, spots[#spots] - 170 + HIGH + 19
    local x, y = small and d.width() - full - 60 or (d.width() - full) / 2, 170
    d.set_alpha(hud.drawn)
    d.rect(x, y, full, tall, look.low)
    d.rect(x, y + 74, full, 5, look.line)
    hud.text(small and cup.word() or "LEONIDA OPEN", x + 28, y + 25, 34, look.ink)
    if not small then
        hud.text(cup.word(), x + full - 28, y + 29, 24, look.win, 2)
    end
    for column = first, last do
        local before_it = skip // 2 ^ column
        local left = x + 28 + (column - first) * (CELL + GAP)
        if not small then
            hud.text(({ [0] = "QUARTER-FINALS", "SEMI-FINALS", "FINAL", "CHAMPION" })[column], left, y + 99, 17, look.dim)
        end
        local list = cup.list(column + 1)
        for i, top in ipairs(spots) do
            local n = list[i + before_it]
            local name = n ~= nil and data.names[n] or nil
            local after = cup.list(column + 2)
            local lost = name ~= nil and #after > 0 and after[(i + before_it + 1) // 2] ~= n
            local champion = column == 3 and name ~= nil
            d.rect(left, top, CELL, HIGH, champion and look.box or { 255, 255, 255, name ~= nil and not lost and 0.15 or 0.06 })
            if name ~= nil then
                local ink = champion and look.on_box or name == "you" and look.win or look.ink
                if name == "you" then
                    d.rect(left, top, 6, HIGH, look.tab)
                end
                hud.text((family(name == "you" and cup.me() or name)), left + 18, top + 12, 22, { ink[1], ink[2], ink[3], lost and 0.45 or 1.0 })
            end
            if column < last then -- half of the way to the next column
                d.rect(left + CELL, top + HIGH / 2 - 1, GAP / 2, 2, look.line)
            end
        end
        local next_spots = {}
        for i = 1, #spots, 2 do
            if column < last then
                local a, b = spots[i] + HIGH / 2, spots[i + 1] + HIGH / 2
                d.rect(left + CELL + GAP / 2 - 1, a - 1, 2, b - a + 2, look.line)
                d.rect(left + CELL + GAP / 2, (a + b) / 2 - 1, GAP / 2, 2, look.line)
                next_spots[#next_spots + 1] = (a + b) / 2 - HIGH / 2
            end
        end
        spots = next_spots
    end
    d.set_alpha(1)
end

-- Every tick, through the kit.
function hud.paint(dt)
    if lobby.dark > 0.0 then
        return
    end
    local d = hud.draw
    if lobby.help.shown and (state == "lobby" or lobby.help.paint(d, lobby.pad == true)) then
        return
    end
    local wide, high = d.width(), d.height()
    local trail = view.trail
    if trail ~= nil then
        for i = 2, #trail do -- a soft streak: faint dots, so close that nobody sees any
            local a, b = trail[i - 1], trail[i]
            local ax, ay, bx, by = a[1] * wide, a[2] * high, b[1] * wide, b[2] * high
            local far = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
            local size = 3.0 + 7.0 * i / #trail
            local steps = math.clamp(math.ceil(far / (size * 0.25)), 1, 24)
            for k = 1, steps do
                local much = (i - 2 + k / steps) / (#trail - 1)
                local now = 3.0 + 7.0 * much
                d.shape("soft", ax + (bx - ax) * k / steps - now / 2, ay + (by - ay) * k / steps - now / 2, now, now, { 245, 250, 205, 0.16 * much ^ 1.5 })
            end
        end
    end
    local ring = view.ring
    if ring ~= nil and ring.x ~= nil and hud.picture ~= nil then
        local x, y, w, h = ring.x * wide, ring.y * high, ring.wide * wide, ring.high * high
        local more = 256 / 242 - 1 -- the picture is a little larger than its ring
        x, y, w, h = x - w * more / 2, y - h * more / 2, w * (1 + more), h * (1 + more)
        hud.part(x, y, w, h, ring.now and { 255, 214, 40, 1 } or { 255, 255, 255, 0.9 * (ring.alpha or 1.0) }, 8, 440, 512, 512)
    end
    if view.mark ~= nil then -- where the ball touched the ground
        local m = ring_at(view.mark.u, view.mark.w, 0.06)
        if m ~= nil then
            d.shape("circle", m.x * wide, m.y * high, m.w * wide, m.h * high, { 18, 22, 26, 0.78 })
        end
    end
    if hud.picture ~= nil and view.verdict ~= nil then
        local long = hud.width(view.verdict, 64) + 96
        local look = hud.STYLES[hud.look]
        d.rect(wide / 2 - long / 2, high - 262, long, 92, look.low)
        d.rect(wide / 2 - long / 2, high - 170, long, 7, look.line)
        hud.text(view.verdict, wide / 2, high - 239, 64, look.ink, 1)
    end
    local word = view.word
    if hud.picture ~= nil and word ~= nil and you ~= nil and you.ped ~= nil and clock - word[2] < 0.9 then -- how good your timing was, beside your feet
        local u, w = place(you)
        local x, y = project(world(u, w + 0.75, 0.0))
        if x ~= nil then
            local c, much = word[3] and hud.YELLOW or hud.WHITE, math.clamp((0.9 - clock + word[2]) / 0.3, 0.0, 1.0)
            hud.text(word[1], x * wide + 12, y * high - 14, 24, { c[1], c[2], c[3], much })
        end
    end
    if view.stats ~= nil and hud.picture ~= nil then
        hud.stats(view.stats, dt)
    end
    if hud.picture ~= nil and cup.data ~= nil and (view.draw or state == "lobby" and cup.shown and clock >= math.max(lobby.peek, lobby.boards or 0.0)) then
        hud.bracket(dt, state == "lobby")
    else
        hud.drawn = 0.0
    end
    if view.board ~= nil and hud.picture ~= nil and view.verdict == nil then
        hud.board(view.board, dt)
    elseif state == "lobby" and hud.picture ~= nil and hud.drawn == 0.0 then
        hud.board(hud.SAMPLE, dt, "SET POINT")
    else
        hud.shown, hud.tab = 0.0, 0.0
    end
end

local function draw()
    local ui = vise.ui
    local wide, high = ui.viewport_size()
    if wide <= 0 or high <= 0 then
        return
    end
    if lobby.dark > 0.0 then
        ui.draw_rect(0, 0, wide, high, 0.0, 0.0, 0.0, lobby.dark, 0)
        return
    end
    if hud.picture ~= nil then
        return
    end
    -- Without the kit or the picture.
    if view.ring ~= nil and view.ring.x ~= nil then
        local r = view.ring
        local last = nil
        for i = 0, 32 do
            local a = i / 16 * math.pi
            local x, y = (r.x + r.wide * (0.5 + 0.5 * math.cos(a))) * wide, (r.y + r.high * (0.5 + 0.5 * math.sin(a))) * high
            if last ~= nil then
                ui.draw_line(last[1], last[2], x, y, 1.0, 1.0, r.now and 0.3 or 1.0, 0.9, high / 300)
            end
            last = { x, y }
        end
    end
    if view.board ~= nil then
        local size = high / 44
        local line, x = size * 1.6, wide * 0.05
        local y = high * 0.91 - line * 2
        local w = size * (11.5 + 1.4 * #view.board[1].sets)
        for i, row in ipairs(view.board) do
            local top = y + (i - 1) * line
            ui.draw_rect(x, top, w, line, 0.02, 0.05, 0.20, 0.95, 0)
            ui.draw_text_px(x + size * 0.6, top + line * 0.17, row.name, size, 1, 1, 1, 1, 1, 0)
            if row.serving then
                ui.draw_rect(x + size * 8.0, top + line * 0.34, size * 0.45, size * 0.45, 0.9, 0.75, 0.1, 1, size * 0.22)
            end
            for n, set in ipairs(row.sets) do
                ui.draw_text_px(x + size * (8.0 + 1.4 * n), top + line * 0.17, tostring(set[1]), size, 1, set[2] and 0.8 or 1, set[2] and 0.1 or 1, 1, 1, 1)
            end
            if row.points ~= nil then
                ui.draw_rect(x + w - size * 2.1, top + 3, size * 1.9, line - 6, 1, 1, 1, 1, 0)
                ui.draw_text_px(x + w - size * 1.15, top + line * 0.17, row.points, size, 0.02, 0.05, 0.20, 1, 1, 1)
            end
        end
    end
end

-- The camera behind your baseline ---------------------------------------------------------------------------------------------------

local eye = { on = TENNIS_CAMERA, id = nil, w = 0.0, u = 0.0 }

local function drop_camera()
    if eye.id ~= nil then
        call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
        call("CAMERA::DESTROY_CAM", "i32,b->", eye.id, false)
        eye.id = nil
    end
end

function eye.make(u, w)
    if eye.id == nil then
        local id = call("CAMERA::CREATE_CAMERA", "u32,b->i32", 0x19286A9, false)
        if type(id) ~= "number" or id <= 0 then
            log("no camera of our own: " .. tostring(id))
            eye.on = false
            return false
        end
        eye.id, eye.new, eye.u, eye.w = id, true, u, w
    end
    return true
end

function eye.show()
    if eye.new then
        eye.new = nil
        call("CAMERA::SET_CAM_ACTIVE", "i32,b->", eye.id, true)
        call("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
    end
end

-- Behind the match screen: slowly from side to side above your end of the court. The court is right of the middle, because the list is on the left.
function eye.over_court()
    if net == nil or net.ours or not eye.on or not eye.make(0.0, 0.0) then
        return
    end
    local u, w, high = -17.5, math.sin((clock - since) * 0.12) * 7.0, 5.5
    local x, y = world(u, w, 0.0)
    local dx, dy = court.x - x, court.y - y
    call("CAMERA::SET_CAM_COORD", "i32,v3,b->", eye.id, x, y, court.z + high, false)
    call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", eye.id, -math.atan2(high - 1.0, math.sqrt(dx * dx + dy * dy)), 0.0, (math.atan2(-dx, dy) + 0.17) % (2.0 * math.pi), 2, false)
    call("CAMERA::SET_CAM_FOV", "i32,f32->", eye.id, 50.0)
    eye.show()
end

-- You from the front, on the right side of the picture. False when there's no place for the camera.
function eye.at_you()
    local x, y, z = at(me)
    if x == nil or not eye.make(0.0, 0.0) then
        return false
    end
    local turn = (call("ENTITY::GET_ENTITY_HEADING", "h->f32", me) or 0.0) + 0.35
    local cx, cy = x - math.sin(turn) * 3.3, y + math.cos(turn) * 3.3
    if not free_way(x, y, z + 0.3, cx, cy, z + 0.3) then
        return false
    end
    call("CAMERA::SET_CAM_COORD", "i32,v3,b->", eye.id, cx, cy, z + 0.25, false)
    call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", eye.id, -0.07, 0.0, (math.atan2(cx - x, y - cy) + 0.24) % (2.0 * math.pi), 2, false)
    call("CAMERA::SET_CAM_FOV", "i32,f32->", eye.id, 42.0)
    eye.show()
    return true
end

local function work_camera(dt)
    if not eye.on or state == "loads" or state == "off" then
        drop_camera()
        return
    end
    local u, w = place(you)
    if not eye.make(u, w) then
        return
    end
    local share = math.min(dt * 3.0, 1.0)
    eye.u, eye.w = eye.u + (u - eye.u) * share, eye.w + (w - eye.w) * share
    local x, y = world(math.clamp(eye.u - 8.8, -LONG - 11.0, -9.0), eye.w * 0.75, 0.0)
    local _, _, z = world(-LONG, 0.0, 6.2)
    if state == "practice" then
        x, y, z = world(eye.u - 3.6, eye.w, 1.5)
    end
    call("CAMERA::SET_CAM_COORD", "i32,v3,b->", eye.id, x, y, z, false)
    call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", eye.id, state == "practice" and -0.07 or -0.36, 0.0, facing(-1.0), 2, false)
    call("CAMERA::SET_CAM_FOV", "i32,f32->", eye.id, state == "practice" and 50.0 or 41.0)
    eye.show()
end

-- Only in the demo: one player shows moves, one after the other, and the log says where the racket goes ------------------------------

local SHOWS = { "fore", "back", "fore_slice", "back_slice", "fore_lob", "back_lob", "fore_reach", "back_reach" }
local shown = 0

local function show_moves()
    if you.swing ~= nil then
        return
    end
    local one = SHOWS[shown + 1]
    if one == nil then
        go("pause")
        return
    end
    shown = shown + 1
    swing(you, one, clock + 1.6, function() end)
end

-- The match ------------------------------------------------------------------------------------------------------------------------

local function save()
    pcall(vise.storage.set, "tennis_anyone_record", record)
end

-- The umpire, the line judges and the crowd ------------------------------------------------------------------------------------------
-- All of them only sit or stand where the place for it really is: a chair beside the net, free ground behind the lines, seats in the stands.
-- They come while the match goes on, a few at a time, and stay until you leave the court or something bad happens.

crew.CHAIR = vise.mm3_64("prop_am_chair_lifeguard_01a")
crew.BEHIND = { "gameplay@locomotion@male_type@arrest@handcuffs@back@idle@stance_left", "idle" } -- both hands behind the back, exactly like a line judge
crew.SITS = {
    m = { { "ambient@scenarios@sit@bleachers@he_male@base", "base" }, { "ambient@scenarios@sit@bleachers@male_a@average@base", "base" } },
    f = { { "ambient@scenarios@sit@bleachers@female_a@average@base", "base" } },
}
crew.IDLES = {
    m = { "ambient@scenarios@sit@bleachers@male_a@average@idles@idle_lo", "ambient@scenarios@sit@bleachers@male_a@average@idles@idle_med" },
    f = { "ambient@scenarios@sit@bleachers@female_a@average@idles@idle_lo", "ambient@scenarios@sit@bleachers@female_a@average@idles@idle_med" },
}
crew.late, crew.KEEP = {}, 88
crew.CHEERS = {}
for kind, name in pairs({ f = "female", m = "male" }) do -- they stand up and clap
    crew.CHEERS[kind] = {}
    for _, one in ipairs({ "a", "b" }) do
        for i, letter in ipairs({ "a", "b", "c", "d", "e", "f" }) do
            table.insert(crew.CHEERS[kind], { "ambient@scenarios@stand@cheer@" .. name .. "_" .. one .. "@average@idles@idle_" .. (i <= 3 and "lo" or "med"), "idle_" .. letter })
        end
    end
end
crew.FALL, crew.STAND = { { 3.2, 2.2 }, { 1.6, 1.5 }, { 0.0, 0.5 }, { -0.5, 0.6 } }, { { 0.0, 1.7 } }
crew.MODELS = {} -- who is who: the model, and m or f
for name, kind in pairs({
    s_m_x_aa_golfercaddy_00 = "m", s_m_x_aa_countryclubstaff_00 = "m", s_f_x_aa_countryclubstaff_00 = "f",
    a_f_x_aa_daywearcountryclubelegant_mixed_mixed_high_00 = "f", a_f_x_aa_daywearcountryclubcasual_mixed_mixed_high_00 = "f",
    a_m_x_aa_daywearcountryclubelegant_mixed_mixed_high_00 = "m", a_m_x_aa_daywearcountryclubcasual_mixed_mixed_high_00 = "m",
}) do
    local model = vise.mm3_64(name)
    crew.MODELS[tostring(model):upper()] = kind
    crew[name:sub(1, 1) == "a" and "guests" or "staff"] = crew[name:sub(1, 1) == "a" and "guests" or "staff"] or {}
    if name:find("golfercaddy") then
        crew.umpire = model
    else
        table.insert(name:sub(1, 1) == "a" and crew.guests or crew.staff, model)
    end
end

-- Places of the crew keep their own court, because they outlive the match.
function crew.place(u, w)
    local c = crew.court
    return c.x + c.ax * u + c.ay * w, c.y + c.ay * u - c.ax * w
end

-- 0 looks to +Y, and a quarter turn looks to -X.
function crew.turned(u, w)
    local c = crew.court
    return math.atan2(-(c.ax * u + c.ay * w), c.ay * u - c.ax * w) % (2.0 * math.pi)
end

-- How high is it there, from above? Metres over the court.
function crew.height(u, w, top)
    local x, y = crew.place(u, w)
    local id = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", x, y, crew.court.z + top, x, y, crew.court.z - 1.0, 511, me, 4)
    local hit, spot, slope, entity = buffer.create(4), buffer.create(16), buffer.create(16), buffer.create(16)
    if id ~= nil and call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, spot, slope, entity, false) == 2 and buffer.readi32(hit, 0) ~= 0 then
        return buffer.readf32(spot, 8) - crew.court.z, buffer.readstring(entity, 0, 16)
    end
    return nil
end

-- The high chair beside the net. The game doesn't find it by its name, so this looks from above.
function crew.find_chair()
    for step = 0, 24 do
        for side = -1, 1, 2 do
            local _, handle = crew.height(0.0, side * (6.0 + step * 0.25), 5.0)
            if exists(handle) and tostring(call("ENTITY::GET_ENTITY_MODEL", "h->u64", handle)):upper() == tostring(crew.CHAIR):upper() then
                return handle
            end
        end
    end
    return nil
end

function crew.add(role, u, w, h, look_u, look_w, model)
    crew.all[#crew.all + 1] = { role = role, u = u, w = w, h = h, look_u = look_u, look_w = look_w, model = model }
    return crew.all[#crew.all]
end

-- The seats. The stands of the big court, measured: an octagon with the same rows behind both ends and in all corners, and lower boxes beside the court.
-- Blocks of four and four seats, 7.32 m from one to the next. Nobody sits in the front row: all these seats are folded up, and from the second row on
-- nobody can see that. The game has only room for about 190 people, and there are 1,600 seats. So everybody sits where the camera looks, and
-- at the moment of a cut they're all in the picture of the next one, like the extras in a film.

-- A camera in the places of the crew: from where, to where, how wide.
function crew.camera(u, w, h, look_u, look_w, look_h, fov)
    local fu, fw, fh = look_u - u, look_w - w, look_h - h
    local long = math.sqrt(fu * fu + fw * fw + fh * fh)
    fu, fw, fh = fu / long, fw / long, fh / long
    local flat = math.max(math.sqrt(fu * fu + fw * fw), 0.01)
    return { u = u, w = w, h = h, fu = fu, fw = fw, fh = fh, ru = -fw / flat, rw = fu / flat, flat = flat, zoom = 1.0 / math.tan(math.rad(fov) / 2.0) }
end

-- How far outside of its picture somebody sits: 0 is inside.
function crew.outside(seat, c)
    local du, dw, dh = seat.u - c.u, seat.w - c.w, seat.h + 0.9 - c.h
    local far = du * c.fu + dw * c.fw + dh * c.fh
    if far < 1.0 then
        return 9.0 - far * 0.1
    end
    local up = dh * c.flat - (du * c.fu + dw * c.fw) / c.flat * c.fh
    return math.max(math.abs((du * c.ru + dw * c.rw) / far * c.zoom) / 1.78 - 1.0, math.abs(up / far * c.zoom) - 0.98, 0.0)
end

-- Did the players change ends? Then your baseline is on the other side of the crew's court.
function crew.flip()
    local c = crew.court
    return c ~= nil and court ~= nil and c.ax * court.ax + c.ay * court.ay < 0.0 and -1.0 or 1.0
end

-- What the camera behind you sees, wherever you run.
function crew.main()
    local side = crew.flip()
    local list = {}
    for i, w in ipairs({ 0.0, 2.5, -2.5 }) do
        list[i] = crew.camera(side * (-LONG - 8.8), side * w, 6.2, side * (-LONG - 8.8 + math.cos(0.36)), side * w, 6.2 - math.sin(0.36), 41.0)
    end
    return list
end

-- The best seats for these cameras come first.
function crew.rank(cameras)
    local list = {}
    for _, seat in ipairs(crew.seats) do
        if seat.ok ~= false then
            local value = 1e9
            for i, camera in ipairs(cameras) do
                value = math.min(value, crew.outside(seat, camera) + (i - 1) * 0.005)
            end
            seat.value = value * 100.0 + seat.luck
            list[#list + 1] = seat
        end
    end
    table.sort(list, function(a, b) return a.value < b.value end)
    return list
end

function crew.sit_on(who, seat)
    if who.seat ~= nil and who.seat.who == who then
        who.seat.who = nil
    end
    who.seat, seat.who = seat, who
    who.u, who.w, who.h, who.look_u, who.look_w, who.back_u, who.back_w, who.row = seat.u, seat.w, seat.h, seat.look_u, seat.look_w, seat.back_u, seat.back_w, seat.row
end

function crew.put(who)
    local lift = who.lift or 0.0
    local x, y = crew.place(who.u + who.look_u * 0.3 * lift, who.w + who.look_w * 0.3 * lift)
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", who.ped, x, y, crew.court.z + who.h + 0.5 + 0.5 * lift, true, false, true, 0.0)
end

-- Everybody to where these cameras look. Only at a cut, because nobody may see it.
function crew.fill(cameras)
    if crew.court == nil or #crew.seats == 0 then
        return 0
    end
    local people = 0
    for _, who in ipairs(crew.all) do
        people = people + (who.role == "guest" and who.done and not who.gone and 1 or 0)
        if crew.settled and who.seat ~= nil and who.asked == nil and not who.no then -- nobody else comes, so this seat is free
            who.no, who.seat.who = true, nil
        end
    end
    if people == 0 then
        return 0
    end
    local empty, taken, seen = {}, 0, 0
    crew.stamp = (crew.stamp or 0) + 1
    for _, seat in ipairs(crew.rank(cameras)) do
        if seat.ok == nil then
            seat.ok = crew.fits(seat)
        end
        if seat.ok then
            seat.stamp, taken = crew.stamp, taken + 1
            seen = seen + (seat.value < 1.0 and 1 or 0)
            if seat.who == nil then
                empty[#empty + 1] = seat
            end
            if taken >= people then
                break
            end
        end
    end
    local moved = 0
    for _, who in ipairs(crew.all) do
        if who.role == "guest" and who.done and not who.gone and who.seat ~= nil and who.seat.stamp ~= crew.stamp and moved < #empty and exists(who.ped) then
            moved = moved + 1
            crew.sit_on(who, empty[moved])
            crew.put(who)
            call("ENTITY::SET_ENTITY_HEADING", "h,f32->", who.ped, crew.turned(who.look_u, who.look_w))
        end
    end
    log(string.format("a cut: %d of %d people sit somewhere else, %d of them in the picture%s", moved, people, math.min(seen, people), seen >= people and ", more seats are empty" or ""))
    return people
end

-- After a point some stand up and clap, after a great one nearly everybody.
function crew.cheer(share, long)
    for _, who in ipairs(crew.all) do
        if who.role == "guest" and who.done and who.cheer_to == nil and math.random(100) <= share * 100 then
            who.cheer_from = clock + between(0.1, 0.9)
            who.cheer_to = who.cheer_from + long * between(0.7, 1.2)
            who.cheer = crew.CHEERS[who.kind][share > 0.4 and math.random(12) or ({ 1, 2, 3, 7, 8, 9 })[math.random(6)]]
        end
    end
end

-- Up or down, a little more each tick. True as long as somebody isn't just sitting there.
function crew.rise(who, dt)
    if who.cheer_to ~= nil then
        if who.up == nil and clock >= who.cheer_from then
            if crew.pose(who, who.cheer, 0.35, true) then
                who.up = clock
            end
        elseif clock >= who.cheer_to and (who.up == nil or crew.pose(who, who.base, 0.45)) then
            who.up, who.cheer_to, who.fidget = nil, nil, clock + between(8.0, 40.0)
        end
    end
    local want, now = who.up ~= nil and 1.0 or 0.0, who.lift or 0.0
    if want ~= now then
        who.lift = want > now and math.min(now + dt / 0.35, 1.0) or math.max(now - dt / 0.45, 0.0)
        crew.put(who)
    end
    return who.cheer_to ~= nil or who.lift ~= nil and who.lift > 0.0
end

function crew.pick_seats(percent)
    local seats = {}
    local function block(u, w, look_u, look_w, rows, deep, high, first_high)
        for row = 1, rows do
            for i = 1, 8, 2 do -- most people come in twos
                if math.random(100) <= percent then
                    for k = i, i + 1 do
                        if math.random(100) <= 94 then
                            local along = (k - 4.5) * 0.62 + (k > 4 and 0.1 or -0.1)
                            local back = math.abs(look_u) < 0.1 and 0.55 or 0.35
                            local su, sw = u - look_u * deep * row - look_w * along, w - look_w * deep * row + look_u * along
                            seats[#seats + 1] = {
                                role = "guest", u = su, w = sw, h = first_high + high * row, look_u = look_u, look_w = look_w, row = row, luck = math.random(),
                                back_u = su - look_u * back, back_w = sw - look_w * back,
                            }
                        end
                    end
                end
            end
        end
    end
    if percent > 0 then
        local half = math.sqrt(0.5)
        for _, far in ipairs({ 1.0, -1.0 }) do -- both ends
            for n = -2, 2 do
                block(31.05 * far, 7.32 * n, -far, 0.0, 13, 1.0, 0.347, 3.71)
            end
            for side = -1, 1, 2 do
                for n = -1, 0 do
                    block(far * (31.05 - 7.32 * n) * half, side * (31.05 + 7.32 * n) * half, -far * half, -side * half, 13, 1.02, 0.347, 3.71)
                end
                for n = 1, 2 do
                    block(far * 7.32 * n, side * 18.75, 0.0, -side, 9, 1.07, 0.2145, 1.21)
                end
            end
        end
        for side = -1, 1, 2 do
            block(0.0, side * 18.75, 0.0, -side, 9, 1.07, 0.2145, 1.21)

        end
    end
    crew.seats = seats
    seats = crew.rank(crew.main())
    local free = call("PED::_GET_NUM_FREE_SLOTS_IN_PED_POOL", "->u32")
    local most = math.min(rules.people, type(free) == "number" and math.max(free - 416, math.clamp(free - 240, 0, 60)) or rules.people) -- the city needs some, too. PengVIn port: with other mods only 280 to 320 are free, and the stands stayed empty
    log(string.format("%d seats taken, room for %d people, the game has %s left", #seats, most, tostring(free)))
    crew.most, crew.guests_asked, crew.settled, crew.looked, crew.full, crew.came = most, 0, false, 0, false, clock
    for n, seat in ipairs(seats) do
        if n > most + 60 then -- a few more, because some seats turn out to have no room
            break
        end
        crew.sit_on(crew.add("guest", seat.u, seat.w, seat.h, seat.look_u, seat.look_w), seat)
    end
end

-- When all have come, they're ours again, or the game would take one away for each new one in the street. Before a new player can come, some have to
-- be given away for a moment, because a script can only make people while it has less than about 140.
function crew.settle(ours)
    if crew.settled == ours then
        return
    end
    crew.settled = ours
    local n = 0
    for _, who in ipairs(crew.all) do
        if who.role == "guest" and who.done and not who.gone and exists(who.ped) then
            if ours and who.free then
                call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", who.ped, true, true)
                who.free, n = nil, n + 1
            elseif not ours and not who.free and (who.turn or 0) > crew.KEEP then
                crew.let_go(who)
                n = n + 1
            end
        end
    end
    if n > 0 then
        log(string.format("%d people %s", n, ours and "are ours again" or "belong to the city for a moment"))
    end
end

-- Who comes to this court? On the street nobody does.
function crew.plan()
    crew.all, crew.taken, crew.here, crew.seats = {}, {}, 0, {}
    crew.court = { x = court.x, y = court.y, z = court.z, ax = court.ax, ay = court.ay }
    crew.hurry = clock
    if net.ours then
        return
    end
    if rules.officials then
        local chair = crew.find_chair()
        local u, w, h
        if chair ~= nil then
            u, w, h = on_court(at(chair))
        end
        if u ~= nil and math.abs(u) < 2.0 and math.abs(w) > 5.0 and math.abs(h) < 0.6 then
            crew.add("umpire", u, w, h + 1.96, 0.0, w > 0.0 and -1.0 or 1.0, crew.umpire).sits = true
        else
            crew.add("umpire", 0.0, -7.6, 0.0, 0.0, 1.0, crew.umpire)
        end
        for i, spot in ipairs({ { 19.5, 5.6 }, { 19.5, -5.6 }, { 6.4, 9.4 }, { -6.4, 9.4 }, { -21.6, 6.4 }, { -21.6, -6.4 } }) do
            local back = math.abs(spot[1]) > 12.0
            crew.add("judge", spot[1], spot[2], 0.0, back and -spot[1] or 0.0, back and 0.0 or -spot[2], crew.staff[i % #crew.staff + 1])
        end
    end
    for _, clips in pairs(rules.crowd > 0 and crew.CHEERS or {}) do
        for _, clip in ipairs(clips) do
            vise.anim.request_dict(clip[1])
        end
    end
    crew.size, crew.staffed = rules.crowd, rules.officials
    crew.pick_seats(math.clamp(rules.crowd, 0, 100))
    crew.mark = {} -- what everybody looks at: a ball that nobody sees, a little ahead of the real one, because a head needs half a second to turn
    ask_for(crew.mark, BALL, court.x, court.y, court.z + 9.0)
end

-- Line judges stand with their backs to the wall behind their place, close to it, but never in it: rays at three heights and as wide as they are.
function crew.to_wall(who)
    local du, dw = -who.look_u, -who.look_w
    local long = math.sqrt(du * du + dw * dw)
    du, dw = du / long, dw / long
    local near = nil
    for _, high in ipairs({ 0.25, 0.95, 1.6 }) do
        for _, aside in ipairs({ -0.35, 0.0, 0.35 }) do
            local ax, ay = crew.place(who.u - dw * aside, who.w + du * aside)
            local bx, by = crew.place(who.u - dw * aside + du * 12.0, who.w + du * aside + dw * 12.0)
            local id = call("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", ax, ay, crew.court.z + high, bx, by, crew.court.z + high, 19, me, 4)
            local hit, spot, slope, entity = buffer.create(4), buffer.create(16), buffer.create(16), buffer.create(16)
            if id ~= nil and call("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", id, hit, spot, slope, entity, false) == 2 and buffer.readi32(hit, 0) ~= 0 then
                local far = math.sqrt((buffer.readf32(spot, 0) - ax) ^ 2 + (buffer.readf32(spot, 4) - ay) ^ 2)
                near = math.min(near or far, far)
            end
        end
    end
    if near ~= nil then
        who.wall = near
        who.u, who.w = who.u + du * (near - 0.45), who.w + dw * (near - 0.45)
    end
end

-- Is the place really there?
function crew.fits(who)
    if who.role == "judge" and not who.walled then
        who.walled = true
        crew.to_wall(who)
    end
    if who.role == "guest" then
        local back = crew.height(who.back_u, who.back_w, who.h + 1.9)
        return back ~= nil and back - who.h > 0.85 and back - who.h < 1.2
    elseif who.sits then
        return true
    end
    local x, y = crew.place(who.u, who.w)
    local floor = ground(x, y, crew.court.z)
    if floor == nil or math.abs(floor - crew.court.z) > 0.25 or call("PATH::IS_POINT_ON_ROAD", "v3->b", x, y, floor) == true then
        return false
    end
    who.h = floor - crew.court.z
    local ix, iy = crew.place(who.u * 0.8, who.w * 0.6)
    return free_way(ix, iy, floor + 1.0, x, y, floor + 1.0) and free_way(x, y, floor + 2.4, x, y, floor + 0.3)
end

function crew.ask(who)
    local x, y = crew.place(who.u, who.w)
    who.x, who.y, who.z = x, y, crew.court.z + who.h + ((who.sits or who.role == "guest") and (who.sits and 0.0 or 0.5) or 1.0)
    who.asked = clock
    who.high = who.role == "guest" and 3.2 or 0.0 -- above the seat, or whoever sits beside it is taken for the new one
    if call("VISE::_CREATE_PED", "u64,v3,f32->i32", who.model or crew.guests[math.random(#crew.guests)], x, y, who.z - 0.8 + who.high, crew.turned(who.look_u, who.look_w)) == 0 then
        who.asked, crew.hurry = nil, clock + 0.5 -- the game makes about 140 people for a script at a time
        return false
    end
    return true
end

-- Whoever sits belongs to the game from now on, like everybody in the street, so that there's room for the next ones.
function crew.let_go(who)
    local out = buffer.create(16)
    buffer.writestring(out, 0, who.ped)
    call("ENTITY::SET_PED_AS_NO_LONGER_NEEDED", "buf->", out)
    who.free = true
end

function crew.pose(who, clip, blend, stands)
    if vise.anim.has_dict_loaded(clip[1]) ~= true then
        vise.anim.request_dict(clip[1])
        return false
    end
    local seated = not stands and (who.sits or who.role == "guest")
    local ok = pcall(vise.anim.play, who.ped, clip[1], clip[2], {
        blend_in = blend, blend_out = 0.3, loop = true, timeout = 1.0, start_phase = math.random(80) / 100,
        ik_flags = seated and type(vise.anim.ik_flags) == "table" and vise.anim.ik_flags.DISABLE_LEG_IK or nil, -- or the game lifts them off the seat
    })
    who.playing = ok and clip or who.playing
    return ok
end

-- Somebody has come: into the seat, and only then visible.
function crew.locate(who)
    for _, look in ipairs(who.high > 0.0 and crew.FALL or crew.STAND) do -- in the air, on the way down, on the seat, and never as far as the next seat
        local out = buffer.create(16)
        if call("PED::GET_CLOSEST_PED", "v3,f32,b,b,buf,b,b,b,b->b", who.x, who.y, who.z + look[1], look[2], true, true, out, false, false, false, false) == true then
            local one = buffer.readstring(out, 0, 16)
            if one ~= me and not crew.taken[one] and exists(one) then
                return one
            end
        end
    end
    return nil
end

function crew.find(who)
    local handle = crew.locate(who)
    if handle == nil then
        return
    end
    who.kind = crew.MODELS[tostring(call("ENTITY::GET_ENTITY_MODEL", "h->u64", handle)):upper()]
    if who.kind == nil then
        return
    end
    who.ped, crew.taken[handle], crew.here = handle, true, crew.here + 1
    call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", handle, true, true)
    call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", handle, true)
    call("PED::SET_PED_KEEP_TASK", "h,b->", handle, true)
    call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", handle, false, false, false) -- nobody needs to bump into them, and it's cheaper
    call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", handle, true)
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", handle, who.x, who.y, who.z, true, false, true, 0.0)
    call("ENTITY::SET_ENTITY_HEADING", "h,f32->", handle, crew.turned(who.look_u, who.look_w))
    local choice = who.sits and crew.SITS.m[1] or who.role == "guest" and crew.SITS[who.kind][math.random(#crew.SITS[who.kind])] or crew.BEHIND
    who.base = choice
end

function crew.show(who)
    if not who.posed then
        who.posed = crew.pose(who, who.base, 0.0) and clock or nil
        who.fidget = clock + between(8.0, 40.0)
    elseif clock - who.posed > 0.35 then
        if not who.shown then
            call("ENTITY::RESET_ENTITY_ALPHA", "h->", who.ped) -- whoever we make arrives invisible
            call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", who.ped, true)
        end
        who.shown = who.shown or clock
        local much = math.min((clock - who.shown) / 0.5, 1.0)
        call("ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", who.ped, math.floor(255 * much), false)
        who.done = much >= 1.0
        if who.done and who.role == "guest" and who.turn > crew.KEEP then -- a script can only keep about 140 people, the others belong to the game
            crew.let_go(who)
        end
    end
end

-- They're not needed anymore, or something bad happens. Then they run, like everybody would.
function crew.leave(run)
    for _, who in ipairs(crew.all) do
        if who.ped == nil and who.asked ~= nil and not who.lost then
            crew.find(who) -- it may have come just now
            if who.ped == nil then
                crew.late[#crew.late + 1] = who -- or it comes when nobody is here any more
            end
        end
        if exists(who.ped) then
            if run and who.done then
                call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", who.ped, false)
                call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", who.ped, true, true, false)
                pcall(vise.anim.stop, who.ped, who.playing[1], who.playing[2], 0.3)
                call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", who.ped, false)
                call("TASK::TASK_FLEE_PED", "h,h,i32,u64->", who.ped, me, 0, "0x0000000000000000") -- PengVIn port: TASK_SMART_FLEE_PED is not in this game build
                call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(who.ped))
            else
                if who.free then -- only what's ours can be deleted
                    call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", who.ped, true, true)
                end
                delete(who.ped, "PED::DELETE_PED")
            end
        end
    end
    if crew.mark ~= nil then
        find_object(crew.mark)
        delete(crew.mark.handle, "OBJECT::DELETE_OBJECT")
        crew.mark = nil
    end
    if #crew.all > 0 then
        log(string.format("the crowd leaves: %d people%s", crew.here, run and ", running" or ""))
    end
    crew.all, crew.taken, crew.here, crew.court, crew.seats = {}, {}, 0, nil, {}
end

-- A match begins: the same people as before when they're still there.
function crew.come()
    local c = crew.court
    if c ~= nil and #crew.all > 0 and math.abs(c.x - court.x) + math.abs(c.y - court.y) < 2.0 and crew.size == rules.crowd and crew.staffed == rules.officials then
        crew.settle(false)
        crew.fill(crew.main())
        return
    end
    crew.leave(false)
    crew.plan()
end

-- How many of them are there already? 0 to 1.
function crew.share()
    local all, done = 0, 0
    for _, who in ipairs(crew.all) do
        if not who.no and not who.lost and (who.asked ~= nil or not crew.full and (who.role ~= "guest" or crew.guests_asked < crew.most)) then -- spare seats don't count
            all, done = all + 1, done + (who.done and 1 or 0)
        end
    end
    return all == 0 and 1.0 or done / all
end

function crew.present() -- how many really sit there
    local guests = 0
    for _, who in ipairs(crew.all) do
        guests = guests + (who.role == "guest" and who.done and not who.gone and 1 or 0)
    end
    return guests
end

function crew.clap(big, much)
    local name = big and CLAP_BIG or CLAP
    if name == "" or crew.court == nil or net == nil or net.ours then
        return
    end
    local guests = crew.present()
    if guests >= 20 then
        local x, y, z = world(24.0, 0.0, 4.0) -- from the stand on the other side, where most of them sit
        sound(name, x, y, z, math.min(much * (0.5 + guests / 300.0), 1.0), 30.0, 160.0)
    end
end

-- Where the ball will be when the heads have turned. Nobody can know what the next hit does.
function crew.look_ahead()
    local mark = crew.mark
    if mark == nil then
        return nil
    end
    if mark.handle == nil then
        if not find_object(mark) then
            return nil
        end
        call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", mark.handle, false)
        call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", mark.handle, false, false, false)
        call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", mark.handle, true)
        call("TASK::MAKE_OBJECT_NOT_CARRIABLE", "h->", mark.handle)
    end
    if state ~= "rally" or shot == nil or not exists(mark.handle) then
        return nil
    end
    local t = clock + 0.42
    local swinger = other(shot.by).swing
    if swinger ~= nil and swinger.done ~= nil and swinger.hit_at ~= nil then
        t = math.max(math.min(t, swinger.hit_at), clock)
    end
    local x, y, z = world(ball_at(shot.flight, t))
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", mark.handle, x, y, z, false, false, false, 0.0)
    return mark.handle
end

-- Every tick, also when the match is over.
function crew.work(dt)
    if crew.mark ~= nil and crew.mark.handle == nil then -- at once, or it falls down and lies on the court for everybody to see
        crew.look_ahead()
    end
    -- When the game has no room, it makes them later, and then they'd hang there unseen for ever.
    local look = clock >= (crew.next_late or 0.0)
    if look then
        crew.next_late = clock + 0.3
    end
    for i = look and #crew.late or 0, 1, -1 do
        local who = crew.late[i]
        local handle = crew.locate(who)
        if handle ~= nil and crew.MODELS[tostring(call("ENTITY::GET_ENTITY_MODEL", "h->u64", handle)):upper()] ~= nil then
            call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", handle, true, true)
            delete(handle, "PED::DELETE_PED")
            table.remove(crew.late, i)
        elseif clock - who.asked >= 180.0 then
            table.remove(crew.late, i)
        end
    end
    if crew.court == nil then
        return
    end
    if clock >= (crew.next_check or 0.0) then
        crew.next_check = clock + 0.5
        local x, y = at(me)
        if x == nil or not exists(me) then
            crew.leave(false)
            return
        elseif (x - crew.court.x) ^ 2 + (y - crew.court.y) ^ 2 > 95.0 ^ 2 then
            crew.leave(false)
            return
        end
    end
    if call("PED::IS_PED_SHOOTING", "h->b", me) == true or (call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", me) or 0) > 0 then
        crew.leave(true)
        return
    end
    -- A few come at a time, and never two of them close together, so that nobody pushes anybody.
    local waiting, looks = {}, 0
    for _, who in ipairs(crew.all) do
        if who.asked ~= nil and who.ped == nil and not who.lost then
            waiting[#waiting + 1] = who
        end
    end
    for _, who in ipairs(waiting) do
        crew.find(who)
        if who.ped ~= nil then
            crew.came = clock
        elseif clock - who.asked > 12.0 then
            who.lost, crew.full = true, true
            crew.late[#crew.late + 1] = who
            log("somebody didn't come: " .. who.role)
        end
    end
    if #waiting == 0 then
        crew.came = clock
    elseif clock - (crew.came or clock) > 3.0 and not crew.full then
        crew.full = true
        log("the game has no room for more")
    end
    if #waiting < 14 and clock >= crew.hurry and not crew.full then
        for _, who in ipairs(crew.all) do
            if who.asked == nil and not who.no and (who.role ~= "guest" or crew.guests_asked < crew.most) then
                local alone = true
                for _, other_one in ipairs(waiting) do
                    alone = alone and (other_one.u - who.u) ^ 2 + (other_one.w - who.w) ^ 2 > 4.0 ^ 2
                end
                if alone then
                    looks = looks + 1
                    if crew.fits(who) then
                        if crew.ask(who) then
                            crew.guests_asked = crew.guests_asked + (who.role == "guest" and 1 or 0)
                            who.turn = crew.guests_asked
                            crew.hurry = clock + 0.015
                        end
                        break
                    end
                    who.no = true
                    if who.seat ~= nil then
                        who.seat.ok, who.seat.who = false, nil
                    end
                    if looks >= 3 then
                        break
                    end
                end
            end
        end
    end
    if #waiting == 0 and not crew.settled and state ~= "loads" and state ~= "dims" and clock > crew.hurry + 3.0 then
        crew.settle(true)
    end
    if #crew.seats > 0 and (state == "off" or #waiting == 0) then -- are the other seats folded? A few at a time, before a camera wants to see them
        for _ = 1, 4 do
            crew.looked = crew.looked + 1
            local seat = crew.seats[crew.looked]
            if seat == nil then
                break
            elseif seat.ok == nil then
                seat.ok = seat.who ~= nil and seat.who.done or crew.fits(seat)
            end
        end
    end
    if DEMO and clock >= (crew.next_word or 0.0) then
        crew.next_word = clock + 5.0
        local n = { real = 0, no = 0, asked = 0, lost = 0, ped = 0, posed = 0, done = 0, gone = 0 }
        for _, who in ipairs(crew.all) do
            for k, v in pairs(n) do
                n[k] = v + ((k == "real" and exists(who.ped) or who[k]) and 1 or 0)
            end
            if who.role == "umpire" then
                paths[#paths + 1] = string.format("umpire: sits %s asked %s ped %s posed %s done %s gone %s lost %s", tostring(who.sits), tostring(who.asked), tostring(who.ped ~= nil), tostring(who.posed), tostring(who.done), tostring(who.gone), tostring(who.lost))
            end
        end
        paths[#paths + 1] = string.format("free %s, crowd of %d: no place %d, asked %d, lost %d, came %d, posed %d, shown %d, gone %d, really there %d", tostring(call("PED::_GET_NUM_FREE_SLOTS_IN_PED_POOL", "->u32")), #crew.all, n.no, n.asked, n.lost, n.ped, n.posed, n.done, n.gone, n.real)
    end
    -- Heads follow the ball. Before the serve they look at who serves, and after the match at you.
    local target = me
    if state ~= "off" and state ~= "lobby" and score ~= nil and you ~= nil and her ~= nil then
        local server = score.server == "you" and you or her
        target = crew.look_ahead() or ball ~= nil and ball.shown and exists(ball.handle) and ball.handle or server ~= nil and server.ped or me
    end
    crew.half = (crew.half + 1) % 5
    for i, who in ipairs(crew.all) do
        if who.ped ~= nil and not who.gone then
            if not who.done then
                if exists(who.ped) then
                    crew.show(who)
                else
                    who.gone = true
                end
            elseif who.role ~= "guest" or i % 5 == crew.half then
                if not exists(who.ped) then
                    who.gone = true
                elseif target ~= who.ped then
                    call("PED::SET_IK_TARGET", "h,i32,h,i32,v3,i32,i32,i32->", who.ped, 1, target, -1, 0.0, 0.0, (ball ~= nil and target == ball.handle or crew.mark ~= nil and target == crew.mark.handle) and 0.0 or 0.5, 0, 60, 400)
                end
            end
            local busy = who.role == "guest" and who.done and not who.gone and crew.rise(who, dt)
            if who.role == "guest" and who.done and not busy and clock > who.fidget then -- now and then somebody moves
                who.fidgets = not who.fidgets
                local list = crew.IDLES[who.kind]
                local which = math.random(#list)
                local clip = who.fidgets and { list[which], "idle_" .. string.char(96 + (which - 1) * 3 + math.random(3)) } or who.base
                if crew.pose(who, clip, 0.6) then
                    who.fidget = clock + (who.fidgets and 5.0 or between(15.0, 60.0))
                end
            end
        end
    end
end

-- The floodlights ---------------------------------------------------------------------------------------------------------------------
-- The stadium has four masts, and the game only turns them on late and leaves the stands black. From the late afternoon on there's a light of our own in
-- each of the four heads: white and a little cold, so that it looks like a match at night, with a dark sky above. The game measures light like the real
-- world does, so the numbers are huge.

local lamps = { much = 0.0, next = 0.0, on = false, x = -317.13, y = -1861.20, z = 4.19, ax = -0.67, ay = 0.74 }

function lamps.work(dt)
    if not FLOODLIGHTS then
        return
    end
    if clock >= lamps.next then
        lamps.next = clock + (state == "waits" and 0.1 or 1.0)
        local x, y = at(me)
        lamps.near = x ~= nil and (x - lamps.x) ^ 2 + (y - lamps.y) ^ 2 < 170.0 ^ 2
        if lamps.near then
            local hour = (call("CLOCK::GET_CLOCK_HOURS", "->i32") or 12) + (call("CLOCK::GET_CLOCK_MINUTES", "->i32") or 0) / 60.0
            local rise, set = call("CLOCK::_GET_SUNRISE_TIME", "->f32") or 6.75, call("CLOCK::_GET_SUNSET_TIME", "->f32") or 19.75
            lamps.on = hour > set - 2.7 or hour < rise + 0.4
        end
    end
    lamps.much = math.clamp(lamps.much + (lamps.on and 1.0 or -1.0) * dt / (lobby.dark >= 1.0 and 0.01 or state == "waits" and 0.3 or 1.6), 0.0, 1.0)
    if not lamps.near or lamps.much <= 0.0 then
        return
    end
    for _, u in ipairs({ -12.2, 12.2 }) do
        for _, w in ipairs({ -27.5, 27.5 }) do
            call("GRAPHICS::DRAW_LIGHT_WITH_RANGE", "v3,i32,i32,i32,f32,f32->", lamps.x + lamps.ax * u + lamps.ay * w, lamps.y + lamps.ay * u - lamps.ax * w, lamps.z + 21.5, 225, 236, 255, 62.0,
                6500000.0 * lamps.much * lamps.much * (state == "waits" and 0.03 or 1.0)) -- from far away the city has lights, too
        end
    end
end

-- Between the points: television -------------------------------------------------------------------------------------------------------
-- Real broadcasts show whoever won the point, the crowd, now and then the umpire, and every ball that was close once more from the ground. While you see
-- that, everybody goes to their place for the next serve, and at the end the picture is behind you again.

tv.WALK = { vise.joaat("INPUT_MOVE_LR"), vise.joaat("INPUT_MOVE_UD") }
tv.MOODS = {
    good = { { PRO, "idle_06_tennisplayer" }, { PRO, "idle_04_tennisplayer" }, { PRO, "interview_base_tennisplayer" } },
    bad = { { PRO, "idle_03_tennisplayer" }, { PRO, "interview_base_tennisplayer" } },
    wins = { { "ambient@scenarios@stand@cheer@female_b@average@idles@idle_med", "idle_d" }, { "ambient@scenarios@stand@cheer@female_b@average@idles@idle_med", "idle_f" } },
}

function tv.face(who, long, mood)
    return { kind = "face", who = who, long = long, mood = mood }
end

function tv.crowded()
    local n, umpire = 0, nil
    for _, who in ipairs(crew.all) do
        n = n + (who.role == "guest" and who.done and not who.gone and 1 or 0)
        if who.role == "umpire" and who.sits and who.done and not who.gone then
            umpire = who
        end
    end
    return n >= 20, umpire
end

-- After each point: what will be shown?
function tv.plan(winner, loser, rally, game, set, flip)
    tv.next, tv.flip = nil, false
    if not rules.cuts or not eye.on or not vise.anim.has_dict_loaded(PRO) then
        return
    end
    tv.flip = flip and not net.ours
    local a, b = winner == "you" and you or her, winner == "you" and her or you
    local crowd, umpire = tv.crowded()
    local list = {}
    if shot ~= nil and shot.close ~= nil then
        list[1] = { kind = "mark", long = 3.4, ball = shot.close }
    end
    if score.over ~= nil then
        list[#list + 1] = tv.face(a, 3.4, "wins")
        list[#list + 1] = crowd and { kind = "crowd", long = 3.0 } or nil
        list[#list + 1] = tv.face(b, 2.4, "bad")
    elseif game then
        list[#list + 1] = tv.face(a, 2.6, set and "wins" or "good")
        if crowd and (set or math.random(3) > 1) then
            list[#list + 1] = { kind = "crowd", long = 2.6 }
        elseif umpire ~= nil then
            list[#list + 1] = { kind = "chair", long = 2.2, who = umpire }
        end
    elseif #list == 0 then
        local dice = math.random(100)
        if rally >= 7 then
            list[1] = tv.face(a, 2.4, "good")
            list[2] = crowd and { kind = "crowd", long = 2.4 } or nil
        elseif dice <= 45 or tv.flip then
            list[1] = tv.face(a, 2.4, "good")
        elseif dice <= 62 then
            list[1] = tv.face(b, 2.4, "bad")
        elseif dice <= 76 and crowd then
            list[1] = { kind = "crowd", long = 2.4 }
        elseif dice <= 82 and umpire ~= nil then
            list[1] = { kind = "chair", long = 2.0, who = umpire }
        end
    end
    tv.next = #list > 0 and list or nil
end

-- Where the camera of a shot is, where it looks and how wide. Places of the court, seconds since the cut.
function tv.view(one, age)
    if one.kind == "face" then
        local s = one.who.side
        return one.u - s * (3.5 - age * 0.09), one.w + one.aside * (1.1 + age * 0.05), 1.5, one.u, one.w - one.aside * 0.35, 1.32, 31.0
    elseif one.kind == "crowd" then
        return 11.0, one.at * 4.0 + age * 0.35, 4.2, 34.0, one.at * 7.32 + age * 0.15, 6.5, 15.0
    elseif one.kind == "chair" then
        local side = crew.flip()
        local u, w = one.who.u * side, one.who.w * side
        return u + 1.6, -w * 0.7, 2.6, u - 0.1, w, one.who.h + 0.36, 10.5 - age * 0.2
    end
    local b = one.ball -- close to the ground, along the line that it's about
    local along = b.side and (b.vu > 0.0 and 1.0 or -1.0) or (b.vw > 0.0 and 1.0 or -1.0)
    if b.side then
        return b.u - along * 1.9, b.w + 0.05, 0.62, b.u + along * 0.12, b.w, 0.0, 34.0
    end
    return b.u + 0.05, b.w - along * 1.9, 0.62, b.u, b.w + along * 0.12, 0.0, 34.0
end

function tv.calm() -- back out of the move of the last shot
    local both = { tv.playing or false, tv.now ~= nil and tv.now.last or false }
    tv.playing, view.mark, view.verdict = nil, nil, nil
    for _, m in ipairs(both) do
        if m and exists(m.ped) then
            pcall(vise.anim.stop, m.ped, m.clip[1], m.clip[2], 0.15)
        end
    end
end

-- Can this one be shown? Then everything goes to its place.
function tv.seats(one)
    local side = crew.flip()
    local u, w, h, lu, lw, lh, fov = tv.view(one, 0.0)
    crew.fill({ crew.camera(u * side, w * side, h, lu * side, lw * side, lh, fov) })
end

function tv.acts(one)
    one.who.goal = nil
    one.u, one.w = place(one.who)
    local moods = tv.MOODS[one.mood]
    local clip = moods[math.random(#moods)]
    if vise.anim.has_dict_loaded(clip[1]) == true and pcall(vise.anim.play, one.who.ped, clip[1], clip[2], { blend_in = 0.0, blend_out = 0.15, loop = true, timeout = 1.0, start_phase = math.random(30) / 100 }) then
        tv.playing = { ped = one.who.ped, clip = clip }
    end
end

function tv.ready(one)
    if one.kind == "face" then
        local who = one.who
        if not exists(who.ped) or who.swing ~= nil then
            return false
        end
        one.u, one.w = place(who)
        one.aside = math.random(2) == 1 and 1.0 or -1.0
        if math.abs(one.u) < 4.6 then -- the net would be in the way
            return false
        end
        local u, w, h, lu, lw, lh = tv.view(one, 0.0)
        local ax, ay, az = world(u, w, h)
        local bx, by, bz = world(lu, lw, lh)
        if not free_way(ax, ay, az, bx, by, bz) then
            return false
        end
        if who.goal == nil or who.stance then -- who still runs, runs until the cut
            who.goal = nil
            relax(who)
        end
        one.waits = 4 -- pictures: out of the stance, then the animation (tv.acts), and one later, when it shows, the cut. Cut at once, a hand jumped 80 cm in the new picture
    elseif one.kind == "crowd" then
        one.at = math.random(3) - 2
        crew.cheer(0.5, one.long + 1.0)
    elseif one.kind == "chair" and (one.who.gone or not exists(one.who.ped)) then
        return false
    end
    if one.kind ~= "mark" and one.waits == nil then
        tv.seats(one)
    end
    return true
end

function tv.step()
    local last = tv.playing
    tv.playing = nil
    repeat
        tv.i = tv.i + 1
        tv.now = tv.list[tv.i]
    until tv.now == nil or tv.ready(tv.now)
    if tv.now ~= nil and tv.now.waits ~= nil then
        tv.now.last = last -- they're still in the picture until the cut
    else
        tv.playing = last
        tv.calm()
    end
    if tv.now == nil then
        tv.finish()
    else
        tv.now.began = clock
        if DEMO then
            log("SHOT " .. tv.now.kind)
        end
    end
end

function tv.start()
    tv.list, tv.next, tv.i, tv.began = tv.next, nil, 0, clock
    view.ring, view.word, shot = nil, nil, nil
    hide_ball()
    tv.step()
end

-- Somebody stands somewhere else after a cut.
function tv.put(who, u, w)
    local x, y, z = at(who.ped)
    if x == nil then
        return
    end
    local now = place(who)
    local nx, ny = world(u, w, 0.0)
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", who.ped, nx, ny, z + floor_at(u) - floor_at(now), true, false, true, 0.0)
    call("ENTITY::SET_ENTITY_HEADING", "h,f32->", who.ped, facing(who.side))
    who.goal, who.stands = nil, false
end

function tv.finish()
    tv.calm()
    tv.list, tv.now = nil, nil
    if tv.flip then -- after every odd game they change ends
        tv.flip = false
        court.ax, court.ay, court.z_you, court.z_her = -court.ax, -court.ay, court.z_her, court.z_you
        log("they change ends")
    end
    tv.next_point(true)
    crew.fill(crew.main())
    local u, w = place(you)
    eye.u, eye.w = u, w
end

function tv.work(hit)
    local one = tv.now
    if hit and clock - tv.began > 0.35 then
        tv.finish()
        return
    elseif clock - one.began >= one.long then
        tv.step()
        one = tv.now
        if one == nil then
            return
        end
    end
    if one.waits ~= nil then
        one.waits, one.began = one.waits > 0 and one.waits - 1 or nil, clock
        if one.waits == 0 then
            tv.acts(one)
        end
        if one.waits ~= nil then
            return
        end
        call("ENTITY::SET_ENTITY_HEADING", "h,f32->", one.who.ped, facing(one.who.side))
        tv.seats(one)
        local mine = tv.playing
        tv.playing, one.last = one.last, nil
        tv.calm()
        tv.playing = mine
    end
    local age = clock - one.began
    if one.kind == "mark" then
        local b = one.ball
        local t = b.t - 0.34 + age * 0.26 -- a quarter as fast
        put_ball(world(ball_at(b.flight, t)))
        view.mark = t >= b.t and { u = b.u, w = b.w } or nil
        view.verdict = t >= b.t + 0.12 and (b.out and "OUT" or "IN") or nil
    end
    local u, w, h, lu, lw, lh, fov = tv.view(one, age)
    if eye.make(0.0, 0.0) then
        local x, y, z = world(u, w, h)
        local lx, ly, lz = world(lu, lw, lh)
        local dx, dy, dz = lx - x, ly - y, lz - z
        call("CAMERA::SET_CAM_COORD", "i32,v3,b->", eye.id, x, y, z, false)
        call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", eye.id, math.atan2(dz, math.sqrt(dx * dx + dy * dy)), 0.0, math.atan2(-dx, dy) % (2.0 * math.pi), 2, false)
        call("CAMERA::SET_CAM_FOV", "i32,f32->", eye.id, fov)
        eye.show()
    end
end

-- The statistics after the match.
function tv.numbers()
    local function get(what)
        return score.stats.you[what] or 0, score.stats.her[what] or 0
    end
    local rows = {}
    local function row(name, what, less)
        local a, b = get(what)
        rows[#rows + 1] = { tostring(a), name, tostring(b), less = less }
    end
    row("ACES", "aces")
    row("DOUBLE FAULTS", "doubles", true)
    local ia, ib = get("first_in")
    local fa, fb = get("firsts")
    rows[#rows + 1] = { ia .. " OF " .. fa, "FIRST SERVES IN", ib .. " OF " .. fb }
    local sa, sb = get("fastest")
    rows[#rows + 1] = { sa .. " MPH", "FASTEST SERVE", sb .. " MPH" }
    row("WINNERS", "winners")
    row("ERRORS", "errors", true)
    local ba, bb = get("breaks")
    local ca, cb = get("chances")
    rows[#rows + 1] = { ba .. " OF " .. ca, "BREAK POINTS WON", bb .. " OF " .. cb }
    row("POINTS", "points")
    view.stats = { names = { (family(you.name)), (family(her.name)) }, rows = rows }
end

-- Jason or Lucia as the other player --------------------------------------------------------------------------------------------------
-- The game parks the one you don't play far away, invisible. The story needs that one, so it stays there. Who comes to play is a double with the
-- same face and body, in the clothes that the real one wears today. After the match the double walks off and is gone when you look away.

local guest = { NAMES = { [0x072B3FF4] = "Jason", [0xD058819F] = "Lucia" }, leaving = nil }

function guest.who()
    local mine = call("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0)
    if guest.NAMES[mine] == nil then
        return nil, nil, nil
    end
    local hash = mine == 0x072B3FF4 and 0xD058819F or 0x072B3FF4
    return hash, guest.NAMES[hash], mine
end

function guest.real(hash)
    local index = call("PERSCHAR::_QUERY_PERSCHAR_INDEX_FROM_HASH", "u32->h", hash)
    local ped = type(index) == "string" and index ~= NONE and call("PERSCHAR::_GET_PERSCHAR_PED_INDEX", "h->h", index) or nil
    return exists(ped) and ped ~= me and ped or nil, index
end

-- Is the other one free? Not when they're with you, on their way, or dead.
function guest.free()
    local hash, name = guest.who()
    if hash == nil then
        return nil, "nobody"
    elseif call("PLAYER::_IS_SWITCH_PARTNER_ACTIVE", "->b") == true or call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") == true then
        return nil, "with you already"
    elseif call("PERSCHAR::_IS_ENABLED_PERSISTENT_CHARACTER", "u32->b", hash) ~= true or call("PERSCHAR::_IS_ALIVE_PERSISTENT_CHARACTER", "u32->b", hash) ~= true then
        return nil, "not in the story now"
    end
    local ped = guest.real(hash)
    if ped ~= nil and call("ENTITY::IS_ENTITY_VISIBLE", "h->b", ped) == true then
        local x, y = at(ped)
        local mx, my = at(me)
        if x == nil or mx == nil or (x - mx) ^ 2 + (y - my) ^ 2 < 250.0 ^ 2 then
            return nil, "here already"
        end
    end
    local model = call("PERSCHAR::_GET_PERSCHAR_MODEL_NAME", "u32->u64", hash)
    if type(model) ~= "string" then
        return nil, "no model"
    end
    return { hash = hash, name = name, model = model }
end

-- Tennis clothes. You and the double wear real ones from the game's own shops and people, and your own clothes come back after the match. Only the
-- clothes change: head, hair, skin and tattoos are pieces of a look, too, and they stay. A piece is a number of the game: its colour and what it is.

local wear = { on = nil, bin = {}, look = 0.0, TAGS = {}, PACK = vise.mm3_64("prop_am_player_parachute_ram_bag_01a") }
for tag in ("tops shirts jackets coats outerwear hoodies vests bras bottoms pants shorts skirts jeans dress dresses suits swimwear underwear shoes footwear boots socks legwear accessories headwear hats helmets eyewear glasses masks gloves belts bags backpacks holsters watches bracelets scarves ties"):gmatch("%S+") do
    wear.TAGS[#wear.TAGS + 1] = vise.joaat(tag)
end
wear.f = {
    { "White and Black", "44E21C902E0A8B9B", "44E21C907DA702B5", "44E21C907CA1FD55", "44E21C909305D85A", "44E21C9065326CC9" },
    { "Black and Navy", "44E21C9019FBA636", "44E21C900930FA71", "44E21C90C87F27CD", "44E21C90847183E7", "44E21C90515D787F" },
    { "Navy and White", "44E21C90155208AB", "44E21C90D381175A", "44E21C90B53B0BAE", "44E21C9093B44D5D", "44E21C909E007B8B" },
    { "Blue", "44E21C907203826D", "44E21C902208806C", "44E21C9089EA2C92", "44E21C9039AF68CC", "44E21C9031EBD534" },
    { "Grey", "44E21C9027170820", "44E21C90104F2725", "44E21C90C87F27CD", "44E21C90A80CF876", "44E21C9073AF367D" },
    { "Red and White", "44E21C909936CFE7", "44E21C90ADFB4F3C", "44E21C908DEC6DFF", "1E2F0834A106260C" },
}
wear.m = {
    { "White and Navy", "44E21C90104E3D94", "44E21C90D2012120", "44E21C90938AB103", "1E2F0834D97A354D" },
    { "Navy and White", "C6AAD2B14F95B54C", "44E21C9038B91565", "44E21C90B46FAFC5", "44E21C9083108E8D" },
    { "White and Red", "C6AAD2B1A82B7015", "44E21C90786767E5", "44E21C90A24D79AA", "1E2F083446612D0B" },
    { "Light Blue", "C6AAD2B130947147", "44E21C90945A7EC0", "209251C0E9AFFA40" },
    { "Black and Red", "C6AAD2B1B44A72AA", "44E21C90EFB42B87", "209251C065B6327B" },
    { "Orange", "C6AAD2B1ABB690AB", "44E21C906EE54B80", "1E2F08346290F520", "44E21C900E3FF84D" },
}

function wear.kind(hash)
    return hash == 0x072B3FF4 and wear.m or hash == 0xD058819F and wear.f or nil
end

function wear.new()
    local id = call("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
    return type(id) == "number" and id ~= 0 and id ~= -1 and id ~= 65535 and id or nil
end

function wear.pieces(id)
    local list = {}
    for i = 0, 200 do
        local piece = call("VISE::_GET_OUTFIT_COLLECTION_ITEM", "i32,i32->u64", id, i)
        if type(piece) ~= "string" or piece == "0x0000000000000000" then
            break
        end
        list[#list + 1] = piece
    end
    return list
end

-- What somebody wears now, as a list. nil when the game doesn't say, and then their clothes stay as they are.
function wear.read(ped)
    local id = wear.new()
    if id == nil then
        return nil
    end
    local list = call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", ped, id) == true and wear.pieces(id) or {}
    call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", id)
    return #list > 5 and list or nil
end

-- The game only has clothes in its memory that somebody near you wears, and refuses all others. So the whole outfit of one of its tennis players is
-- asked for first, and it stays until the match is over. True when it's there, or when it doesn't come: then the game may have the pieces anyway.
wear.MODELS = { vise.mm3_64("a_f_x_aa_activeweartennis_sport_mixed_mid_00"), vise.mm3_64("a_m_x_aa_activeweartennis_sport_mixed_mid_00") }
wear.OUTFITS = {
    { 0xC3CF4581, 0xF53AA857, 0x5B7D71B7, 0x0CFED7DF, 0x4D85D5C8, 0x1B387452 },
    { 0xF53AA857, 0x3F4D392B, 0xC3CF4581, 0xBF7DBCEA, 0xE7640CAA, 0x1B387452 },
}
wear.asks = {}

function wear.fetch(kinds, n)
    local i = kinds == wear.f and 1 or 2
    local key = i * 10 + n
    local ask = wear.asks[key]
    if ask == nil then
        local ok, got = pcall(call, "VISE::_REQUEST_MODEL_OUTFIT", "u64,u32->h", wear.MODELS[i], wear.OUTFITS[i][n])
        ask = { t = clock, got = ok and type(got) == "string" and got ~= NONE and got or nil }
        wear.asks[key] = ask
    end
    return ask.got == nil or clock - ask.t > 4.0 or call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", ask.got) == true
end

function wear.let_go()
    for _, ask in pairs(wear.asks) do
        if ask.got ~= nil then
            pcall(call, "MISC::_RELEASE_OUTFIT_REQUEST", "h->", ask.got)
        end
    end
    wear.asks = {}
end

-- A look from a list. suit: with these tennis clothes and not the ones in the list. The game loads it in a moment.
-- The game only takes a piece that it has in its memory. When one is refused there is no look at all, because the old piece is off by then and nothing would be in its place.
function wear.make(list, suit)
    local id = wear.new()
    if id == nil then
        return nil
    end
    for _, piece in ipairs(list) do
        call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", id, piece)
    end
    if suit ~= nil then
        for _, tag in ipairs(wear.TAGS) do
            for _ = 1, 12 do -- it takes one piece off each time
                if call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", id, tag) ~= true then
                    break
                end
            end
        end
        for i = 2, #suit do
            if call("MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "i32,u64->b", id, "0x" .. suit[i]) ~= true then
                call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", id)
                return nil
            end
        end
    end
    if call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", id) ~= true then
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", id)
        return nil
    end
    return id
end

-- The tennis clothes number n, or the next ones that the game has complete. Also says which.
function wear.any(list, kinds, n)
    for i = 0, #kinds - 1 do
        local suit = kinds[(n + i - 1) % #kinds + 1]
        local id = wear.make(list, suit)
        if id ~= nil then
            return id, suit[1]
        end
    end
    return nil, "none"
end

-- True when it's loaded and on.
function wear.put(ped, id)
    local suit = call("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", id)
    return type(suit) == "string" and suit ~= NONE and call("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", suit) == true
        and call("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", ped, suit, false) == true
end

-- Is every piece of these tennis clothes on? nil when the game doesn't say.
function wear.wears(ped, suit)
    local worn = suit ~= nil and wear.read(ped) or nil
    if worn == nil then
        return nil
    end
    for i = 2, #suit do
        if table.find(worn, "0x" .. suit[i]) == nil then
            return false
        end
    end
    return true
end

function wear.drop(id) -- a little later, because the game still takes things from it
    if id ~= nil then
        wear.bin[#wear.bin + 1] = { id = id, t = clock + 2.0 }
    end
end

-- Your clothes are also in a file while you play, for the case that the game crashes.
function wear.file(value)
    pcall(vise.storage.set, "tennis_anyone_clothes", value)
end

-- The match screen opens: what you wear is written down, and the first tennis clothes come.
function wear.start(n)
    local _, _, mine = guest.who()
    local kind = wear.kind(mine)
    if DEMO or kind == nil then
        return
    elseif wear.ped ~= nil then
        wear.want, wear.leave = n, nil
        return
    end
    local list = wear.read(me)
    local own = list ~= nil and wear.make(list) or nil
    if own == nil then
        log("your clothes can't be read, so you play in them")
        return
    end
    wear.ped, wear.who, wear.kinds, wear.list, wear.own, wear.want, wear.on, wear.asked, wear.leave = me, mine, kind, list, own, n, nil, clock, nil
    wear.failed, wear.making, wear.told = nil, nil, nil -- what didn't load the last time may be there now
    wear.file({ who = mine, list = list })
    wear.hide_pack()
end

-- The parachute is a thing on your back and not a piece of your clothes. It stays yours, and nobody sees it.
function wear.hide_pack()
    local x, y, z = at(wear.ped)
    local pack = x ~= nil and call("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "v3,f32,u64,u64,b->h", x, y, z, 3.0, wear.PACK, 0, false) or nil
    if exists(pack) and call("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", pack, wear.ped) == true and call("ENTITY::IS_ENTITY_VISIBLE", "h->b", pack) == true then
        call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", pack, false)
        wear.pack = pack
    end
end

-- Your own clothes again. now: the script ends, so there's no later.
function wear.back(now)
    if wear.ped == nil then
        return
    end
    local there = exists(wear.ped)
    if there and wear.on ~= nil and not wear.put(wear.ped, wear.own) then
        if not now and clock - wear.leave < 15.0 then
            return -- it still loads
        end
        log("your own clothes don't load")
    else
        if there then
            wear.file({})
        end
        log(there and "your own clothes are on" or "you're somebody else now")
    end
    if exists(wear.pack) then
        call("ENTITY::SET_ENTITY_VISIBLE", "h,b->", wear.pack, true)
    end
    wear.drop(wear.own)
    wear.drop(wear.coming)
    wear.let_go()
    wear.ped, wear.pack, wear.own, wear.coming, wear.on, wear.want, wear.leave, wear.list = nil, nil, nil, nil, nil, nil, nil, nil
end

-- After a crash of the game: do you still stand there in tennis clothes?
function wear.rescue()
    local ok, old = pcall(vise.storage.get, "tennis_anyone_clothes")
    local _, _, mine = guest.who()
    if not ok or type(old) ~= "table" or type(old.list) ~= "table" or #old.list < 6 then
        wear.checked = true
        return
    elseif old.who ~= mine then
        return -- the other one is, and gets them later
    end
    local list, found = wear.read(me), false
    if list == nil then
        return
    end
    wear.checked = true
    for _, suit in ipairs(wear.kind(mine) or {}) do
        found = found or table.find(list, "0x" .. suit[2]) ~= nil and table.find(list, "0x" .. suit[3]) ~= nil
    end
    local own = found and wear.make(old.list) or nil
    if own ~= nil then
        log("the last match ended early, so your own clothes come now")
        wear.ped, wear.who, wear.own, wear.on, wear.leave = me, mine, own, 0, clock
    elseif not found then
        wear.file({})
    end
end

-- A stranger who plays takes watches and bracelets off: those hang on the game's own animation and would fly beside an arm that the mod leads.
function wear.bare(who)
    if who == nil then
        return
    end
    local w = who.wrists
    if who.ped == nil or who.ped == me or who.guest ~= nil or w ~= nil and w.ped == who.ped and w.id == nil then
        return
    elseif w == nil or w.ped ~= who.ped then
        if w ~= nil then
            wear.drop(w.id)
        end
        local id, some = wear.new(), false
        who.wrists = { ped = who.ped, t = clock }
        if id ~= nil then
            if call("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", who.ped, id) == true then
                for _, tag in ipairs({ "watches", "bracelets" }) do
                    for _ = 1, 6 do
                        if call("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG", "i32,u32->b", id, vise.joaat(tag)) ~= true then
                            break
                        end
                        some = true
                    end
                end
            end
            if some and call("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", id) == true then
                who.wrists.id = id
            else
                wear.drop(id)
            end
        end
    elseif not exists(w.ped) or wear.put(w.ped, w.id) or clock - w.t > 8.0 then
        wear.drop(w.id)
        w.id = nil
    end
end

-- Every tick.
function wear.work()
    wear.bare(her)
    if DEMO then
        wear.bare(you)
    end
    for i = #wear.bin, 1, -1 do
        if clock >= wear.bin[i].t then
            call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", wear.bin[i].id)
            table.remove(wear.bin, i)
        end
    end
    if wear.ped == nil then
        if not wear.checked and state == "off" and clock > 3.0 and clock >= wear.look and exists(me) then
            wear.look = clock + 5.0
            wear.rescue()
        end
        return
    end
    if wear.leave == nil and (state == "off" or state == "leaves" or wear.ped ~= me) then
        wear.leave = clock
    end
    if wear.leave ~= nil then
        if state ~= "leaves" or lobby.dark >= 1.0 or wear.ped ~= me then -- in the black, if there is one
            wear.back()
        end
        return
    end
    if wear.failed ~= nil and state == "lobby" and clock - wear.asked > 2.0 then
        wear.failed = nil -- as long as the match screen is open there's time to ask again
    end
    if wear.want ~= wear.on and wear.want ~= wear.failed then
        if not wear.fetch(wear.kinds, wear.want) then
            return
        elseif wear.making ~= wear.want then
            wear.drop(wear.coming)
            wear.coming, wear.called = wear.any(wear.list, wear.kinds, wear.want)
            wear.making, wear.asked = wear.want, clock
        end
        if wear.coming ~= nil and wear.put(wear.ped, wear.coming) then
            wear.drop(wear.coming)
            wear.on, wear.coming, wear.making = wear.want, nil, nil
            log("you wear: " .. wear.called)
        elseif wear.coming == nil or clock - wear.asked > 8.0 then
            if wear.told ~= wear.want then
                wear.told = wear.want
                log("these clothes don't load: " .. wear.kinds[wear.want][1])
            end
            wear.drop(wear.coming)
            wear.failed, wear.coming, wear.making = wear.want, nil, nil
        end
    end
    if clock >= wear.look then
        wear.look = clock + 0.5
        wear.hide_pack()
    end
end

-- Dressed for the match, or there's nothing to wait for.
function wear.ready()
    return wear.ped == nil or wear.want == wear.on or wear.want == wear.failed
end

function guest.release()
    if guest.clothes ~= nil then
        call("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", guest.clothes)
        guest.clothes = nil
    end
end

-- The double: hair and tattoos of the real one today, and tennis clothes that aren't like yours. True when they're on, or when there's nothing to do.
function guest.dress(who)
    if who.dressed then
        return true
    end
    if guest.clothes == nil then
        local real, kind = guest.real(who.guest.hash), wear.kind(who.guest.hash)
        if not wear.fetch(kind, (wear.on or 1) % #kind + 1) then
            return false
        end
        local own = wear.read(who.ped)
        local list = real ~= nil and wear.read(real) or own
        guest.asked = clock
        guest.clothes, guest.called = nil, nil
        if list ~= nil then
            guest.clothes, guest.called = wear.any(list, kind, (wear.on or 1) % #kind + 1)
        end
        if guest.clothes == nil then
            log("no clothes for " .. who.name)
            who.dressed = true
            return true
        end
        guest.suit, guest.put, guest.tries, guest.own = nil, nil, 0, own
        for _, suit in ipairs(kind) do
            guest.suit = suit[1] == guest.called and suit or guest.suit
        end
    end
    -- The game puts them on a moment later, and sometimes takes most of them off again. So look before anybody sees it.
    if guest.put ~= nil then
        if clock - guest.put < 0.7 then
            return false
        elseif wear.wears(who.ped, guest.suit) ~= false or guest.tries >= 4 then
            local on = wear.wears(who.ped, guest.suit) ~= false
            log(who.name .. (on and " is dressed: " or " isn't fully dressed: ") .. guest.called .. (guest.tries > 1 and ", try " .. guest.tries or ""))
            who.dressed, guest.done, guest.ped, guest.put, guest.watch = true, clock, who.ped, nil, clock + 0.5
            return true
        end
        guest.put = nil
        if guest.tries == 2 and guest.own ~= nil then -- the game hasn't loaded the tennis clothes, so the ones they came in go back on
            local old = wear.make(guest.own)
            if old ~= nil then
                guest.release()
                guest.clothes, guest.called, guest.suit = old, "their own clothes", { "own" }
                for _, piece in ipairs(guest.own) do
                    guest.suit[#guest.suit + 1] = string.sub(piece, 3)
                end
            end
        end
    end
    if wear.put(who.ped, guest.clothes) then
        guest.put, guest.tries = clock, guest.tries + 1
    elseif clock - guest.asked > 5.0 + guest.tries then
        log("the clothes don't load")
        guest.release()
        who.dressed = true
    end
    return who.dressed == true
end

function guest.gone()
    if guest.leaving ~= nil then
        delete(guest.leaving, "PED::DELETE_PED")
        log("the double is gone")
        guest.leaving = nil
    end
end

-- Every tick. A double never stays in the city.
function guest.work()
    if guest.clothes ~= nil and guest.done ~= nil then
        if clock - guest.done > 4.0 or not exists(guest.ped) then
            guest.release()
            guest.done = nil
        elseif clock >= guest.watch then
            guest.watch = clock + 0.5
            if wear.wears(guest.ped, guest.suit) == false and wear.put(guest.ped, guest.clothes) then
                log("some clothes were gone, on again")
            end
        end
    end
    if guest.leaving == nil or clock < (guest.next_look or 0.0) then
        return
    end
    guest.next_look = clock + 0.3
    if not exists(guest.leaving) then
        guest.leaving = nil
        return
    end
    local x, y = at(guest.leaving)
    local mx, my = at(me)
    local _, _, mine = guest.who()
    if x == nil or mx == nil or mine ~= guest.mine or call("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") == true or call("VISE::_IS_MISSION_ACTIVE", "->b") == true
        or (x - mx) ^ 2 + (y - my) ^ 2 > 80.0 ^ 2 then
        guest.gone()
    elseif call("ENTITY::IS_ENTITY_ON_SCREEN", "h->b", guest.leaving) == true then
        guest.unseen = clock
    elseif clock - (guest.unseen or 0.0) > 1.2 then
        guest.gone()
    end
end

-- The courts of Leonida on the map --------------------------------------------------------------------------------------------------
-- The places are from the maps that people have drawn. Once you've been to one, the marker goes to the middle of its net.

local places = {
    LIST = { -- courts where a net stands and nothing is in the way. T works at every other net, too
        { "Port Vice City", 469.4, -513.7 }, { "Catalan Key", -395.7, -2005.8 }, { "Courtland Park Stadium", -261.0, -1916.8 }, -- the stadium's entrance
    },
    next = 0.0, i = 0, broken = 0,
}

function places.style()
    if places.look == nil then
        places.look = vise.joaat("blip_style_friendly")
        local map = type(vise.gameui) == "table" and vise.gameui.map or nil
        if type(map) == "table" and type(map.sprite_add) == "function" and type(map.style_add) == "function" then
            local ok, sprite, why = pcall(map.sprite_add, "tennis_anyone", { image = SOUNDS .. "ball.png", shape = "circle", fit = "cover", rim = 8, rim_color = 0xFFFFFF })
            local fine, style, reason = false, nil, nil
            if ok and type(sprite) == "number" and sprite ~= 0 then
                fine, style, reason = pcall(map.style_add, "tennis_anyone", { sprite = sprite })
            end
            if fine and type(style) == "number" and style ~= 0 then
                places.look = style
            else
                log("no icon of our own: " .. tostring(ok and (type(sprite) ~= "number" and why or reason) or sprite) .. ". Is the folder tennis_anyone in the scripts folder?")
            end
        end
    end
    return places.look
end

function places.unmark(one)
    if one.blip ~= nil then
        local cell = buffer.create(4)
        buffer.writei32(cell, 0, one.blip)
        call("MAP::REMOVE_BLIP", "buf->", cell)
        one.blip = nil
        if one.key ~= nil then
            pcall(vise.gameui.text_key_release, one.key)
            one.key = nil
        end
    end
end

-- One marker at a time, and now and then a look whether they're still there: loading a game takes them away.
function places.work()
    if not MAP or places.broken > 3 or clock < places.next or clock < 4.0 or not exists(me) then
        return
    end
    places.i = places.i % #places.LIST + 1
    local one = places.LIST[places.i]
    places.next = clock + (one.blip == nil and 0.2 or 2.0)
    if one.blip ~= nil and call("MAP::DOES_BLIP_EXIST", "i32->b", one.blip) ~= false then
        return
    end
    one.blip = nil
    local id = call("MAP::BLIP_ADD_FOR_COORDS", "u32,v3->i32", places.style(), one[2], one[3], 5.0)
    if type(id) ~= "number" or id == 0 then
        places.broken = places.broken + 1
        return
    end
    one.blip = id
    if type(vise.gameui) == "table" and type(vise.gameui.text_key) == "function" then
        if one.key == nil then
            local ok, key = pcall(vise.gameui.text_key, "Tennis: " .. one[1])
            one.key = ok and type(key) == "number" and key ~= 0 and key or nil
        end
        if one.key ~= nil then
            call("MAP::_BLIP_SET_TEXT_BY_HASH", "i32,u32->", id, one.key)
        end
    end
end

local function able()
    me = call("PLAYER::PLAYER_PED_ID", "->h")
    if not exists(me) then
        return false, "you're gone"
    elseif call("ENTITY::IS_ENTITY_DEAD", "h->b", me) == true then
        return false, "you're dead"
    elseif (call("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", me) or 0) > 0 then
        return false, "the police are here"
    elseif exists(call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)) then
        return false, "you're in a car"
    end
    if call("VISE::_IS_MISSION_ACTIVE", "->b") == true then
        return false, "you're in a mission"
    end
    if type(vise.gameui) == "table" and type(vise.gameui.mission_flag) == "function" then
        local ok, flag = pcall(vise.gameui.mission_flag)
        if ok and flag == true then
            return false, "you're in a mission"
        end
    end
    return true
end

-- Where a match starts: a yellow circle behind the nearer baseline of a court, and one under the canopy of the stadium. Inside it the game's own prompt
-- asks you. The stadium has no way to its court on foot, so the picture goes dark for a moment, and after the match you're outside again.

local gate = { x = -261.0, y = -1916.8, z = 5.2, turn = 2.40, inside = false, HIGH = 0.22, WIDE = 1.7 }
do
    local ok, prompts = pcall(require, "prompt_helpers")
    gate.prompts = ok and type(prompts) == "table" and type(prompts.at) == "function" and prompts or nil
end

-- Nobody plays on a wet court. The ground stays wet for a while after the rain.
function gate.wet()
    return RAIN and ((call("MISC::GET_RAIN_LEVEL", "->f32") or 0.0) > 0.02 or (call("MISC::_GET_RAIN_PUDDLE_LEVEL", "->f32") or 0.0) > 0.12)
end

-- Puddles can stay for days in this city, in the best weather. They're values of the picture, without names, so for a match they're nothing.
gate.PUDDLES = { 0x39EC906A, 0x858D1733, 0x2D39F033, 0x3740DA1B, 0x6BE7BF59, 0x2E89FC8E }

function gate.puddles(dry)
    if dry then
        gate.floor = gate.floor or {}
        gate.floor.x, gate.floor.y = court.x, court.y
    end
    if dry and gate.floor.on == nil or not dry and gate.floor ~= nil and gate.floor.on then
        for _, value in ipairs(gate.PUDDLES) do
            if dry then
                call("VISE::_SET_TIMECYCLE_VAR_OVERRIDE", "u32,f32->b", value, 0.0)
            else
                call("VISE::_CLEAR_TIMECYCLE_VAR_OVERRIDE", "u32->b", value)
            end
        end
    end
    if dry then
        gate.floor.on = true
        gate.lens()
    else
        gate.floor = nil
        if gate.sunlight ~= nil then
            gate.sunlight = nil
            call("VISE::_CLEAR_TIMECYCLE_VAR_OVERRIDE", "u32->b", gate.SUN)
        end
    end
end

-- The stands of the stadium are dark and its court is light: around noon the game's picture washes the dry court out. A camera of real television closes
-- its lens then; here the sun loses up to four tenths of its light between nine and half past three.
gate.SUN = vise.joaat("light_dir_mult")

function gate.lens()
    if clock < (gate.look_up or 0.0) or (gate.floor.x - lamps.x) ^ 2 + (gate.floor.y - lamps.y) ^ 2 > 60.0 ^ 2 then
        return
    end
    gate.look_up = clock + 1.0
    local hour = (call("CLOCK::GET_CLOCK_HOURS", "->i32") or 12) + (call("CLOCK::GET_CLOCK_MINUTES", "->i32") or 0) / 60.0
    local sun = 1.0 - 0.4 * math.clamp((3.25 - math.abs(hour - 12.25)) / 1.75, 0.0, 1.0)
    if gate.sunlight == nil or math.abs(gate.sunlight - sun) > 0.004 then
        gate.sunlight = sun
        call("VISE::_SET_TIMECYCLE_VAR_OVERRIDE", "u32,f32->b", gate.SUN, sun)
    end
end

-- Every tick: a dry floor from the match screen on until you leave the court. A shower in a match is sent away (see gate.sun), so the floor stays dry then.
function gate.sweep()
    local raining = state == "off" and (call("MISC::GET_RAIN_LEVEL", "->f32") or 0.0) > 0.05
    if court ~= nil and state ~= "off" and state ~= "waits" then
        gate.puddles(true)
    elseif gate.floor ~= nil then
        local x, y = at(me)
        if raining or gate.inside and state == "leaves" and lobby.dark >= 1.0 or x == nil or (x - gate.floor.x) ^ 2 + (y - gate.floor.y) ^ 2 > 70.0 ^ 2 then
            gate.puddles(false)
        end
    end
end

-- The dry weather of the mod: "sunny" after a day of waiting, "clouds" when rain would come into a match. Nothing gives the weather back to the game.
function gate.weather(name)
    if name ~= nil then
        gate.sky = clock
        log("the sky: " .. name)
        call("MISC::SET_WEATHER_TYPE", "u32,b,b,b,f32,b,b->", vise.joaat(name), false, true, true, 2.0, false, false)
    elseif gate.sky ~= nil then
        gate.sky = nil
        call("MISC::CLEAR_OVERRIDE_WEATHER", "->")
        call("MISC::CLEAR_WEATHER_TYPE_PERSIST", "->")
    end
end

-- Every tick: does it stay dry for the match? The forecast is the game's own, in hours of the game.
function gate.sun()
    if not RAIN or clock < (gate.look or 0.0) then
        return
    end
    gate.look = clock + 5.0
    if state == "off" then
        if gate.sky ~= nil and clock - math.max(gate.sky, since) > 40.0 then
            gate.weather()
        end
    elseif score ~= nil and gate.sky == nil then
        for hours = 0, 2 do
            if (call("MISC::_GET_RAINFALL_FORECAST_IN_HOURS", "f32->f32", hours * 0.5) or 0.0) > 0.0 then
                gate.weather("clouds")
                return
            end
        end
    end
end

-- You want to play. True when the court is dry. When it's wet you hear that once, and the next time you wait.
function gate.dry(button)
    if not gate.wet() then
        gate.asked = nil
        return true
    elseif gate.asked == nil or clock - gate.asked > 20.0 then
        gate.asked = clock
        gate.note = tip("The courts are wet right now. Come back later, or press " .. (button or lobby.pad and "~INPUT_CONTEXT_Y~" or KEY) .. " to wait until they're dry.", 8)
    else
        gate.asked = nil
        gate.hide()
        gate.phase, gate.black = "dims", true
        if gate.note ~= nil and type(vise.gameui.cancel) == "function" then
            pcall(vise.gameui.cancel, gate.note)
        end
        go("waits")
        log("waits for a dry court")
    end
    return false
end

-- The picture while you wait. It stands still, and the sun goes down in it.
function gate.scenery()
    local x, y, z, look_x, look_y, look_z = gate.x + 75.0, gate.y - 30.0, gate.z + 33.0, lamps.x - 10.0, lamps.y - 16.0, gate.z + 33.0
    if gate.cx == nil or not gate.door then
        local near = lobby.near
        local px, py, pz = at(me)
        if near ~= nil then
            px, py = near.x, near.y
        end
        look_x, look_y, look_z = px - 9.78, py + 2.08, pz + 5.5
        x, y, z = px, py, pz + 9.0
        for _, far in ipairs({ 24.0, 16.0, 9.0 }) do
            local cx, cy, high = px + 0.978 * far, py - 0.208 * far, pz + 3.5 + far * 0.2
            if free_way(px, py, pz + 3.0, cx, cy, high) then
                x, y, z = cx, cy, high
                break
            end
        end
    end
    if not eye.make(0.0, 0.0) then
        return
    end
    local dx, dy = look_x - x, look_y - y
    call("CAMERA::SET_CAM_COORD", "i32,v3,b->", eye.id, x, y, z, false)
    call("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", eye.id, math.atan2(look_z - z, math.sqrt(dx * dx + dy * dy)), 0.0, math.atan2(-dx, dy) % (2.0 * math.pi), 2, false)
    call("CAMERA::SET_CAM_FOV", "i32,f32->", eye.id, 55.0)
    eye.show()
    if (call("GRAPHICS::GET_TIMECYCLE_MODIFIER_INDEX", "->i32") or 0) < 0 then -- the look of the game's own nights in bed: no white mornings
        gate.graded = true
        call("GRAPHICS::_SET_TIMECYCLE_MODIFIER_BY_HASH", "u32->", vise.joaat("timelapse_sleep"))
    end
end

-- Everything back to normal.
function gate.wake()
    gate.black, gate.phase, gate.skip = nil, nil, nil
    if gate.graded then
        gate.graded = nil
        call("GRAPHICS::CLEAR_TIMECYCLE_MODIFIER", "->")
    end
    drop_camera()
end

function gate.seconds()
    return (call("CLOCK::GET_CLOCK_HOURS", "->i32") or 0) * 3600 + (call("CLOCK::GET_CLOCK_MINUTES", "->i32") or 0) * 60 + (call("CLOCK::GET_CLOCK_SECONDS", "->i32") or 0)
end

-- A whole day goes by, exactly once around.
function gate.wait(dt)
    local fine, why = able()
    if not fine then
        gate.wake()
        go("off")
        tip("Not now: " .. why .. ".", 4)
        return
    end
    for _, list in ipairs({ BLOCKED, tv.WALK }) do
        for _, control in ipairs(list) do
            call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
        end
    end
    if gate.phase == "dims" and lobby.dark >= 1.0 then
        gate.scenery()
        gate.phase, gate.black, gate.passed, gate.from, gate.turned = "day", nil, 0.0, gate.seconds(), false
    elseif gate.phase == "day" then
        gate.passed = gate.skip and 20.0 or gate.passed + dt
        local share = math.clamp((gate.passed - 1.6) / 11.5, 0.0, 1.0)
        if share > 0.0 then
            local much = (gate.from + math.floor(86400.0 * share * share * (3.0 - 2.0 * share)) - gate.seconds()) % 86400
            if much > 0 and (much < 43200 or gate.skip) then
                call("CLOCK::ADD_TO_CLOCK_TIME", "i32,i32,i32->", 0, 0, much)
            end
        end
        if share > 0.03 and not gate.turned then
            gate.turned = true
            gate.weather("sunny")
        end
        if gate.passed > 14.2 then
            gate.phase, gate.black = "ends", true
        end
    elseif gate.phase == "ends" and lobby.dark >= 1.0 then
        call("MISC::_REMOVE_WETNESS", "->")
        gate.wake()
        log("a day later, and dry")
        if gate.door then
            gate.moved = nil
            go("enters")
        else
            go("off")
            lobby.open()
        end
    end
end

function gate.hide()
    marks.drop("gate")
    gate.ask(nil)
end

-- The prompt of the game, only while you stand in the circle.
function gate.ask(x, y, z)
    if x == nil then
        if gate.id ~= nil then
            pcall(gate.prompts.remove, gate.id)
            gate.id = nil
        end
    elseif gate.prompts ~= nil and (gate.id == nil or gate.prompts.exists ~= nil and not gate.prompts.exists(gate.id)) then -- the game takes them away when it loads
        gate.words = "PLAY TENNIS"
        local ok, id = pcall(gate.prompts.at, x, y, z, lobby.words.get(gate.words))
        gate.id = ok and type(id) == "number" and id or nil
        if gate.id == nil and not warned.prompt then
            warned.prompt = true
            log("no prompt: " .. tostring(id))
        end
    end
end

-- The nearest circle: x, y, is it the entrance?
function gate.nearest(x, y)
    local best, bx, by, door = 60.0 ^ 2, nil, nil, false
    local far = (gate.x - x) ^ 2 + (gate.y - y) ^ 2
    if far < best then
        best, bx, by, door = far, gate.x, gate.y, true
    end
    local n = lobby.near
    if n ~= nil then
        for side = -1, 1, 2 do
            local cx, cy = n.x + n.ax * side * (LONG + 1.6), n.y + n.ay * side * (LONG + 1.6)
            far = (cx - x) ^ 2 + (cy - y) ^ 2
            if far < best then
                best, bx, by, door = far, cx, cy, false
            end
        end
    end
    return bx, by, door, math.sqrt(best)
end

-- Every tick while there's no match. True when you want to play.
function gate.work()
    if not START then
        return false
    end
    local x, y, z = at(me)
    if x == nil then
        gate.hide()
        return false
    end
    if clock >= (gate.next or 0.0) then
        gate.next = clock + 0.4
        local cx, cy, door = gate.nearest(x, y)
        gate.free = cx ~= nil and able()
        if cx ~= gate.cx or cy ~= gate.cy then
            gate.hide()
            gate.cx, gate.cy, gate.cz, gate.door = cx, cy, nil, door
        end
        if cx ~= nil and gate.cz == nil then
            local floor = ground(cx, cy, z)
            gate.cz = floor ~= nil and math.abs(floor - z) < 8.0 and floor or nil
        end
    end
    if gate.cz == nil or not gate.free then
        gate.hide()
        return false
    end
    if marks.ready() then
        marks.put("gate", gate.cx, gate.cy, gate.cz + 0.01, gate.WIDE, gate.HIGH, "COLOR_YELLOW_BRIGHT", 0.5)
    end
    local far = math.sqrt((gate.cx - x) ^ 2 + (gate.cy - y) ^ 2)
    if far < 1.3 and math.abs(z - gate.cz) < 2.5 then
        gate.ask(gate.cx, gate.cy, gate.cz + 1.0)
        if gate.prompts == nil then
            if not gate.told then
                gate.told = true
                tip("Press " .. KEY .. " to play tennis.", 6)
            end
            return false
        end
        if gate.id == nil then
            return false
        end
        local words = gate.asked ~= nil and clock - gate.asked < 20.0 and "WAIT UNTIL IT'S DRY" or "PLAY TENNIS"
        if words ~= gate.words and type(gate.prompts.set_text) == "function" then
            gate.words = words
            pcall(gate.prompts.set_text, gate.id, lobby.words.get(words))
        end
        local ok, hit = pcall(gate.prompts.pressed, gate.id)
        return ok and hit == true
    elseif far > 1.8 then
        gate.ask(nil)
        gate.told, gate.asked = nil, nil
    end
    return false
end

-- You, somewhere else, while the picture is dark.
function gate.move(x, y, z, turn)
    local floor = ground(x, y, z)
    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", me, x, y, (floor or z - 1.0) + 1.0, true, false, true, 0.0)
    call("ENTITY::SET_ENTITY_HEADING", "h,f32->", me, turn % (2.0 * math.pi))
end

-- PengVIn port: are you really still in the stadium? Not after a teleport, another save, a death or as somebody else far away. Then nobody is moved to its entrance.
function gate.there()
    local x, y = at(me)
    local near = x ~= nil and exists(me) and call("ENTITY::IS_ENTITY_DEAD", "h->b", me) ~= true and (x - lamps.x) ^ 2 + (y - lamps.y) ^ 2 < 60.0 ^ 2
    gate.inside = near and (gate.inside or court ~= nil and (court.x - lamps.x) ^ 2 + (court.y - lamps.y) ^ 2 < 25.0)
    return gate.inside
end

-- In and out of the stadium.
function gate.travel()
    if not exists(me) then
        go("off")
        return
    end
    if lobby.dark < 1.0 then
        return
    elseif state == "leaves" then
        crew.leave(false)
        gate.inside = false
        gate.move(gate.x, gate.y, gate.z, gate.turn)
        go("off")
        next_look = clock + 1.0
        return
    end
    if gate.moved == nil then
        gate.moved, gate.tried = clock, clock + 0.3
        gate.move(lamps.x - lamps.ax * 12.3, lamps.y - lamps.ay * 12.3, lamps.z + 1.0, math.atan2(-lamps.ax, lamps.ay))
        gate.inside = true
    elseif clock >= gate.tried then
        gate.tried = clock + 0.4
        lobby.open()
        if state == "enters" and clock - gate.moved > 6.0 then
            tip("The court isn't there yet. Try again in a moment.", 5)
            go("leaves")
        end
    end
end

-- A net at x, y: which of them is it?
local former = nil -- who played you last
local strays = require("tennis_strays")

function guest.late(who) -- somebody who was asked for and hasn't come yet
    local one = { x = who.x, y = who.y, z = who.z, model = who.model }
    strays.add(function()
        if one.model ~= nil and guest.real(guest.who()) ~= nil then
            return true -- Jason or Lucia in person is about: hands off
        end
        return find_player(one) and (delete(one.ped, "PED::DELETE_PED") or true)
    end)
end

local function clean_up()
    tv.calm()
    tv.list, tv.now, tv.next, tv.flip = nil, nil, nil, false
    view = {}
    drop_camera()
    for _, who in ipairs({ you or false, her or false }) do
        if who and who.body ~= nil and exists(who.ped) then
            who.body:clear()
        end
    end
    if ball ~= nil then
        if not find_object(ball) and ball.x ~= nil then -- it may have come just now, or comes later
            local late = ball
            strays.add(function() return find_object(late) and (delete(late.handle, "OBJECT::DELETE_OBJECT") or true) end)
        end
        delete(ball.handle, "OBJECT::DELETE_OBJECT")
    end
    if net ~= nil and net.ours and net.x ~= nil then
        if not find_object(net) then
            local late = net
            strays.add(function() return find_object(late) and (delete(late.handle, "OBJECT::DELETE_OBJECT") or true) end)
        end
        delete(net.handle, "OBJECT::DELETE_OBJECT")
    end
    for _, who in ipairs({ her or false, you or false }) do
        if who and who.ai then
            if who.ped == nil and who.x ~= nil then
                if not find_player(who) then
                    guest.late(who)
                end
            end
            who.x = nil
            if DEMO and exists(who.ped) then
                delete(who.ped, "PED::DELETE_PED")
            end
            if who.guest ~= nil and exists(who.ped) then
                ends_move(who, 0.2)
                call("TASK::TASK_WANDER_STANDARD", "h,f32,i32->", who.ped, 10.0, 10)
                guest.leaving, guest.unseen, who.ped = who.ped, clock, nil
            end
            if exists(who.ped) then
                ends_move(who, 0.2)
                call("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", who.ped, false)
                call("TASK::TASK_WANDER_STANDARD", "h,f32,i32->", who.ped, 10.0, 10)
                call("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED", "buf->", buffer.fromstring(who.ped))
                former = who.ped
            end
        end
    end
    local mine = you ~= nil and not you.ai and you.ped or me -- who played, even if you're somebody else by now
    if you ~= nil and not you.ai and exists(mine) then
        ends_move(you, 0.2)
    end
    if before ~= nil and before ~= RACKET and exists(mine) then
        call("WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32->", mine, before, true, 0, false, false, 0)
    end
    court, net, ball, you, her, shot, before = nil, nil, nil, nil, nil, nil, nil
    if lobby.money.off() then
        tip("The match doesn't count, and neither does your bet. You keep your money.", 5)
    end
    cup.tells() -- you left right after the last ball
end

local function stop(why)
    if state ~= "off" and state ~= "leaves" then
        go(gate.there() and "leaves" or "off")
        lobby.close()
        clean_up()
        if cup.better then
            cup.better = nil
            save()
        end
        log("the match ends: " .. why)
        next_hint = clock + 60.0
    end
end


-- The Leonida Open ---------------------------------------------------------------------------------------------------------------------
-- Eight players, three rounds, and each one is harder than the one before. It's kept, so the next round can be another day and at another court.
-- names: eight first names, one of them is "you". r: who won in each round, as places in names. power: how well the others do against each other.

function cup.save()
    pcall(vise.storage.set, "tennis_anyone_open", cup.data)
end

function cup.me()
    local _, _, mine = guest.who()
    return guest.NAMES[mine] or "Player"
end

function cup.new()
    local pool = {}
    for _, one in ipairs(NAMES) do
        table.insert(pool, math.random(#pool + 1), one[1])
    end
    local spare = table.remove(pool)
    local place = math.random(8)
    table.insert(pool, place, "you")
    local friend = guest.free()
    if friend ~= nil then -- Jason or Lucia is in the other half, so you can only meet in the final
        pool[(place <= 4 and 4 or 0) + math.random(4)] = friend.name
    end
    cup.data = { round = 1, names = pool, spare = spare, r = {}, power = {} }
    for i, name in ipairs(pool) do
        cup.data.power[i] = friend ~= nil and name == friend.name and 300 or math.random(20, 100)
    end
    cup.save()
end

function cup.load()
    local ok, d = pcall(vise.storage.get, "tennis_anyone_open")
    if ok and type(d) == "table" and type(d.names) == "table" and #d.names == 8 and type(d.r) == "table" and type(d.power) == "table" and #d.power == 8
        and table.find(d.names, "you") ~= nil and type(d.round) == "number" and d.round >= 1 and d.round <= 4 and #d.r >= d.round - 1 then
        cup.data = d
    end
end

-- There's always one to play in. After the last ball of one, the next one gets its draw.
function cup.look()
    if cup.data == nil or cup.data.done then
        cup.new()
    end
end

-- Who plays in this round? Places in names. The fourth round is the winner alone.
function cup.list(round)
    return round == 1 and { 1, 2, 3, 4, 5, 6, 7, 8 } or cup.data.r[round - 1] or {}
end

function cup.word()
    local d = cup.data
    if d.done then
        return d.out and "NEXT YEAR" or "YOU WIN IT"
    end
    return (cup.ROUNDS[d.round] or ""):upper()
end

-- Your next opponent. When Jason or Lucia has no time, somebody else plays.
function cup.rival()
    local d = cup.data
    local list = cup.list(d.round)
    for i, n in ipairs(list) do
        if d.names[n] == "you" then
            local other_one = list[i % 2 == 1 and i + 1 or i - 1]
            local name = d.names[other_one]
            local friend = guest.free()
            if (name == "Jason" or name == "Lucia") and (friend == nil or friend.name ~= name) then
                d.names[other_one], d.spare, name = d.spare, name, d.spare
            end
            return name
        end
    end
    return d.spare
end

-- Your match is over, and so are the others of this round.
function cup.over(won)
    local d = cup.data
    d.out = not won
    if won then
        lobby.money.round(d.round, rules, me)
    end
    repeat
        local list, winners = cup.list(d.round), {}
        for i = 1, #list, 2 do
            local a, b = list[i], list[i + 1]
            local first = math.random() * (d.power[a] + d.power[b]) < d.power[a]
            if d.names[a] == "you" then
                first = won
            elseif d.names[b] == "you" then
                first = not won
            end
            winners[#winners + 1] = first and a or b
        end
        d.r[d.round] = winners
        d.round = d.round + 1
    until won or d.round > 3
    if d.round > 3 then
        d.done = true
        record.titles = record.titles + (won and 1 or 0)
    end
    cup.save()
    log("Leonida Open: " .. (won and "won, now round " .. d.round or "out"))
    return d.done and won and "You win the Leonida Open!" or won and "You're in the " .. cup.ROUNDS[d.round]:lower() .. ". It waits for you at any court." or "You're out of the Leonida Open. The next one can begin right away."
end

-- PengVIn port: the last ball decides everything at once: the record, the bet, the prize money and the draw. Whoever leaves before the end of the pictures
-- has the same as somebody who stays. What there is to say about it waits for the end, or for the moment you leave.
function cup.settle(won)
    record[won and "won" or "lost"] = record[won and "won" or "lost"] + (DEMO and 0 or 1)
    lobby.money.decided(won, me)
    score.result = rules.mode == 2 and cup.over(won) or (won and "Nice match! " or "Close one. ") .. "Won " .. record.won .. ", lost " .. record.lost .. "."
    save()
end

function cup.tells()
    if score ~= nil and score.result ~= nil then
        tip(lobby.words.get(score.result) .. (lobby.money.said() or ""), 8)
        score.result = nil
    end
end

-- Where to play: a net of the city, or room for one of our own. True when there is a court.
local function find_court()
    local fine, why = able()
    if not fine then
        tip("Not now: " .. why .. ".", 4)
        return false
    end
    if type(vise.anim) ~= "table" or type(vise.anim.play) ~= "function" then
        tip("Tennis needs VISE 1.0.0 or newer.", 6)
        return false
    elseif moves == nil then
        tip("The file lib/tennis_swings.luau is missing. Copy the folder lib of the mod into the scripts folder, too.", 8)
        return false
    end
    court, net = nil, nil
    local found = find_net(30.0, 60)
    if found ~= nil then
        local x, y, z, along_x, along_y = net_place(found)
        if x ~= nil then
            local px, py = at(me)
            local ax, ay = -along_y, along_x
            if (x - px) * ax + (y - py) * ay < 0.0 then
                ax, ay = -ax, -ay
            end
            court = make_court(x, y, z, ax, ay)
            net = { handle = found, ours = false }
        end
    end
    if court == nil then
        court = find_room()
        if court == nil then
            tip("No room for a court here. You need about 25 flat metres in front of you.", 6)
            log("no room for a court")
            return false
        end
        net = { ours = true }
    end
    return true
end

-- The match with the rules that you chose. The screen is black now, so nobody sees how things and people come.
local function begin()
    if net.ours then
        ask_for(net, NET, court.x, court.y, court.z)
    elseif not DEMO then -- to your baseline
        local px, py, pz = at(me)
        local under = px ~= nil and ground(px, py, pz - 1.0) or nil
        local x, y, z = world(-12.3, 1.0, under ~= nil and math.clamp(pz - under, 0.8, 1.2) or 1.0)
        call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", me, x, y, z, true, false, true, 0.0)
        call("ENTITY::SET_ENTITY_HEADING", "h,f32->", me, facing(-1.0))
    end
    if rules.hour ~= nil then
        call("CLOCK::SET_CLOCK_TIME", "i32,i32,i32,b->", rules.hour, 0, 0, false)
    end
    log(string.format("0.1.1 begins on %s at %.1f, %.1f, looking to %.2f, %.2f, ground %.2f %.2f %.2f", net.ours and "the street" or "a court", court.x, court.y, court.ax, court.ay, court.z_you, court.z, court.z_her))
    if former ~= nil and exists(former) and tostring(call("ENTITY::GET_ENTITY_MODEL", "h->u64", former)):upper() == tostring(RIVAL):upper() then -- your last opponent goes home now
        call("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", former, true, true)
        delete(former, "PED::DELETE_PED")
    end
    former = nil
    guest.gone()
    wear.start(wear.want or OUTFIT) -- without a match screen it's only now
    before = call("WEAPON::GET_SELECTED_PED_WEAPON", "h->u32", me)
    you = { ped = me, side = -1.0, name = "You" }
    her = { side = 1.0, name = rules.mode == 2 and cup.rival() or NAMES[math.random(#NAMES)][1], ai = true }
    cup.run = 0
    local friend = nil
    if not DEMO and (rules.mode ~= 2 and rules.partner or rules.mode == 2 and guest.NAMES[select(1, guest.who())] == her.name) then
        friend = guest.free()
    end
    if friend ~= nil then
        her.guest, her.model, her.name = friend, friend.model, friend.name
        local _, _, mine = guest.who()
        guest.mine = mine
    end
    score = { you = 0, her = 0, games_you = 0, games_her = 0, sets_you = 0, sets_her = 0, server = "you", past = {}, big = {}, stats = { you = {}, her = {} } }
    shot = nil
    her.x, her.y, her.z = world(11.5, 0.0, 0.1)
    crew.come()
    call("VISE::_CREATE_PED", "u64,v3,f32->i32", her.model or RIVAL, her.x, her.y, her.z, facing(1.0))
    if DEMO then
        you = { side = -1.0, name = "You", ai = true }
        you.x, you.y, you.z = world(-11.5, 0.0, 0.1)
        call("VISE::_CREATE_PED", "u64,v3,f32->i32", RIVAL, you.x, you.y, you.z, facing(-1.0))
    end
    ball = {}
    local x, y, z = at(me)
    ask_for(ball, BALL, x + court.ax * 1.2, y + court.ay * 1.2, z + 0.2)
    if not DEMO then
        arm(me)
    end
    go("loads")
end

-- The match screen -------------------------------------------------------------------------------------------------------------------
-- In the look of the game's own menus (VISE's ui_kit draws it), with the court behind it. Without the kit the match begins with the settings above.

lobby.GAMES, lobby.SETS, lobby.HOURS = { 1, 2, 3, 4, 6 }, { 1, 3, 5 }, { false, 8, 13, 18, 22 }
do
    local ok, kit = pcall(require, "ui_kit")
    lobby.kit = ok and type(kit) == "table" and type(kit.menu) == "function" and kit or nil
    if lobby.kit == nil then
        log("no match screen: " .. tostring(kit):sub(1, 120))
    end
end

function lobby.close()
    local menu = lobby.menu
    lobby.menu = nil
    if menu ~= nil and lobby.kit ~= nil then
        pcall(lobby.kit.unfocus, menu)
    end
    lobby.help.close()
end

-- Closed with the back button, or because you pressed Play.
function lobby.closed()
    if lobby.menu == nil then
        return
    end
    lobby.menu = nil
    if state ~= "lobby" then
        return
    elseif lobby.play then
        go("dims")
    else
        go(gate.there() and "leaves" or "off")
        drop_camera()
        court, net = nil, nil
        next_hint = clock + 120.0
        log("no match")
    end
end

-- What the rows say now.
function lobby.read(menu)
    local function pick(id)
        local _, i = menu:value(id)
        return tonumber(i) or 1
    end
    rules.mode = math.clamp(pick("mode"), 1, 3)
    rules.partner = lobby.friend ~= nil and pick("other") == 2
    rules.sets, rules.games, rules.level = lobby.SETS[pick("sets")] or SETS, lobby.GAMES[pick("games")] or GAMES, levels.pick(menu)
    if rules.mode == 2 then
        cup.look()
        rules.level = levels.pick(menu, cup.data.round)
    end
    lobby.money.choose(menu)
    rules.hour = lobby.HOURS[pick("hour")] or nil
    if not net.ours then
        local full = CROWD > 0 and math.clamp(CROWD, 1, 100) or 75
        rules.crowd = ({ 0, full // 2, full })[pick("crowd")] or CROWD
        rules.people = ({ 0, 20, PEOPLE })[pick("crowd")] or 20 -- PengVIn port: people cost pictures a second, so it begins with a few
        rules.officials = menu:value("officials") == true
    end
    local camera = pick("view")
    eye.on, rules.cuts = camera <= 2, camera == 1
    if rules.mode == 3 then -- nobody watches you practice
        rules.crowd, rules.officials, rules.cuts = 0, false, false
    end
    lobby.taste(menu)
end

-- Clothes and the scoreboard change while you choose. After a change of clothes the camera looks at you for a while.
function lobby.record()
    return "Won " .. record.won .. "   Lost " .. record.lost .. (record.titles > 0 and "   Titles " .. record.titles or "")
end

function lobby.taste(menu)
    local _, level = menu:value("level") -- what a difficulty means stands at the bottom for a while
    if lobby.level ~= nil and level ~= lobby.level then
        lobby.tells = clock + 8.0
    end
    lobby.level = level
    local means = lobby.tells ~= nil and clock < lobby.tells and levels.MEANS[tonumber(level) or 1] or nil
    menu.footer = lobby.words.get(lobby.money.line(menu, cup.data, clock, lobby.SETS, lobby.GAMES, means) or means or lobby.record())
    local _, board = menu:value("board")
    board = math.clamp(tonumber(board) or 1, 1, #hud.STYLES)
    if board ~= hud.look then
        hud.look = board
        lobby.boards = lobby.boards ~= nil and clock + 5.0 or nil -- the sample, instead of the draw of the tournament
    end
    lobby.boards = lobby.boards or 0.0
    local _, mode = menu:value("mode")
    cup.shown = mode == 2
    for id, without in pairs({ other = 2, sets = 3, games = 3, crowd = 3, officials = 3, bet = 3 }) do -- rows that mean nothing in a mode
        local row = menu:get(id)
        if row ~= nil then
            row.hidden = mode == without
        end
    end
    if cup.shown then
        cup.look()
    end
    if wear.ped ~= nil then
        local _, suit = menu:value("outfit")
        suit = math.clamp(tonumber(suit) or 1, 1, #wear.kinds)
        if suit ~= wear.want then
            wear.want, wear.failed, lobby.peek = suit, nil, clock + 6.0
        end
    end
end

function lobby.open()
    if state == "enters" and find_net(30.0, 60) == nil then -- the stadium is still loading
        return
    elseif state ~= "off" and state ~= "enters" or not find_court() then
        return
    end
    gate.hide()
    lobby.play, lobby.friend = false, guest.free()
    local kit = lobby.kit
    if kit == nil then
        rules.partner, rules.mode = lobby.friend ~= nil, 1
        go("dims")
        return
    end
    kit = lobby.words.kit(kit)
    local function nth(list, value)
        return table.find(list, value) or 1
    end
    local names, boards = {}, {}
    local _, _, mine = guest.who()
    for i, suit in ipairs(wear.kind(mine) or { { "Your Own" } }) do
        names[i] = suit[1]
    end
    for i, look in ipairs(hud.STYLES) do
        boards[i] = look.name
    end
    levels.keep()
    local rows = {
        kit.action("Play", function(menu)
            lobby.read(menu)
            lobby.play = true
            menu:close()
        end),
        kit.choice("Mode", { "Single Match", "Leonida Open", "Practice" }, 1, nil, { id = "mode" }),
        kit.choice("Opponent", lobby.friend ~= nil and { "Local Player", lobby.friend.name } or { "Local Player" }, 2, nil, { id = "other" }),
        kit.choice("Outfit", names, math.clamp(OUTFIT, 1, #names), nil, { id = "outfit" }),
        kit.choice("Sets", { "1", "Best of 3", "Best of 5" }, nth(lobby.SETS, SETS), nil, { id = "sets" }),
        kit.choice("Games per Set", { "1", "2", "3", "4", "6" }, nth(lobby.GAMES, GAMES), nil, { id = "games" }),
        kit.choice("Difficulty", levels.NAMES, LEVEL + 1, nil, { id = "level", key = levels.KEY }),
        kit.choice("Time of Day", { "Now", "Morning", "Midday", "Evening", "Night" }, 1, nil, { id = "hour", key = false }),
    }
    local stakes = lobby.money.options()
    if stakes ~= nil then
        table.insert(rows, 8, kit.choice("Bet", stakes, 1, nil, { id = "bet" }))
    end
    if not net.ours then
        rows[#rows + 1] = kit.choice("Crowd", { "Empty", "A Few", "Many" }, CROWD > 0 and 2 or 1, nil, { id = "crowd" })
        rows[#rows + 1] = kit.toggle("Umpire and Line Judges", OFFICIALS, nil, { id = "officials" })
    end
    rows[#rows + 1] = kit.choice("Scoreboard", boards, math.clamp(BOARD, 1, #boards), nil, { id = "board" })
    rows[#rows + 1] = kit.choice("Camera", { "TV with Cuts", "TV", "Your Own" }, TENNIS_CAMERA and (CUTS and 1 or 2) or 3, nil, { id = "view" })
    lobby.help.row(kit, rows)
    lobby.boards, lobby.level, lobby.tells = nil, nil, nil
    lobby.menu = kit.menu("Tennis", rows, { save = "tennis_anyone", blur = false, footer = lobby.words.get(lobby.record()), on_close = lobby.closed })
    lobby.menu:set_value("hour", 1) -- the time of day is a wish for one match
    lobby.menu:set_value("bet", 1) -- and so is a bet
    go("lobby")
    local _, suit = lobby.menu:value("outfit")
    lobby.peek = 0.0
    wear.start(math.clamp(tonumber(suit) or 1, 1, #names))
    kit.focus(lobby.menu)
    lobby.fresh = true
    log("the match screen is open")
end

-- Every tick: the screen itself, and the black between it and the match.
function lobby.work(dt)
    if lobby.fresh then -- opening it and drawing it at once is nearly more than VISE allows in one tick
        lobby.fresh = nil
        return
    end
    if state == "lobby" then
        lobby.awake = clock + 1.0
        if lobby.menu ~= nil then
            lobby.taste(lobby.menu)
        end
        if clock >= lobby.peek or not eye.at_you() then
            if lobby.peek > 0.0 and net.ours then
                drop_camera()
            end
            lobby.peek = 0.0
            eye.over_court()
        end
        if clock >= next_beat then
            next_beat = clock + 0.5
            local fine, why = able()
            local x, y = at(me)
            if not fine or x == nil or (x - court.x) ^ 2 + (y - court.y) ^ 2 > 45.0 ^ 2 then
                stop(why or "you left")
            elseif type(vise.events) == "table" then
                pcall(vise.events.emit, "leonida.rest", { seconds = 3.0 })
            end
        end
    elseif state == "dims" and lobby.dark >= 1.0 then
        if able() then
            begin()
        else
            stop("not now")
        end
    end
    if lobby.kit ~= nil and (clock < lobby.awake or view.board ~= nil or view.ring ~= nil) then
        if hud.handle == nil and type(lobby.kit.hud) == "function" and hud.ready() then
            hud.handle = lobby.kit.hud(hud.paint)
        end
        lobby.kit.tick(dt)
    end
end

local function load_all()
    local ready = moves.load()
    moves.files()
    for i = 1, 2 do
        pcall(vise.anim.request_dict, OFF[i])
    end
    for _, dict in ipairs({ STANCE, PRO, tv.MOODS.wins[1][1] }) do
        if vise.anim.has_dict_loaded(dict) ~= true then
            vise.anim.request_dict(dict)
        end
    end
    if ball.handle == nil then
        if find_object(ball) then
            call("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", ball.handle, false, false, false)
            call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ball.handle, true)
            ball.size = nil
            book.grows(1.5)
            call("TASK::MAKE_OBJECT_NOT_CARRIABLE", "h->", ball.handle) -- or the game offers to pick it up all the time
            ball.shown = true
            hide_ball()
        else
            ready = false
        end
    end
    if net.ours and net.handle == nil then
        if find_object(net) then
            call("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", net.handle, true)
            local _, _, _, ax, ay, along_x, lift = net_place(net.handle)
            if ax ~= nil then
                -- its long side goes across the street, and its middle to the middle
                local want = facing(1.0) + (along_x and 0.0 or math.pi / 2.0)
                call("ENTITY::SET_ENTITY_HEADING", "h,f32->", net.handle, want % (2.0 * math.pi))
                local x, y = net_place(net.handle)
                if x ~= nil then
                    call("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", net.handle, court.x * 2.0 - x, court.y * 2.0 - y, court.z + lift, false, false, false, 0.0)
                end
            end
        else
            ready = false
        end
    end
    if her.guest ~= nil and her.ped == nil and clock - since > 7.0 then
        log(her.name .. " doesn't come")
        tip(her.name .. " can't make it today.", 5)
        guest.late(her)
        her.guest, her.model, her.name = nil, nil, rules.mode == 2 and cup.data.spare or NAMES[math.random(#NAMES)][1]
        call("VISE::_CREATE_PED", "u64,v3,f32->i32", RIVAL, her.x, her.y, her.z, facing(1.0))
    end
    for _, who in ipairs({ her, you }) do
        if who.ped == nil then
            if find_player(who) then
                arm(who.ped)
            end
            ready = false
        elseif who.guest ~= nil and not guest.dress(who) then
            ready = false
        elseif who == you and not wear.ready() then
            ready = false
        elseif not armed(who.ped) then
            if clock - since > (who.again or 1.5) then
                who.again = clock - since + 1.5
                arm(who.ped)
            end
            ready = false
        end
    end
    return ready
end

-- Your place before a serve: behind the baseline to serve, across from the other player to return.
local to_serve
local function wait_at(u, w)
    you.wait = { u = u, w = w }
end

local function waiting_far()
    local u, w = place(you)
    return you.wait == nil and 0.0 or math.sqrt((u - you.wait.u) ^ 2 + (w - you.wait.w) ^ 2)
end

-- cut: the picture was somewhere else, so everybody can already be at their place.
local function next_point(cut)
    if rules.mode == 3 then
        cup.again()
        return
    end
    if score.over ~= nil then
        local won = score.over == "you"
        voice.any(won and you or her, { "won", "did", "smug", "taunt" }, 1.2)
        voice.any(won and her or you, { "lost", "high", "why" }, 4.0)
        if her.guest == nil then
            voice.any(her, { "bye" }, 6.8)
        end
        local many = rules.sets > 1 and "sets_" or "games_"
        say((won and "You win" or her.name .. " wins") .. " the match, " .. score[many .. "you"] .. " - " .. score[many .. "her"] .. ". Longest rally: " .. (score.rally_best or 0) .. ".", 6.0)
        cup.tells()
        if not DEMO then
            tv.numbers()
        end
        go("over")
        return
    end
    local what, whose = big_point()
    if what ~= nil and whose ~= score.server then
        book.count(whose, "chances")
    end
    to_serve(cut)
end
tv.next_point = next_point

-- Everybody to their places: before each point, and before a second serve.
function to_serve(cut)
    shot = nil
    hide_ball()
    local function go_to(who, u, w)
        if cut then
            tv.put(who, u, w)
        end
        run_to(who, u, w, 1.6)
    end
    if math.random(8) == 1 then
        voice.say(score.server == "you" and you or her, "focus", 0.6)
    end
    local even = (score.you + score.her) % 2 == 0
    if score.server == "you" then
        go_to(her, HOME, even and -2.3 or 2.3)
        wait_at(-12.3, even and 1.0 or -1.0)
        go("yours")
        if you.ai then
            go_to(you, -12.3, even and 1.0 or -1.0)
        elseif cut then
            tv.put(you, you.wait.u, you.wait.w)
        end
        if not you.ai and not score.told then
            score.told = true
            lobby.teach("Your serve. ~INPUT_ATTACK~ throws the ball up, once more just as you hit it is a fast serve. Aim with the stick.",
                "Your serve. Click once to throw the ball up, and again just as you hit it for a fast serve. Hold A or D to aim.", 9)
        end
    else
        go_to(her, 12.3, even and -1.0 or 1.0)
        wait_at(-HOME, even and 2.5 or -2.5)
        go("hers")
        if you.ai then
            go_to(you, -HOME, even and 2.3 or -2.3)
        elseif cut then
            tv.put(you, you.wait.u, you.wait.w)
        end
        if not you.ai and not score.told_ring then
            score.told_ring = true
            lobby.teach("Run to the ring and press when it's yellow. ~INPUT_ATTACK~ topspin, ~INPUT_AIM~ slice, ~INPUT_CONTEXT_Y~ lob.",
                "Run to the ring and click when it's yellow. Left: topspin. Right: slice, with S a drop shot. Q: lob.", 9)
        end
    end
end

-- Practice ------------------------------------------------------------------------------------------------------------------------------
-- No score and no serves. The other player drops a ball, hits it to you, and brings back whatever you hit. The board counts how long you two can do it.

function cup.again()
    shot, her.drop = nil, nil
    run_to(her, 11.6, 0.0, 1.6)
    wait_at(-HOME + 0.4, 0.0)
    go("hers")
    if not score.told_ring then
        score.told_ring = true
        lobby.teach("Run to the ring and press when it's yellow. ~INPUT_ATTACK~ topspin, ~INPUT_AIM~ slice, ~INPUT_CONTEXT_Y~ lob.",
            "Run to the ring and click when it's yellow. Left: topspin. Right: slice, with S a drop shot. Q: lob.", 9)
    end
end

function cup.feed()
    if her.swing ~= nil then
        return
    end
    local u, w = place(her)
    local there = her.goal ~= nil and math.abs(u - her.goal.u) + math.abs(w - her.goal.w) < 0.9
    if clock - since < 0.9 or not there and clock - since < 6.0 or place(you) > -4.0 or clock - since < 6.0 and waiting_far() > 3.0 then
        if there then
            book.grows(1.5)
            put_ball(hand(her))
        end
        return
    end
    relax(her)
    local x, y, z = hand(her)
    local hu, hw, hh = on_court(x, y, z)
    swing(her, "fore", clock + 0.95, function(bx, by, bz)
        local bu, bw, bh = on_court(bx, by, bz)
        go("rally")
        shot, her.drop, cup.run = nil, nil, 0
        board()
        local land_u, land_w = -between(7.6, 9.4), between(-2.4, 2.4)
        local far = math.sqrt((land_u - bu) ^ 2 + (land_w - bw) ^ 2)
        start_shot(her, make_flight(bu, bw, math.max(bh, 0.6), land_u, land_w, far / (10.0 + 1.3 * rules.level), false, "top"), bx, by, bz, "top")
    end)
    local to_u, to_w, to_h = on_court(book.meets(her, her.swing)) -- where the strings are at the hit
    her.drop = { from = clock, u = hu, w = hw, h = math.max(hh, 0.6), to_u = to_u, to_w = to_w, to_h = to_h }
end

-- Every tick: the ball falls out of the hand, comes up again and is on the strings when they hit it.
function cup.falls()
    local d = her.drop
    if d == nil or her.swing == nil or shot ~= nil then
        return
    end
    local t, down = clock - d.from, math.sqrt(2.0 * (d.h - RADIUS) / G)
    local share = math.clamp(t / 0.95, 0.0, 1.0)
    local left = 0.95 - down
    local up = (d.to_h - RADIUS + 0.5 * G * left * left) / left
    local h = t < down and d.h - 0.5 * G * t * t or RADIUS + up * (t - down) - 0.5 * G * (t - down) ^ 2
    local x, y, z = world(d.u + (d.to_u - d.u) * share, d.w + (d.to_w - d.w) * share, h)
    if t >= down and not d.sounded then
        d.sounded = true
        sound("bounce", x, y, z, 0.5)
    end
    put_ball(x, y, z)
end

function cup.counts(n)
    cup.run = n
    if n > record.best then
        record.best, cup.better = n, true
    end
    board()
end

-- The ball is dead. A ball that nobody got back was a good one, too.
function cup.dead(who, why)
    if who == "you" and shot.by == you then
        cup.counts(cup.run + 1)
    end
    view.flash = { who == "you" and "WINNER" or cup.run > 0 and why:gsub("[!.]", ""):upper() or "MISSED", clock + 1.4 }
    if cup.better and cup.run >= 5 then
        view.flash = { "NEW BEST", clock + 2.0 }
    end
    if cup.better then
        cup.better = nil
        save()
    end
    view.ring, her.plan, you.plan = nil, nil, nil
    go("point")
end

local function ai_serves(who)
    local far = other(who)
    local u = place(far)
    local hu, hw = place(who)
    local there = who.goal ~= nil and math.abs(hu - who.goal.u) + math.abs(hw - who.goal.w) < 0.9
    if who.swing ~= nil or clock - since < 1.8 or not there and clock - since < 7.0 then
        return
    end
    if u * far.side < 4.0 then
        if clock - (who.nagged or -99.0) > 8.0 then
            who.nagged = clock
            tip(who.name .. " is waiting for you in the ring.", 4)
        end
        return
    end
    if not far.ai and clock - since < 8.0 and waiting_far() > 2.0 then
        return -- on your way
    end
    serve_swing(who, function(x, y, z)
        local box, second = hw >= 0.0 and -1.0 or 1.0, score.second
        local miss = math.random(100) <= levels.FAULTS[rules.level][second and 2 or 1]
        book.serve(who, x, y, z, box, box * between(0.8, 1.9 + 0.5 * rules.level), (second and 0.0 or 0.25) + 0.13 * rules.level + 0.08 * levels.POWER[rules.level], miss)
    end)
end

-- You stand still: you look over the net and are ready, like everybody who plays. One step and it's over.
local function be_ready(moving, dt, side, deep)
    if you.swing ~= nil and you.swing.played and (not you.swing.up or not moving) then
        you.swing.leaves = moving -- nobody walks away in the middle of a stroke
        return
    elseif you.swing ~= nil and (not moving or you.swing.serve) then -- the button is pressed and the ball isn't here yet: the racket stays back. It used to sink down and go back again
        return
    elseif moving then
        if you.swing ~= nil then
            you.swing.leaves = moving
        end
        you.moved = clock
        local near, need = false, 0.0
        if you.swing == nil then
            near, need = book.near(side, deep)
        end
        if near then
            book.steps(you, side, deep, math.clamp(math.max(2.5, need * 1.15), 2.5, 3.0) * math.min(math.sqrt(side * side + deep * deep), 1.0), dt)
            return
        end
        relax(you)
        return
    end
    if state == "yours" and you.swing == nil then -- who serves stands upright
        relax(you)
        return
    end
    if you.base ~= nil and string.sub(you.base.kind, 1, 3) == "go_" then -- the steps end in the ready position, at once
        book.waits(you, 0.16)
        return
    end
    if clock - (you.moved or 0.0) < 0.12 then
        return
    end
    turn_to(you, facing(you.side), dt * 0.6)
    if not you.stance then
        you.stance = true
        book.waits(you, 0.25)
    end
end

-- Is there a long way to the ring? Then you run. The last steps are slower, or you'd run past it.
local function far_away()
    if state ~= "rally" or shot == nil or shot.by ~= her or shot.spot == nil then
        return false
    end
    local u, w = place(you)
    return (shot.spot.u - u) ^ 2 + (shot.spot.w - w) ^ 2 > 1.3 ^ 2
end

-- A ball that is close: small steps. A far one: you run. The last steps of a run are small ones again.
function book.near(side, deep)
    if state ~= "hers" and state ~= "rally" or not exists(you.ped) then
        return false
    end
    local file = moves ~= nil and moves.step ~= nil and moves.step("go_f", not (you.body ~= nil and you.body.man)) or nil
    if file == nil or vise.anim.has_dict_loaded(file) ~= true then
        return false
    end
    local u, w = place(you)
    if math.abs(w) > 7.5 or math.abs(u) > 16.0 or math.abs(u) < 1.2 then -- who knows what stands there: the game's own steps don't walk into it
        return false
    end
    if state == "rally" and shot ~= nil and shot.by == her and shot.spot ~= nil then
        local du, dw = shot.spot.u - u, shot.spot.w - w
        local far = math.sqrt(du * du + dw * dw)
        local need = far / math.max((shot.spot.t or clock + 1.0) - clock - 0.35, 0.1)
        local runs = far > (you.runs and 1.3 or 2.3) or far > 0.9 and need > 2.9
        you.runs = runs
        return not runs, need
    end
    you.runs = false
    return true, 0.0
end

local function pressed_swing() -- which shot, or nil
    local kind = nil
    for _, one in ipairs({ { "top", SWING_KEYS, SWING_PAD }, { "slice", SLICE_KEYS, SLICE_PAD }, { "lob", LOB_KEYS, LOB_PAD } }) do
        for _, key in ipairs(one[2]) do
            local ok, hit = pcall(vise.input.just_pressed, key)
            kind = kind or ok and hit == true and one[1] or nil
        end
        for _, button in ipairs(one[3]) do
            local ok, hit = pcall(vise.input.pad_just_pressed, button)
            kind = kind or ok and hit == true and one[1] or nil
        end
    end
    return kind
end

local function play(dt)
    for _, who in ipairs({ her, you }) do
        if who.ai and who.ped ~= nil and (not exists(who.ped) or call("ENTITY::IS_ENTITY_DEAD", "h->b", who.ped) == true) then
            tip(who.name .. " doesn't want to play anymore.", 5)
            stop("the other player is gone")
            return
        end
    end
    if not you.ai and you.ped ~= me or her.guest ~= nil and select(3, guest.who()) ~= guest.mine then -- every tick, so that no result goes to somebody else
        stop("you're somebody else now")
        return
    end
    if clock >= next_beat then
        next_beat = clock + 1.0
        if type(vise.events) == "table" then
            pcall(vise.events.emit, "leonida.rest", { seconds = 3.0 }) -- my other mods are quiet meanwhile
        end
        local fine, why = able()
        if not fine then
            stop(why)
            return
        end
        local u, w = you.w or 0.0, 0.0
        if you.ped ~= nil then
            u, w = place(you)
        end
        if math.abs(u) > 32.0 or math.abs(w) > 25.0 then
            if score.over == nil then
                tip("You walked off, so the match is over.", 5)
            end
            stop("you walked away")
            return
        end
        if state ~= "loads" and you.swing == nil and not armed(you.ped) then
            arm(you.ped)
        end
    end
    for _, control in ipairs(you.ai and {} or BLOCKED) do
        call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
    end
    if tv.list ~= nil and not you.ai then
        for _, control in ipairs(tv.WALK) do
            call("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, control, false)
        end
    elseif not you.ai and state ~= "loads" and state ~= "over" then
        local side, deep = wish()
        local moving = side ~= 0.0 or deep ~= 0.0
        be_ready(moving, dt, side, deep)
        if moving and you.swing == nil and far_away() then
            call("PAD::SET_CONTROL_VALUE_NEXT_FRAME", "i32,u32,f32->b", 0, SPRINT, 1.0) -- nobody walks to a ball
        end
    end
    book.hops(you, her)
    book.hops(her, you)
    local hit = pressed_swing() -- always read, so that an old press can't count later
    if state == "loads" then
        if load_all() and (crew.share() > 0.85 or clock - since > 6.0) then
            say(rules.mode == 3 and "Practice with " .. her.name .. ". " .. KEY .. " ends it." or (rules.mode == 2 and "Leonida Open, " .. cup.ROUNDS[cup.data.round]:lower() .. ". " or "") .. "You play " .. her.name .. ". " .. (rules.sets > 1 and "Best of " .. rules.sets .. " sets, " or "First to ") .. rules.games .. (rules.games == 1 and " game" or " games")
                .. (rules.sets > 1 and " each. " or ". ") .. KEY .. " stops the match.", 5.0)
            board() -- it also finds out who you are
            local bet = lobby.money.starts(rules, (net.ours or crew.present() < 5) and her.name or nil)
            if bet ~= nil then
                tip(bet, 6)
            end
            if her.guest ~= nil then
                voice.say(you, "invite", 0.4)
                voice.say(her, "accept", 1.6)
            end
            go(PRACTICE and shown < #SHOWS and "practice" or "pause")
        elseif clock - since > 20.0 then
            log(string.format("it doesn't load: ball %s, net %s, player %s, rackets %s %s", tostring(ball.handle ~= nil), tostring(net.handle ~= nil), tostring(her.ped ~= nil),
                tostring(you.ped ~= nil and armed(you.ped)), tostring(her.ped ~= nil and armed(her.ped))))
            tip("Something didn't load. Try again somewhere else.", 5)
            stop("it doesn't load")
        end
        return
    end
    if hit and not you.ai and tv.list == nil then
        you_swing(hit)
    end
    if state == "practice" then
        show_moves()
    elseif state == "pause" and clock - since > 1.5 then
        next_point()
    elseif state == "hers" then
        book.expects(her, dt)
        if rules.mode == 3 then
            cup.feed()
        else
            ai_serves(her)
        end
        for _, who in ipairs({ her, you }) do
            if who.ai and who.swing == nil then
                stance(who)
            end
        end
    elseif state == "yours" then
        book.expects(her, dt)
        if you.ai then
            ai_serves(you)
        end
    elseif state == "rally" and shot ~= nil then
        ai_turn(her, dt)
        if you.ai and shot ~= nil then
            ai_turn(you, dt)
        end
    elseif state == "fault" and clock - since > 1.5 and you.swing == nil and her.swing == nil then
        to_serve()
    elseif state == "point" and tv.list == nil and clock - since > (rules.mode == 3 and 0.9 or tv.next ~= nil and 1.2 or 2.8) and you.swing == nil and her.swing == nil then
        if tv.next ~= nil then
            tv.start()
        else
            next_point()
        end
    elseif state == "over" and rules.mode == 2 and view.draw == nil and (clock - since > 9.0 or hit and clock - since > 2.0) then -- after the numbers, the draw
        view.stats, view.draw, since = nil, true, clock
    elseif state == "over" and (clock - since > (view.stats ~= nil and 13.0 or view.draw and 9.0 or 7.0) or hit and clock - since > 2.0) then
        stop("it's over")
        return
    end
    work_swing(you, dt)
    work_swing(her, dt)
    book.prepare(you, dt)
    book.prepare(her, dt)
    book.limbs(you, dt)
    book.limbs(her, dt)
    cup.falls()
    if shot ~= nil then
        judge()
        show_ball()
    end
    if tv.list ~= nil then
        tv.work(hit ~= nil and not you.ai)
    end
    if tv.list == nil then -- in the same moment as the last shot ends, or everybody would be seen jumping to their places
        work_camera(dt)
        update_view()
    end
    note()
end

-- Are you at a court? Once a net is found, it only asks how far away it is.
local function hint()
    local x, y, z = at(me)
    local near = lobby.near
    if x == nil then
        return
    end
    if near ~= nil then
        next_look = clock + 0.4
        local dx, dy = x - near.x, y - near.y
        local far = dx * dx + dy * dy
        if far > 45.0 ^ 2 then
            lobby.near = nil
        elseif clock >= next_hint and far < 25.0 ^ 2 and gate.id == nil and able() then
            next_hint = clock + 600.0
            tip((START and marks.ready() and (lobby.pad and "Step into the yellow circle" or "Step into the yellow circle, or press " .. KEY .. ",") or "Press " .. KEY) .. " to play tennis.", 6)
        end
        return
    end
    next_look = clock + 3.0
    local rays, reach = 8, 16.0
    for _, one in ipairs(places.LIST) do
        if (one[2] - x) ^ 2 + (one[3] - y) ^ 2 < 90.0 ^ 2 then
            next_look, rays, reach = clock + 1.0, 14, 32.0 -- here is one, so look better
        end
    end
    if exists(call("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)) then
        return
    end
    local found = find_net(reach, rays, clock)
    if found ~= nil then
        local nx, ny, _, along_x, along_y = net_place(found)
        if nx ~= nil then
            lobby.near = { x = nx, y = ny, ax = -along_y, ay = along_x }
        end
    end
end

local ok_old, old = pcall(vise.storage.get, "tennis_anyone_record")
if ok_old and type(old) == "table" then
    record.won, record.lost = tonumber(old.won) or 0, tonumber(old.lost) or 0
    record.titles, record.best = tonumber(old.titles) or 0, tonumber(old.best) or 0
end

cup.load()

vise.on_tick(function(dt)
    lobby.words.tick(dt)
    local timed, now = pcall(call, "MISC::GET_GAME_TIMER", "->i32") -- in slow motion the animations are slow, so the ball and everything else has to be, too
    if timed and type(now) == "number" then
        local went = book.timer ~= nil and (now - book.timer) / 1000.0 or dt
        if math.abs(went - dt) > 0.003 and went >= 0.0 and went < dt then
            dt = went
        end
        book.timer = now
    end
    clock = clock + dt
    local dims = state == "dims" or state == "loads" or state == "enters" or state == "leaves" or gate.black == true
    lobby.dark = math.clamp(lobby.dark + (dims and 2.5 or -1.4) * dt, 0.0, 1.0) -- it always gets light again
    local ok, trouble = pcall(function()
        local pressed_ok, pressed = pcall(vise.input.just_pressed, KEY)
        if pressed_ok and pressed == true then
            if state == "off" then
                if gate.dry(KEY) then
                    lobby.open()
                end
            elseif state == "waits" then
                gate.skip = true -- enough of it
            elseif state == "lobby" then
                stop("you closed the screen")
            elseif state ~= "leaves" and state ~= "enters" then
                local told = score ~= nil and score.result ~= nil -- then there is already something to read
                stop("you pressed " .. KEY)
                if not told then
                    tip(rules.mode == 3 and "Your best rally: " .. record.best .. "." or "Match over. Press " .. KEY .. " to play again.", 4)
                end
            end
        end
        if DEMO and state == "off" and swings == 0 and clock > 3.0 and clock - since > 5.0 then
            if find_court() then
                begin()
            end
            since = clock
        elseif DEMO and state ~= "off" and swings >= 30 then
            stop("DONE")
        end
        -- C: a press switches the camera. Held between two points, like the button for a lob, it shows the controls, and everybody waits
        local match = state ~= "off" and state ~= "waits" and not DEMO
        local free = match and lobby.dark <= 0.0 and you ~= nil and you.swing == nil and her.swing == nil and ("pause point fault yours hers"):find(state, 1, true) ~= nil
        local shown, short = lobby.help.hold(match and key_down("C"), match and LOB_PAD[1], free, dt)
        if short then
            eye.on = not eye.on
        elseif shown then
            since = math.max(since + dt, clock - 0.8) -- nobody serves before 0.9
        end
        me = call("PLAYER::PLAYER_PED_ID", "->h")
        lobby.touch()
        lobby.swaps()
        local paid = lobby.money.tick(dt, me)
        if paid ~= nil then
            tip(paid, 5)
        end
        if state == "lobby" or state == "dims" then
            view.ring = nil
        elseif state == "enters" or state == "leaves" then
            gate.travel()
        elseif state == "waits" then
            gate.wait(dt)
        elseif state ~= "off" then
            play(dt)
        else
            if clock >= next_look then
                hint()
            end
            if exists(me) and gate.work() and gate.dry() then
                gate.hide()
                if gate.door then
                    gate.moved = nil
                    go("enters")
                else
                    lobby.open()
                end
            end
        end
        lobby.work(dt)
        voice.work()
        guest.work()
        wear.work()
        gate.sweep()
        strays.work(dt, state == "off" or state == "lobby")
        places.work()
        crew.work(dt)
        marks.work()
        lamps.work(dt)
        gate.sun()
    end)
    if not ok then
        errors = errors + 1
        if errors < 12 then
            log("error: " .. tostring(trouble))
        end
        if errors % 8 == 0 and state ~= "off" then
            go("off")
            pcall(clean_up)
            pcall(gate.wake)
        end
    end
end)

if type(vise.ui) == "table" and type(vise.ui.on_hud) == "function" then
    vise.ui.on_hud(function()
        if view.board ~= nil or view.ring ~= nil or lobby.dark > 0.0 then
            pcall(draw)
        end
    end)
end

vise.on_unload(function(reason)
    if reason ~= "shutdown" then
        if state ~= "off" then
            state = "off"
            pcall(lobby.close)
            pcall(clean_up)
        end
        pcall(gate.hide)
        pcall(gate.wake)
        pcall(gate.weather)
        pcall(marks.drop, "ring")
        pcall(guest.gone)
        pcall(guest.release)
        wear.leave = clock
        pcall(wear.back, true)
        pcall(wear.let_go)
        pcall(gate.puddles, false)
        for _, one in ipairs(wear.bin) do
            pcall(call, "MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", one.id)
        end
        wear.bin = {}
        for _, one in ipairs(places.LIST) do
            pcall(places.unmark, one)
        end
        pcall(crew.leave, false)
    end
end)

log("0.1.1 loaded. Step into the yellow circle at a tennis court, or press " .. KEY .. " anywhere with 25 flat metres in front of you.")
