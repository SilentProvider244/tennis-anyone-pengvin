-- Prize money and bets, played in the whole script: what the wallet has afterwards, whatever happens to the match.
local wallet, down, booked, tips = 20000, false, {}, {}
local mute, top = nil, math.huge -- an answer that gets lost, and the most that a wallet can hold
local function about(text) for _, t in tips do if t:find(text, 1, true) then return true end end return false end
local checks = 0
local function is(a, b, what) checks += 1 if a ~= b then error((what or "") .. ": " .. tostring(a) .. " instead of " .. tostring(b), 2) end end

function STEP(w)
	local H, L = HOOK, HOOK.lobby
	w.N["VISE::_ADD_CASH"] = function(purse, n)
		assert(purse == 0x96F2DE61, "not the wallet")
		if down then return -1 end
		if n ~= 0 and mute ~= nil then -- no answer; "took": and yet it was booked
			if mute == "took" then table.insert(booked, n) wallet += n end
			mute = nil
			return nil
		end
		if n ~= 0 then table.insert(booked, n) end
		wallet = math.clamp(wallet + n, 0, top)
		return wallet
	end
	local plain = vise.log
	local wrong = {} -- an error that the script caught itself is still one
	vise.log = function(t) if LINES then print("[INFO] " .. t) end if t:find("error:", 1, true) then table.insert(wrong, t) end plain(t) end
	local lang = 5
	w.N["LOCALIZATION::GET_CURRENT_LANGUAGE"] = function() return lang end
	vise.gameui.notice = function(_, _, t) table.insert(tips, t) return 1 end
	local function fresh(cash) -- at home, with so much money
		if H.state() ~= "off" then H.stop("test") end
		w.run(4) is(H.state(), "off", "state")
		wallet, down, booked, tips = cash, false, {}, {} mute, top = nil, math.huge
	end
	local function open(set)
		w.press("T") w.run(1)
		is(H.state(), "lobby", "screen")
		for id, v in set do MENU:set_value(id, v) end
		w.run(0.2)
	end
	local function play()
		MENU.rows[1].f(MENU)
		for _ = 1, 60 do w.run(0.5) if H.state() == "yours" or H.state() == "hers" then return end end
		error("no match: " .. H.state())
	end
	-- Points for one of the two, by the script's own rules, until the match is decided.
	local function wins(who, stop_before)
		for _ = 1, 400 do
			H.go("rally") H.point(who, "Winner!", "winners")
			local s = H.score()
			if s.over ~= nil then return end
			if stop_before and #s.past * 10 + math.max(s.games_you, s.games_her) >= stop_before then return end
		end
		error("no end")
	end
	local function over() for _ = 1, 120 do w.run(0.5) if H.state() == "over" then return end end error("not over: " .. H.state()) end
	local NONE, DEFAULT = { mode = 1, other = 1, sets = 1, games = 3, level = 3 }, 20000

	-- 1. No bet: the wallet is never touched, and nothing is said about money.
	w.run(8) fresh(DEFAULT) open(NONE)
	is(#MENU:get("bet").options, 6) is(MENU:get("bet").options[1], "Keine") is(MENU:get("bet").options[4], "1.000 $") is(MENU:get("bet").label, "Wette")
	is(select(2, MENU:value("bet")), 1, "no bet at first")
	play() wins("you") over() is(wallet, DEFAULT) is(#booked, 0) is(about("$"), false, "words")
	fresh(DEFAULT) open(NONE) play() wins("her") over() is(#booked, 0)

	-- 2. Every difficulty, every stake, won and lost; what the screen said is what is paid.
	for level, per in { 0.02, 0.1, 0.5, 1.5, 3.0 } do -- level: the place in the row, 1 is "Very Easy"
		for i, n in { 100, 500, 1000, 2500, 5000 } do
			fresh(DEFAULT) open(NONE) MENU:set_value("level", level) MENU:set_value("bet", i + 1) w.run(0.2)
			local want = math.max(math.floor(n * per / 10 + 0.5) * 10, 10)
			local says = MENU.footer:gsub("%.", "")
			is(says, "Sieg: +" .. want .. " $   Niederlage: -" .. n .. " $") assert(utf8 == nil or #MENU.footer <= 38) is(#MENU.footer <= 38, true, "room")
			play() is(wallet, DEFAULT, "nothing leaves before the end") is(about("Deine Wette gilt"), true)
			wins("you") is(wallet, DEFAULT + want, "won") over() is(about("zahlt dir"), true) w.run(30) is(#booked, 1, "once")
		end
		fresh(DEFAULT) open(NONE) MENU:set_value("level", level) MENU:set_value("bet", 6) play() wins("her") is(wallet, DEFAULT - 5000, "lost") over() is(about("kostet dich 5.000 $"), true) w.run(30) is(#booked, 1)
	end

	-- 3. A short match pays less, a long one not more.
	for _, one in { { 1, 1, 250 }, { 2, 1, 500 }, { 3, 1, 750 }, { 5, 1, 750 }, { 1, 2, 500 }, { 1, 3, 750 } } do
		fresh(DEFAULT) open(NONE) MENU:set_value("level", 4) MENU:set_value("games", one[1]) MENU:set_value("sets", one[2]) MENU:set_value("bet", 3) play() wins("you")
		is(wallet, DEFAULT + one[3], "length " .. one[1] .. " " .. one[2]) over()
	end

	-- 4. Called off in every way, far behind: nothing is lost. The same just after the last ball: it counts, once.
	local ways = {
		key = function() w.press("T") w.run(0.5) end,
		dead = function() w.N["ENTITY::IS_ENTITY_DEAD"] = function(h) return h == w.ME end w.run(2) w.N["ENTITY::IS_ENTITY_DEAD"] = function() return false end end,
		police = function() w.N["PLAYER::GET_PLAYER_WANTED_LEVEL"] = function() return 2 end w.run(2) w.N["PLAYER::GET_PLAYER_WANTED_LEVEL"] = function() return 0 end end,
		mission = function() w.N["VISE::_IS_MISSION_ACTIVE"] = function() return true end w.run(2) w.N["VISE::_IS_MISSION_ACTIVE"] = function() return false end end,
		away = function() w.E[w.ME].p[1] += 200 w.run(2) end,
		save = function() -- another save is loaded: somebody new, and another wallet
			local old = w.E[w.ME] w.E[w.ME] = nil wallet = 777 w.run(2) w.E[w.ME] = old end,
		error = function() H.go("off") pcall(H.clean) w.run(1) end,
	}
	for name, way in ways do
		fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) play() wins("her", 2) is(#booked, 0) way()
		is(H.state() == "off" or H.state() == "leaves", true, name) w.run(30)
		is(wallet, name == "save" and 777 or DEFAULT, name) is(#booked, 0, name) is(about("Du behältst dein Geld"), true, name)
		-- and the next match, without a bet, knows nothing of it
		fresh(DEFAULT) open(NONE) is(select(2, MENU:value("bet")), 1) play() wins("her") over() is(#booked, 0, name .. ", then")
		fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) play() wins("you") way() w.run(30)
		is(#booked, 1, name .. " after the end") is(wallet, name == "save" and 777 or DEFAULT + 2500, name .. " after the end") is(about("Du behältst"), false)
	end
	-- Closed on the screen, or stopped while it loads: there was no bet.
	fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) w.press("T") w.run(5) is(#booked, 0) is(about("$"), false)
	fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) MENU.rows[1].f(MENU) w.run(0.6) w.press("T") w.run(5) is(H.state(), "off") is(#booked, 0)
	fresh(DEFAULT) open(NONE) play() wins("her") over() is(#booked, 0, "the old bet is forgotten")

	-- 5. Never more than you have.
	fresh(99) open(NONE) is(#MENU:get("bet").options, 1) is(MENU:get("bet").options[1], "Zu wenig Bargeld") play() wins("her") over() is(wallet, 99)
	fresh(1000) open(NONE) is(#MENU:get("bet").options, 4)
	fresh(1000) open(NONE) MENU:set_value("bet", 4) MENU.rows[1].f(MENU) wallet = 300 w.run(20) is(about("Du hast keine 1.000 $ mehr"), true) wins("her") over() is(wallet, 300) is(#booked, 0)
	fresh(1000) open(NONE) MENU:set_value("bet", 4) play() wallet = 300 wins("her") is(wallet, 0, "spent meanwhile") over() is(about("kostet dich 300 $"), true)
	down = false fresh(DEFAULT) down = true open(NONE) is(#MENU:get("bet").options, 1, "no answer, no bet") down = false

	-- 6. The wallet doesn't answer at the end: paid later, once. Somebody else gets nothing.
	fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) play() down = true wins("you") is(wallet, DEFAULT) w.run(5) down = false w.run(3) is(wallet, DEFAULT + 2500, "later") w.run(60) is(#booked, 1)
	fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) play() down = true wins("you") w.run(40) down = false w.run(10) is(#booked, 0, "too late")
	local late = H.lobby.money
	fresh(DEFAULT) down = true late.round(3, { level = 3, games = 3, sets = 1 }, "somebody") down = false w.run(5) is(#booked, 0, "somebody else")

	-- With people in the stands it's the crowd that bets against you.
	late.choose({ value = function(_, id) return nil, id == "bet" and 3 or 1 end }) late.starts({ mode = 1, level = 3, games = 3, sets = 1 }, nil) late.decided(true, w.ME) is(late.said(), " Das Publikum zahlt dir 750 $.") is(late.said(), "")

	-- 7. Practice has no bet.
	fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) MENU:set_value("mode", 3) w.run(0.2) is(MENU:get("bet").hidden, true) is(MENU.footer:find("$", 1, true), nil) MENU.rows[1].f(MENU) w.run(20) is(#booked, 0) is(about("Wette"), false)

	-- 8. The Leonida Open: each round pays once, by the difficulty it was played at, and a bet comes on top.
	for level, prizes in { { 50, 150, 2500 }, { 250, 750, 5000 }, { 250, 1500, 10000 }, { 500, 3000, 15000 }, { 1000, 4500, 15000 } } do
		H.cup.data = nil
		local titles = H.record.titles
		for round = 1, 3 do
			fresh(DEFAULT) open({ mode = 2, sets = 1, games = 3, level = level }) w.run(10)
			is((MENU.footer:gsub("%.", "")), "Preisgeld in dieser Runde: " .. prizes[round] .. " $", "round " .. round) is(#MENU.footer <= 38, true)
			play() is(H.cup.data.round, round) wins("you") is(#booked, 1, "with the last ball") over() is(wallet, DEFAULT + prizes[round], "level " .. level .. " round " .. round) is(about("Preisgeld: "), true) w.run(40) is(#booked, 1)
		end
		is(H.record.titles, titles + 1) is(H.cup.data.done, true)
	end
	fresh(DEFAULT) open({ mode = 2, sets = 1, games = 3, level = 4 }) MENU:set_value("bet", 3) w.run(0.2) is(MENU.footer, "Sieg: +250 $   Niederlage: -500 $", "the round counts for the bet, too")
	play() wins("you") is(wallet, DEFAULT + 750) is(about("zahlt dir"), false, "not yet") over() is(wallet, DEFAULT + 750) is(about("zahlt dir 250 $. Preisgeld: 500 $."), true)
	fresh(DEFAULT) open({ mode = 2, level = 4 }) play() wins("her") over() is(#booked, 0, "out") is(H.cup.data.done, true)
	late.PRIZES, late.BETS = false, false
	fresh(DEFAULT) open({ mode = 2, level = 4 }) is(MENU:get("bet"), nil) play() wins("you") over() is(#booked, 0, "switched off") late.PRIZES, late.BETS = true, true

	-- 9. In English.
	lang = 0 w.run(5) fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) MENU:set_value("level", 5) w.run(0.2) is(MENU.footer, "Win: +$15,000   Loss: -$5,000") play() is(about("Your bet is on. Win: +$15,000. Loss: -$5,000."), true) wins("you") over() is(about("pays you $15,000."), true)
	-- 10. VISE can't turn bones while another mod sits on the same function of the game (Kerosene, VISF). Seen in the title on 1 January 2027:
	-- the call throws every tick, and after eight of them the match was over. It has to go on without.
	local asked = 0
	for _, n in { "SET_ROTATION", "SET_OFFSET", "CLEAR", "CLEAR_ALL" } do
		w.N["VISE::_PED_BONE_" .. n] = function() asked += 1 error("vise.native.call resolve failed for 'VISE::_PED_BONE_" .. n .. "': not_found", 0) end
	end
	ERR = nil fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) play() w.press(1) w.run(12) is(H.state() ~= "off", true, "goes on without bones") is(asked > 0, true, "bones asked")
	wins("you") over() is(#booked, 1) is(ERR, nil)

	-- 11. Whoever leaves right after the match point, in whatever way, has the same as somebody who stays: the bet, the prize, the round and the record, once.
	lang = 5 w.run(5)
	local OPEN = { mode = 2, sets = 1, games = 3, level = 4 }
	for name, way in ways do
		for _, later in { 0, 2 } do -- at once, and while the pictures of the winner run
			local cash = name == "save" and 777 or nil
			H.cup.data = nil fresh(DEFAULT) open(OPEN) MENU:set_value("bet", 3) w.run(0.2) play()
			local won, lost, titles = H.record.won, H.record.lost, H.record.titles
			wins("you") if later > 0 then w.run(later) end is(H.state(), "point", name) way() w.run(40)
			is(H.cup.data.round, 2, name .. ": next round") is(H.cup.data.done, nil) is(#booked, 2, name) is(wallet, cash or DEFAULT + 750, name)
			is(H.record.won, won + 1, name) is(H.record.lost, lost, name) is(vise.storage.get("tennis_anyone_open").round, 2, name .. ": kept")
			is(about("zahlt dir 250 $. Preisgeld: 500 $."), true, name) is(about("Halbfinale"), true, name) is(about("Match beendet"), false, name)
			-- The semi-final is next, not the same round again. This one is lost.
			fresh(DEFAULT) open(OPEN) w.run(0.2) is((MENU.footer:gsub("%.", "")), "Preisgeld in dieser Runde: 3000 $", name)
			MENU:set_value("bet", 3) play() wins("her") if later > 0 then w.run(later) end way() w.run(40)
			is(H.cup.data.done, true, name .. ": out") is(H.cup.data.out, true) is(#booked, 1, name) is(wallet, cash or DEFAULT - 500, name)
			is(H.record.lost, lost + 1, name) is(H.record.won, won + 1, name) is(H.record.titles, titles) is(about("ausgeschieden"), true, name) is(about("kostet dich 500 $"), true, name)
		end
	end
	-- The final, and a plain match.
	H.cup.data = nil
	for round = 1, 3 do
		local titles = H.record.titles
		fresh(DEFAULT) open(OPEN) play() wins("you") ways.key() w.run(5) is(#booked, 1, "round " .. round) is(H.record.titles, titles + (round == 3 and 1 or 0)) is(H.cup.data.done, round == 3 and true or nil)
	end
	local before = H.record.won
	fresh(DEFAULT) open(NONE) play() wins("you") ways.key() w.run(5) is(H.record.won, before + 1) is(about("Starkes Match"), true)
	fresh(DEFAULT) open(NONE) play() wins("you") over() w.run(1) w.press("T") w.run(5) is(H.record.won, before + 2, "once") is(#tips, 3, "no second time")

	-- 12. The wallet doesn't answer at the match point: the bet and the prize both come later, each once, in every mixture. A lost bet is not forgiven.
	for _, lost_answer in { "none", "took" } do
		H.cup.data = nil fresh(DEFAULT) open(OPEN) MENU:set_value("bet", 6) play() mute = lost_answer wins("you") w.run(10)
		is(#booked, 2, lost_answer) is(wallet, DEFAULT + 2500 + 500, lost_answer)
	end
	H.cup.data = nil fresh(DEFAULT) open(OPEN) MENU:set_value("bet", 6) play() down = true wins("you") w.run(4) is(#booked, 0) is(H.cup.data.round, 2) down = false w.run(10) is(#booked, 2) is(wallet, DEFAULT + 3000)
	fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) play() down = true wins("her") ways.key() w.run(5) is(wallet, DEFAULT) down = false w.run(3) is(wallet, DEFAULT - 5000, "lost, later") is(about("kostet dich 5.000 $"), true) w.run(40) is(#booked, 1)
	for _, lost_answer in { "none", "took" } do
		fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) play() mute = lost_answer wins("her") w.run(10) is(wallet, DEFAULT - 5000, lost_answer) is(#booked, 1, lost_answer)
	end

	-- 13. A full wallet: it says what really came.
	fresh(DEFAULT) open(NONE) MENU:set_value("bet", 6) play() top = DEFAULT + 1000 wins("you") over() is(wallet, DEFAULT + 1000) is(about("zahlt dir 1.000 $."), true) is(about("2.500 $."), true, "what the bet promised")

	-- 14. C held between two points shows the controls and everybody waits. A press is still the camera. Not in a rally.
	local down_now = {} vise.input.is_down = function(k) return down_now[k] == true end
	local help = H.lobby.help
	w.N["CAMERA::CREATE_CAMERA"] = function() return 7 end
	fresh(DEFAULT) open(NONE) play() local view = H.eye.on
	down_now.C = true w.run(0.2) is(help.shown, false) down_now.C = nil w.run(0.1) is(H.eye.on, not view, "camera") down_now.C = true w.run(0.2) down_now.C = nil w.run(0.1) is(H.eye.on, view)
	down_now.C = true w.run(1) is(help.shown, true, "controls") is(H.eye.on, view) down_now.C = nil w.run(0.1) is(help.shown, false) is(H.eye.on, view, "no camera after that")
	H.score().server = "her" H.go("hers") down_now.C = true w.run(20) is(H.state(), "hers", "she waits") is(H.her().swing, nil) is(help.shown, true) down_now.C = nil local served = false for _ = 1, 60 do w.run(0.2) served = served or H.state() ~= "hers" or H.her().swing ~= nil end is(served, true, "and goes on")
	H.go("rally") down_now.C = true w.run(0.6) is(help.shown, false, "rally") down_now.C = nil w.run(0.1) is(H.eye.on, view)
	H.stop("test") w.run(4) down_now.C = true w.run(1) is(help.shown, false, "no match") down_now.C = nil w.run(1) is(H.eye.on, view)

	-- 15. "Very Easy" came first in the row. Whoever had chosen something before still has it, and a new player begins on Medium.
	lang = 5 w.run(5)
	for old, name in { "Leicht", "Mittel", "Schwer", "Profi" } do
		fresh(DEFAULT) w.store["tennis_anyone_level"] = nil w.store["ui_kit:tennis_anyone:level"] = old
		w.press("T") w.run(1) is(MENU:value("level"), name) w.press("T") w.run(4) w.press("T") w.run(1) is(MENU:value("level"), name, "twice") play() is(H.rules.level, old)
	end
	fresh(DEFAULT) w.store["tennis_anyone_level"] = nil w.store["ui_kit:tennis_anyone:level"] = nil w.press("T") w.run(1) is(MENU:value("level"), "Mittel", "new")
	MENU:set_value("level", 1) w.run(0.5) is(MENU.footer, "Sehr leicht: ruhig und in die Mitte") play() is(H.rules.level, 0) w.press(1) w.run(20) is(H.state() ~= "off", true)
	-- Nothing to earn: the highest bet on a whole match, and every round of the Leonida Open.
	is(late.wins(5000, 0, 3, 1), 100) is(late.prize(1, 0, 3, 1), 50) for level = 1, 4 do for _, n in { 500, 1000, 5000 } do is(late.wins(n, level - 1, 3, 1) < late.wins(n, level, 3, 1), true) end end

	is(#wrong, 0, "errors of the script, the first: " .. tostring(wrong[1]))
	assert(w.most() < 120000)
	print("money ok", checks, "most steps", w.most())
end
require("match")
