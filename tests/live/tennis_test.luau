-- Plays Tennis, Anyone? by itself in the real game, for a test run. It is only in the test copy of the mod, never in a release.
-- It presses the mod's own keys: T, the serve, the strokes and W A S D. They exist only inside this script; nothing is sent to the game or the desktop.
-- Who wins a point, the score and the money are left to the mod. Every line begins with [TEST].
local T = {}
local MODE = "lang" -- build.py puts it in: lang, kurz (pictures of the strokes), mittel, schwer, lucia (how good is the other player?), stadion (people in the stands), turnier (all three rounds), verlust (a lost bet), kraft (the player of mensch, first on medium, then on hard, in one match, and it ends when there are enough points), mensch, menschs (mittel and schwer, but this player is no machine: sees the ball late, stands a little wrong, is often too early or too late, and sometimes misses), fps (what do the people cost?), hilfe (the overview of the controls: in the match screen, and in a match, and then some points on very easy), sofort (T right after the match point: a round won, and the next one lost)
local SHORT, RIVAL = MODE == "kurz", MODE == "mittel" or MODE == "schwer" or MODE == "lucia" or MODE == "stadion" or MODE == "mensch" or MODE == "menschs" or MODE == "kraft"
local QUICK, ENOUGH = MODE == "kraft" or MODE == "sofort" or MODE == "lucia" or MODE == "hilfe", { [2] = { 8, 10 }, [3] = { 5, 7 } } -- serves and points; no pictures between the points; so much of each level is enough
local HUMAN, HARD = MODE == "mensch" or MODE == "menschs" or MODE == "kraft" or MODE == "hilfe", MODE == "schwer" or MODE == "menschs"
local STADIUM = MODE == "stadion" or MODE == "fps"
local LIMIT = MODE == "kraft" and 235.0 or MODE == "lucia" and 120.0 or MODE == "hilfe" and 135.0 or MODE == "lang" and 372.0 or SHORT and 166.0 or 205.0 -- seconds from the first moment at the court, then it ends by itself
-- The player who is no machine. wait: seconds until the legs move, from and to. off: metres beside the best place. press, spread: seconds before the ball. blind: of 100 balls, a swing at nothing.
-- After a match that was played by hand on medium on 1 January 2027: 2 of 12 points, a third of the balls out of reach by 0.2 to 1.4 metres, the button pressed 0.40 seconds before the ball, now and then 0.12 or 0.81.
local LIKE = { wait = { 0.7, 1.0 }, off = 1.0, press = 0.40, spread = 0.45, blind = 3 }
local real = vise
local tap, held = {}, {}
local H = nil -- the inside of the script
local now, step, since, begun = 0.0, "waits", 0.0, nil
-- One short match, then the final until it is won, and with the time that is left a longer match in which the other one serves, too.
local nth, finals, title, game = 0, 0, false, {}
local stat = { serves = 0, back = 0, hits = 0, rallies = 0, longest = 0, mine = 0, hers = 0 } -- what the other player can do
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

-- Counts every ball: does a serve come back, and how long are the rallies?
local function count()
	local shot, clock = H.shot(), H.clock()
	-- To see enough serves in five minutes, this player serves in every game. Nothing else about the match is different.
	if (MODE == "mittel" or MODE == "schwer" or MODE == "lucia") and H.state() == "point" and H.score().over == nil then H.score().server = "you" end
	if game.lose and H.state() == "point" and H.score().over == nil then H.score().server = "her" end -- and who has to lose never hits her serve
	if MODE == "kraft" and H.state() == "point" and H.score().over == nil then -- three of four serves are yours, and nobody wins the match before there is enough to count
		H.score().server = stat.rallies % 4 == 3 and "her" or "you"
		H.score().games_you, H.score().games_her = 0, 0
	end
	if shot ~= nil and shot ~= stat.last then
		stat.last = shot
		if shot.box ~= nil then
			stat.open = shot.by == H.you() and not H.out(shot.flight, shot.box)
			if stat.open then stat.serves += 1 end
		elseif stat.open then
			stat.open = false
			if shot.by ~= H.you() then stat.back += 1 end
		end
		stat.now = shot.count
	end
	if H.state() == "yours" or H.state() == "hers" then stat.server = H.state() end
	local score = H.score()
	local mine, hers = (score.stats.you.points or 0), (score.stats.her.points or 0)
	if mine + hers > stat.mine + stat.hers then
		local part = (stat.server or "?") .. (mine > stat.mine and "+" or "-")
		stat[part] = (stat[part] or 0) + 1
		stat.mine, stat.hers, stat.open = mine, hers, false
		stat.rallies, stat.hits, stat.longest = stat.rallies + 1, stat.hits + (stat.now or 0), math.max(stat.longest, stat.now or 0)
	end
