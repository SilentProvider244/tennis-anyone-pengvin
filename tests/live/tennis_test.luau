-- Plays Tennis, Anyone? by itself in the real game, for a test run. It is only in the test copy of the mod, never in a release.
-- It presses the mod's own keys: T, the serve, the strokes and W A S D. They exist only inside this script; nothing is sent to the game or the desktop.
-- Who wins a point, the score and the money are left to the mod. Every line begins with [TEST].
local T = {}
local SHORT = false -- true in the short test: one match, for pictures of the strokes
local LIMIT = SHORT and 166.0 or 372.0 -- seconds from the first moment at the court, then it ends by itself
local real = vise
local tap, held = {}, {}
local H = nil -- the inside of the script
local now, step, since, begun = 0.0, "waits", 0.0, nil
-- One short match, then the final until it is won, and with the time that is left a longer match in which the other one serves, too.
local nth, finals, title, game = 0, 0, false, {}
local ok_n, bad_n, seen = 0, 0, {}
local shots, tries, last_state = 0, 0, nil

local zero, bones = nil, { yes = 0, no = 0 }
-- The log has no times. t counts from the clock of the scene, so it is the number in the name of a picture.
local function log(text) real.log(("[TEST] " .. text .. (zero ~= nil and string.format("  (t=%.1f)", now - zero) or "")):sub(1, 250)) end
local function good(text) ok_n += 1 log("OK " .. text) end
local function bad(text) bad_n += 1 log("FEHLER " .. text) end
local function go(what) step, since = what, now end
local function late(seconds) return now - since > seconds end
-- The scene sets the clock to 12:07 when its teleport is done. Until then it puts the player back again and again.
local function called()
	local ok, h = pcall(real.native.call, "CLOCK::GET_CLOCK_HOURS", "->i32")
	local ok2, m = pcall(real.native.call, "CLOCK::GET_CLOCK_MINUTES", "->i32")
	return ok and ok2 and h == 12 and type(m) == "number" and m >= 7 and m < 20, tostring(h) .. ":" .. tostring(m)
end
local function purse()
	local ok, v = pcall(real.native.call, "VISE::_ADD_CASH", "u32,i64->i64", 0x96F2DE61, 0)
	return ok and type(v) == "number" and v or -1
end

-- The script sees this instead of VISE: the same, with the keys of this test in it, and it tells which tips appear.
function T.wrap()
	local input = setmetatable({
		just_pressed = function(k) return tap[k] == true or real.input.just_pressed(k) end,
		is_down = function(k) return held[k] == true or real.input.is_down(k) end,
	}, { __index = real.input })
	local ui = setmetatable({
		notice = function(kind, title, text, ...)
			log("Hinweis: " .. tostring(text))
			seen[#seen + 1] = tostring(text)
			return real.gameui.notice(kind, title, text, ...)
		end,
	}, { __index = function(_, k) return real.gameui[k] end })
	return setmetatable({ input = input, on_tick = function(f)
		return real.on_tick(function(dt)
			local ok, why = pcall(T.before, dt)
			if not ok and not T.broken then T.broken = true bad("Testskript: " .. tostring(why)) go("ends") end
			f(dt)
			tap = {}
		end)
	end }, { __index = function(_, k)
		if k == "gameui" and type(real.gameui) == "table" then return ui end
		return real[k]
	end })
end

-- lib/tennis_swings.luau sees this: does the game take the arms and the racket hand?
function T.bones()
	local native = setmetatable({ call = function(name, ...)
		if name ~= "VISE::_PED_BONE_SET_ROTATION" then return real.native.call(name, ...) end
		local ok, took = pcall(real.native.call, name, ...)
		if ok and took == true then bones.yes += 1 else bones.no += 1 if bones.why == nil then bones.why = tostring(took) end end
		if not ok then error(took, 0) end
		return took
	end }, { __index = real.native })
	return setmetatable({ native = native }, { __index = function(_, k) if k == "native" then return native end return real[k] end })
end

function T.hook(inside) H = inside end

local function row(menu, id, want)
	local r = menu:get(id)
	if r == nil then return end
	menu:set_value(id, math.min(want, #r.options))
end

-- Quarter-final and semi-final are skipped: the draw says that you have won them.
local function final()
	local cup = H.cup
	cup.new()
	local d, list = cup.data, { 1, 2, 3, 4, 5, 6, 7, 8 }
	for round = 1, 2 do
		local winners = {}
		for i = 1, #list, 2 do
			local a, b = list[i], list[i + 1]
			local other = d.names[a] == "Jason" or d.names[a] == "Lucia"
			winners[#winners + 1] = (d.names[b] == "you" or other) and b or a
		end
		d.r[round], list = winners, winners
	end
	d.round = 3
	cup.save()
	log("Abkürzung: Viertelfinale und Halbfinale übersprungen, es beginnt mit dem Finale")
end

local function hold(key, on) held[key] = on or nil end
local function walk(u, w, tu, tw, near)
	local du, dw = tu - u, tw - w
	hold("W", du > near) hold("S", du < -near) hold("D", dw > near) hold("A", dw < -near)
end
local function stand() held = {} end

-- One tick of playing.
local function play()
	local s, you, clock = H.state(), H.you(), H.clock()
	if you == nil or you.ped == nil or s == "over" then stand() return end
	local u, w = H.place(you)
	if s == "yours" then
		if you.swing ~= nil then
			stand()
			if you.swing.serve and you.swing.hit_at - clock < 0.1 and you.swing.hit_at > clock and not game.tossed then
				game.tossed = true
				tap[1] = true
				log("Schlag: Aufschlag")
			end
		elseif you.wait ~= nil and (math.abs(u - you.wait.u) > 0.35 or math.abs(w - you.wait.w) > 0.35) and clock - H.since() < 12.0 then
			walk(u, w, you.wait.u, you.wait.w, 0.2)
		else
			stand()
			if clock - H.since() > 1.6 and clock - (game.served or -9.0) > 1.5 then
				game.served, game.tossed = clock, false
				tap[1] = true
			end
		end
	elseif s == "hers" and you.wait ~= nil then
		walk(u, w, you.wait.u, you.wait.w, 0.3)
	elseif s == "rally" and H.shot() ~= nil then
		local shot = H.shot()
		if shot.by == you then
			walk(u, w, -12.2, 0.0, 0.5)
		elseif shot.spot == nil or you.swing ~= nil then
			stand()
		else
			walk(u, w, shot.spot.u, shot.spot.w, 0.15)
			if game.hit ~= shot then
				local spot = H.moment(you, clock + 0.12, clock + 0.85)
				if spot ~= nil and spot.far <= 2.1 and spot.t - clock <= 0.38 then
					game.hit = shot
					shots += 1
					stand()
					tap[1] = true
					log(string.format("Schlag: Ball in %.2f s, %.1f m weg", spot.t - clock, spot.far))
				end
			end
		end
	else
		stand()
	end
end

local function opens()
	nth += 1
	if SHORT then game = { what = "Match bis 2 Spiele", mode = 1, games = 2 }
	elseif nth == 1 then game = { what = "Einzelmatch", mode = 1, games = 1 }
	elseif not title and finals < 3 then
		finals += 1
		game = { what = "Finale", mode = 2, games = 1 }
	else game = { what = "Match bis 2 Spiele", mode = 1, games = 2 } end
	seen, tries = {}, 0
	if game.mode == 2 then final() end
	go("opens")
end

local function ends(why)
	stand()
	local all = bones.yes + bones.no
	log(string.format("Arm- und Schlägerhaltung: %d von %d angenommen%s", bones.yes, all, bones.why and ", sonst: " .. bones.why or ""))
	if SHORT then if all > 0 and bones.no == 0 then good("Haltungen wirken") else bad("Haltungen wirken nicht") end end
	log(string.format("FERTIG: %s. %d OK, %d FEHLER, %d Schläge, %.0f s, %d $ in der Tasche", why, ok_n, bad_n, shots, now - (begun or now), purse()))
	go("done")
end

function T.before(dt)
	now += dt
	if H == nil or step == "done" then return end
	local state = H.state()
	if state ~= last_state then last_state = state end
	if begun ~= nil and now - begun > LIMIT and step ~= "ends" and step ~= "stops" then
		stand()
		if step == "plays" and game.won == nil then
			log("Zeit um, Abbruch mit der Taste T mitten im Match")
			tap.T = true
			go("stops")
		else
			go("ends")
		end
	end
	if step == "waits" then
		local x, y = H.at()
		if x ~= nil and (x - H.X) ^ 2 + (y - H.Y) ^ 2 < 70.0 ^ 2 then
			T.there = (T.there or 0.0) + dt
			local on, clock = called()
			if on and T.on == nil then
				T.on, zero = T.there, now
				log("Spieluhr " .. clock .. ", die Szene ist fertig mit dem Versetzen")
			elseif T.there > 150.0 and T.on == nil then
				T.on, zero = T.there, now
				log("Spieluhr zeigt " .. clock .. " statt 12:07, Start trotzdem nach 150 s")
			end
			if T.on ~= nil and T.there > T.on + 2.0 then
				begun = now
				log(string.format("Am Platz bei %.1f, %.1f, %d $ in der Tasche", x, y, purse()))
				if purse() >= 0 and purse() < 1000 then
					pcall(real.native.call, "VISE::_ADD_CASH", "u32,i64->i64", 0x96F2DE61, 5000)
					log("Vorbereitung: 5000 $ dazu, jetzt " .. purse())
				end
				opens()
			end
		else
			T.there, T.on = 0.0, nil
		end
	elseif step == "opens" then
		if state == "lobby" and H.lobby.menu ~= nil then
			good("Startbildschirm offen")
			local menu = H.lobby.menu
			for id, v in { mode = game.mode, other = 1, sets = 1, games = game.games, level = 1, hour = 1, crowd = 3, view = 2 } do row(menu, id, v) end
			local bet = menu:get("bet")
			if bet == nil or #bet.options < 2 then bad("keine Wette wählbar") else row(menu, "bet", 4) end
			go("chooses")
		elseif state == "off" and now - (game.asked or -9.0) > 4.0 then
			tries += 1
			if tries > 6 then bad("Startbildschirm öffnet sich nicht") go("ends") return end
			game.asked = now
			tap.T = true
			log("Taste T, Versuch " .. tries)
		elseif late(60.0) then
			bad("Startbildschirm nach 60 s nicht da, Zustand " .. state)
			go("ends")
		end
	elseif step == "chooses" then
		if late(3.0) then
			local menu = H.lobby.menu
			if menu == nil then bad("Startbildschirm ging wieder zu") go("ends") return end
			log("Zeile unten: " .. tostring(menu.footer))
			local stake = (menu:value("bet")):gsub("%D", "")
			game.stake, game.before = tonumber(stake) or 0, purse()
			menu:get("mode")
			menu.rows[1].on_select(menu, menu.rows[1])
			log(string.format("%s: Spielen gedrückt, Einsatz %d $, vorher %d $", game.what, game.stake, game.before))
			go("loads")
		end
	elseif step == "loads" then
		if state == "yours" or state == "hers" then
			good(game.what .. " gestartet")
			if purse() == game.before then good("Einsatz bleibt bis zum letzten Ball in der Tasche") else bad("Geld schon vor dem Match verändert: " .. purse()) end
			go("plays")
		elseif state == "off" or late(40.0) then
			bad("Match startet nicht, Zustand " .. state)
			go("ends")
		end
	elseif step == "plays" then
		play()
		local score = H.score()
		if score ~= nil and score.over ~= nil and game.won == nil then
			game.won = score.over == "you"
			game.level = H.rules.level
			local wins = math.max(math.floor(game.stake * H.money.WINS[game.level] * game.games / 3 / 10 + 0.5) * 10, 10)
			local want = game.before + (game.stake == 0 and 0 or game.won and wins or -game.stake)
			game.paid = want
			local text = string.format("%s %s, Wette %d $: %d $ vorher, %d $ jetzt", game.what, game.won and "gewonnen" or "verloren", game.stake, game.before, purse())
			if purse() == want then good(text) else bad(text .. ", erwartet " .. want) end
		end
		if state == "over" then
			good(string.format("%s zu Ende gespielt, %d : %d Spiele", game.what, score.games_you, score.games_her))
			if game.mode == 2 and game.won then
				local prize = math.floor(10000 * H.money.SHARES[game.level] / 3 / 10 + 0.5) * 10
				title = true
				if purse() == game.paid + prize then good("Turniersieg, Preisgeld " .. prize .. " $, jetzt " .. purse() .. " $") else bad("Preisgeld: erwartet " .. (game.paid + prize) .. " $, es sind " .. purse()) end
			elseif purse() ~= game.paid then
				bad("Geld nach dem Match: erwartet " .. game.paid .. " $, es sind " .. purse())
			end
			log("Endanzeige steht jetzt etwa 13 Sekunden")
			go("over")
		elseif state == "off" or state == "leaves" then
			bad("Match endete vorzeitig")
			go("ends")
		elseif now - (game.told or -99.0) > 15.0 then
			game.told = now
			log(string.format("Stand %s:%s, Zustand %s, %d Schläge", tostring(score.you), tostring(score.her), state, shots))
		end
	elseif step == "stops" then
		if late(2.0) then
			if state ~= "off" and state ~= "leaves" then bad("Abbruch mit T geht nicht, Zustand " .. state)
			elseif purse() == game.before then good("Abbruch mit T kostet nichts, " .. purse() .. " $")
			else bad("Abbruch: vorher " .. game.before .. " $, jetzt " .. purse()) end
			go("ends")
		end
	elseif step == "over" then
		if state == "off" then
			if game.games == 2 then ends("alles gespielt")
			elseif now - begun > LIMIT - 60.0 then ends("keine Zeit für ein weiteres Match")
			elseif late(16.0) then opens() end
		elseif late(45.0) then
			bad("die Endanzeige geht nicht weg, Zustand " .. state)
			go("ends")
		end
	elseif step == "ends" then
		if state ~= "off" and state ~= "leaves" then H.stop("the test is over") end
		ends("Testende")
	end
end

return T