end
-- How fast does she really run to a ball? Metres from where she stood, every 0.15 seconds, and how far the place is that she wants.
local function runs()
	local her, shot, clock = H.her(), H.shot(), H.clock()
	if her == nil or her.ped == nil then return end
	local t = stat.run
	if shot ~= nil and shot.by == H.you() and H.state() == "rally" and (t == nil or t.shot ~= shot) then
		local u, w = H.place(her)
		t = { shot = shot, at = clock, u = u, w = w, next = clock + 0.15, out = {} }
		stat.run = t
	end
	if t == nil or t.told then return end
	if shot == t.shot and t.way == nil and her.plan ~= nil and her.plan.u ~= nil then
		t.way, t.time = math.sqrt((her.plan.u - t.u) ^ 2 + (her.plan.w - t.w) ^ 2), her.plan.t - t.at
	end
	if her.goal ~= nil and her.goal.off ~= nil then t.off = her.goal.off.name .. string.format(" x%.1f", her.goal.off.rate) end
	if her.goal ~= nil and her.goal.steps ~= nil then t.steps = true end
	if clock >= t.next and #t.out < 9 then
		t.next += 0.15
		local u, w = H.place(her)
		t.out[#t.out + 1] = string.format("%.1f", math.sqrt((u - t.u) ^ 2 + (w - t.w) ^ 2)) .. (her.swing ~= nil and "!" or "")
	end
	if #t.out >= 9 or shot ~= t.shot then
		t.told = true
		if t.way ~= nil and (stat.told or 0) < 40 then
			stat.told = (stat.told or 0) + 1
			log(string.format("Lauf%s: will %.1f m in %.2f s, alle 0,15 s: %s m. %s%s", t.shot.box ~= nil and " nach Aufschlag" or "", t.way, t.time, table.concat(t.out, " "), t.off or "ohne Startanimation", t.steps and ", kleine Schritte" or ""))
		end
	end
end
local function sums()
	if stat.rallies == 0 then return end
	if MODE == "kraft" and stat.level == nil then stat.level = H.rules.level == 3 and " auf Schwer" or " auf Mittel" end
	log(string.format("Gegnerin%s: %d von %d guten Aufschlägen erreicht, Ballwechsel im Schnitt %.1f, längster %d Schläge, Punkte %d : %d, bei deinem Aufschlag %d : %d", stat.level or "", stat.back, stat.serves, stat.hits / stat.rallies, stat.longest, stat.mine, stat.hers, stat["yours+"] or 0, stat["yours-"] or 0))
	if RIVAL and stat.serves >= 4 then
		if stat.back / stat.serves >= 0.7 then good("sie erreicht die meisten Aufschläge") else bad("sie erreicht zu wenige Aufschläge") end
		if stat.hits / stat.rallies >= 4.0 then good("Ballwechsel lang genug") else bad("Ballwechsel zu kurz") end
	end
	if MODE == "stadion" then
		local n = H.guests()
		if n >= 10 then good(n .. " Zuschauer") else bad("nur " .. n .. " Zuschauer") end
	end
end

-- One tick of playing.
local function play()
	local s, you, clock = H.state(), H.you(), H.clock()
	if you == nil or you.ped == nil or s == "over" then stand() return end
	local u, w = H.place(you)
	if s == "yours" then
		if you.swing ~= nil then
			stand()
			if RIVAL and game.aim ~= nil then hold(game.aim, true) end -- wide, to the middle, or just in
			if you.swing.serve and you.swing.hit_at - clock < 0.1 and you.swing.hit_at > clock and not game.tossed then
				game.tossed = true
				tap[1] = true
				log("Schlag: Aufschlag")
			end
		elseif you.wait ~= nil and (math.abs(u - you.wait.u) > 0.35 or math.abs(w - you.wait.w) > 0.35) and clock - H.since() < 12.0 then
			walk(u, w, you.wait.u, you.wait.w, 0.2)
		else
			stand()
			if clock - H.since() > (QUICK and 1.2 or 1.6) and clock - (game.served or -9.0) > 1.5 then
				game.served, game.tossed, game.aim = clock, game.lose or RIVAL and math.random(3) == 1, ({ "A", "D", nil })[math.random(3)] -- a third of the serves is a safe one
				tap[1] = true
			end
		end
	elseif s == "hers" and you.wait ~= nil then
		walk(u, w, you.wait.u, you.wait.w, 0.3)
	elseif s == "rally" and H.shot() ~= nil then
		local shot = H.shot()
		if game.lose then
			stand()
		elseif shot.by == you then
			walk(u, w, -12.2, 0.0, 0.5)
		elseif shot.spot == nil or you.swing ~= nil then
			stand()
		else
			if HUMAN and game.late_for ~= shot then -- how well this one goes: 0.38 is the best moment to press
				game.late_for = shot
				local luck = math.random(100)
				local function bell() return (math.random() + math.random() + math.random()) * 2.0 / 3.0 - 1.0 end -- -1 to 1, mostly near 0
				game.press = luck <= LIKE.blind and 0.95 or math.clamp(LIKE.press + bell() * LIKE.spread, 0.1, 0.84)
				game.du, game.dw, game.sees = bell() * LIKE.off, bell() * LIKE.off, clock + LIKE.wait[1] + math.random() * (LIKE.wait[2] - LIKE.wait[1])
			end
			if HUMAN and clock < game.sees then stand() else walk(u, w, shot.spot.u + (game.du or 0.0), shot.spot.w + (game.dw or 0.0), 0.15) end
			if game.hit ~= shot then
				local spot = H.moment(you, clock + 0.12, clock + 0.85)
				if HUMAN and game.press > 0.9 then -- much too early: a swing at nothing
					local soon = H.moment(you, clock + 0.12, clock + 1.3)
					if soon ~= nil and soon.t - clock <= 1.1 then game.hit = shot tap[1] = true log("Schlag: viel zu früh") end
				elseif spot ~= nil and (HUMAN or spot.far <= 2.1) and spot.t - clock <= (game.press or 0.38) then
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
	if MODE == "fps" then
		local crowd = ({ 1, 2, 3, 1 })[nth]
		game = { what = "Messung " .. nth .. ", Publikum " .. ({ "leer", "wenige", "viele" })[crowd], mode = 1, games = 3, level = 2, crowd = crowd, idle = true }
	elseif RIVAL then game = { what = "Match gegen " .. (MODE == "lucia" and "Lucia" or "sie") .. ", " .. (HARD and "schwer" or "mittel"), mode = 1, games = 3, level = HARD and 3 or 2, other = MODE == "lucia" and 2 or 1 }
	elseif MODE == "verlust" then game = { what = "Match mit verlorener Wette", mode = 1, games = 1, level = 3, lose = true }
	elseif MODE == "sofort" then
		if nth == 1 then H.cup.data = nil end
		game = { what = nth == 1 and "Viertelfinale, Sieg" or "Halbfinale, Niederlage", mode = 2, games = 1, round = nth, lose = nth == 2, quits = true }
	elseif MODE == "turnier" then
		local d = H.cup.data
		local round = nth > 1 and d ~= nil and not d.done and d.round or 1
		if round == 1 then H.cup.data = nil end -- a new draw
		game = { what = ({ "Viertelfinale", "Halbfinale", "Finale" })[round], mode = 2, games = 1, round = round }
	elseif MODE == "hilfe" then game = { what = "Match auf Sehr leicht", mode = 1, games = 3, level = 0 }
	elseif SHORT then game = { what = "Match bis 2 Spiele", mode = 1, games = 2 }
	elseif nth == 1 then game = { what = "Einzelmatch", mode = 1, games = 1 }
	elseif not title and finals < 3 then
		finals += 1
		game = { what = "Finale", mode = 2, games = 1 }
	else game = { what = "Match bis 2 Spiele", mode = 1, games = 2 } end
	seen, tries = {}, 0
	if game.mode == 2 and MODE ~= "turnier" and MODE ~= "sofort" then final() end
	go("opens")
end

local function ends(why)
	stand()
	sums()
	local all = bones.yes + bones.no
	log(string.format("Arm- und Schlägerhaltung: %d von %d angenommen%s", bones.yes, all, bones.why and ", sonst: " .. bones.why or ""))
	if SHORT then if all > 0 and bones.no == 0 then good("Haltungen wirken") else bad("Haltungen wirken nicht") end end
	log(string.format((why == "Testende" and bad_n > 0 and "ABBRUCH" or "FERTIG") .. ": %s. %d OK, %d FEHLER, %d Schläge, %.0f s, %d $ in der Tasche", why, ok_n, bad_n, shots, now - (begun or now), purse()))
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
			for id, v in { mode = game.mode, other = game.other or 1, sets = 1, games = game.games, level = (game.level or 1) + 1, hour = 1, crowd = game.crowd or 2, view = 2 } do row(menu, id, v) end
			local bet = menu:get("bet")
			if bet == nil or #bet.options < 2 then bad("keine Wette wählbar") else row(menu, "bet", 4) end
			go(MODE == "hilfe" and "helps" or "chooses")
		elseif state == "off" and now - (game.asked or -9.0) > 4.0 then
			tries += 1
			if tries > 6 then bad("Startbildschirm öffnet sich nicht") go("ends") return end
			game.asked = now
			if STADIUM then H.enter() else tap.T = true end
			log((STADIUM and "Eingang ins Stadion" or "Taste T") .. ", Versuch " .. tries)
		elseif late(60.0) then
			bad("Startbildschirm nach 60 s nicht da, Zustand " .. state)
			go("ends")
		end
	elseif step == "helps" then -- with the menu's own ways: down, select, back
		local kit, help, menu = H.lobby.kit, H.lobby.help, H.lobby.menu
		local function button(name) kit.input.set_test(name ~= nil and { [name] = true } or {}) end
		local at = now - since
		local n = game.help or 0
		if menu == nil then kit.input.set_test(nil) bad("Startbildschirm ging zu") go("ends") return end
		if n == 0 and at > 1.0 then
			game.keep = tostring(menu:value("games")) .. "/" .. tostring(menu:value("level")) .. "/" .. tostring(menu:value("bet"))
			log("Zeile 2 heißt: " .. tostring(menu.rows[2].label) .. ", eingestellt " .. game.keep) kit.input.set_device("keyboard") button("down") game.help = 1
		elseif n == 1 and at > 1.2 then button() game.help = 2
		elseif n == 2 and at > 1.8 then button("accept") game.help = 3
		elseif n == 3 and at > 2.0 then
			button() game.help = 4
			if help.shown then good("Übersicht offen, Tastatur") else kit.input.set_test(nil) bad("Übersicht geht nicht auf") go("ends") end
		elseif n == 4 and at > 9.0 then kit.input.set_device("pad") log("jetzt als Controller") game.help = 5
		elseif n == 5 and at > 16.0 then button("back") game.help = 6
		elseif n == 6 and at > 16.2 then button() game.help = 7
		elseif n == 7 and at > 17.0 then
			kit.input.set_test(nil)
			local kept = tostring(menu:value("games")) .. "/" .. tostring(menu:value("level")) .. "/" .. tostring(menu:value("bet"))
			if not help.shown and menu.is_open and state == "lobby" and kept == game.keep then good("zurück im Menü, Einstellungen gleich: " .. kept) else bad("nach Zurück: offen " .. tostring(menu.is_open) .. ", Zustand " .. state .. ", " .. kept) end
			go("chooses")
		end
	elseif step == "plays" and MODE == "hilfe" and not game.helped then
		stand()
		local at = now - since
		if state ~= "yours" then bad("unerwarteter Zustand " .. state) go("ends")
		elseif at > 2.0 and at < 9.0 then held.C = true if at > 3.0 and not game.seen then game.seen = true if H.lobby.help.shown then good("Übersicht im Match, C gehalten") else bad("keine Übersicht im Match") end end
		elseif at > 9.5 then
			if not H.lobby.help.shown then good("C losgelassen, Übersicht weg, Match läuft weiter") else bad("Übersicht bleibt stehen") end
			if H.rules.level == 0 then good("Stufe Sehr leicht") else bad("Stufe " .. tostring(H.rules.level)) end
			game.helped = true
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
		elseif state == "off" or late(60.0) then
			bad("Match startet nicht, Zustand " .. state)
			go("ends")
		end
	elseif step == "plays" and game.idle then -- nobody moves, the picture stays the same: only count the ticks
		stand()
		if late(8.0) then
			game.ticks, game.secs = (game.ticks or 0) + 1, (game.secs or 0.0) + dt
			game.worst = math.max(game.worst or 0.0, dt)
			if game.secs >= 18.0 then
				good(string.format("%s: %.1f Bilder/s, längstes Bild %.0f ms, %d Zuschauer", game.what, game.ticks / game.secs, game.worst * 1000.0, H.guests()))
				tap.T = true
				go("rests")
			end
		elseif state == "off" then
			bad("Match endete vorzeitig") go("ends")
		end
	elseif step == "rests" then
		if state == "off" and late(3.0) then
			if nth >= 4 then ends("alles gemessen") else opens() end
		elseif late(20.0) then bad("kommt nicht aus dem Stadion") go("ends") end
	elseif step == "plays" then
		play()
		if H.score() ~= nil then count() runs() end
		if MODE == "kraft" and state == "point" and (stat.serves >= ENOUGH[H.rules.level][1] and stat.rallies >= ENOUGH[H.rules.level][2] or H.rules.level == 2 and now - begun > 140.0) then -- hard needs its time, too
			if H.rules.level == 3 then ends("genug Punkte auf beiden Stufen") return end
			sums()
			stat = { serves = 0, back = 0, hits = 0, rallies = 0, longest = 0, mine = 0, hers = 0, last = H.shot() }
			local all = H.score().stats
			all.you.points, all.her.points = 0, 0
			H.rules.level = 3
			log("Ab jetzt auf Schwer, im selben Match")
		end
		if MODE == "hilfe" and state == "point" and stat.rallies >= 6 then
			if stat.mine > stat.hers then good("ein ungenauer Spieler gewinnt auf Sehr leicht") else bad("ein ungenauer Spieler verliert auf Sehr leicht") end
			ends("genug Punkte") return
		end
		if QUICK then
			H.rules.cuts = false
			if state == "point" and H.clock() - H.since() > 1.2 and H.score().over == nil and H.you().swing == nil and H.her().swing == nil then H.skip() end -- as after a picture of somebody else: everybody is at their place
		end
		local score = H.score()
		if score ~= nil and score.over ~= nil and game.won == nil then
			game.won = score.over == "you"
			game.level = H.rules.level
			local wins = math.max(math.floor(game.stake * H.money.WINS[game.level] * game.games / 3 / 10 + 0.5) * 10, 10)
			local want = game.before + (game.stake == 0 and 0 or game.won and wins or -game.stake)
			local prize = game.mode == 2 and game.won and math.floor(({ 1000, 3000, 10000 })[game.round or 3] * H.money.SHARES[game.level] / 3 / 10 + 0.5) * 10 or 0
			want += prize -- it comes with the last ball, like the bet
			game.paid, game.prize = want, prize
			local text = string.format("%s %s, Wette %d $: %d $ vorher, %d $ jetzt", game.what, game.won and "gewonnen" or "verloren", game.stake, game.before, purse())
			if game.quits then
				log(text .. ". Taste T sofort nach dem Matchball, Zustand " .. state)
				tap.T = true
				go("quits")
				return
			end
			if purse() == want then good(text) else bad(text .. ", erwartet " .. want) end
		end
		if state == "over" then
			good(string.format("%s zu Ende gespielt, %d : %d Spiele", game.what, score.games_you, score.games_her))
			if game.mode == 2 and game.won then
				local prize = game.prize
				title = (game.round or 3) == 3
				if purse() == game.paid then good((game.round or 3) == 3 and "Turniersieg, Preisgeld " .. prize or game.what .. ", Preisgeld " .. prize .. " $, jetzt " .. purse() .. " $") else bad("Preisgeld: erwartet " .. game.paid .. " $, es sind " .. purse()) end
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
	elseif step == "quits" then
		if state == "off" and late(3.0) then
			local d = H.cup.data
			if purse() == game.paid then good(string.format("%s: Geld stimmt nach dem Abbruch, %d $ vorher, %d $ jetzt", game.what, game.before, purse())) else bad(string.format("%s: erwartet %d $, es sind %d $", game.what, game.paid, purse())) end
			if game.won and d.round == game.round + 1 and not d.done then good("Turnier steht jetzt in Runde " .. d.round)
			elseif game.won == false and d.done and d.out then good("im Turnier ausgeschieden")
			else bad("Turnier: Runde " .. tostring(d.round) .. ", fertig " .. tostring(d.done) .. ", raus " .. tostring(d.out)) end
			if nth == 1 and game.won then opens() else ends("alles gespielt") end
		elseif late(30.0) then bad("Abbruch nach dem Matchball geht nicht, Zustand " .. state) go("ends") end
	elseif step == "stops" then
		if late(2.0) then
			if state ~= "off" and state ~= "leaves" then bad("Abbruch mit T geht nicht, Zustand " .. state)
			elseif purse() == game.before then good("Abbruch mit T kostet nichts, " .. purse() .. " $")
			else bad("Abbruch: vorher " .. game.before .. " $, jetzt " .. purse()) end
			go("ends")
		end
	elseif step == "over" then
		if state == "off" then
			if game.games == 2 or RIVAL or game.lose or MODE == "turnier" and title then ends("alles gespielt")
			elseif now - begun > LIMIT - 60.0 then ends("keine Zeit für ein weiteres Match")
			elseif late(MODE == "turnier" and 4.0 or 16.0) then opens() end
		elseif MODE == "turnier" and state == "over" and late(5.0) and now - (game.skips or -9.0) > 3.0 then -- on with it, like a press of the button
			game.skips = now
			tap[1] = true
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
