-- Prize money and bets for "Tennis, Anyone?", added by the PengVIn port. The mod by JCdaLord has neither.
-- A round that you win at the Leonida Open pays prize money. On the match screen you can also bet on yourself; it starts at "None" every time.
-- A stake never leaves the wallet before the match is decided. So a match that is called off, by you, by the police, by a crash or because another save
-- is loaded, costs nothing, and there is nothing to give back. Each result is booked once, in the moment it is known.
-- Settings: change them right here.

local M = {
	PRIZES = true, -- prize money at the Leonida Open
	BETS = true, -- the row "Bet" on the match screen
	STAKES = { 100, 500, 1000, 2500, 5000 },
	WINS = { 0.1, 0.5, 1.5, 3.0 }, -- what a stake of 1 wins: easy, medium, hard, pro
	ROUNDS = { 1000, 3000, 10000 }, -- quarter-final, semi-final, final
	SHARES = { 0.25, 0.5, 1.0, 1.5 }, -- so much of it: easy, medium, hard, pro
	FULL = 3, -- a match that is won with fewer games pays less, in proportion
}
local WALLET = 0x96F2DE61
local call, log, get = nil, nil, nil
local stake, bet = nil, nil -- what the match screen says, and what counts in this match
local owed = {} -- money that the game couldn't book at once
local news = {} -- for the message after the match
local key, tells = nil, 0.0

function M.setup(native, line, words)
	call, log, get = native, line, words
	return M
end

function M.text(n)
	local s = string.format("%d", n)
	while true do
		local k
		s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
		if k == 0 then return "$" .. s end
	end
end

-- What is in the wallet? Nil when the game doesn't say.
local function purse()
	local v = call("VISE::_ADD_CASH", "u32,i64->i64", WALLET, 0)
	return type(v) == "number" and v >= 0 and v or nil
end

-- Nothing was booked when the answer is below 0.
local function book(n)
	local v = call("VISE::_ADD_CASH", "u32,i64->i64", WALLET, n)
	return type(v) == "number" and v >= 0 and v or nil
end

-- A match of one game is soon over, so it pays a third of one that needs three.
local function share(games, sets)
	return math.min(games * (sets + 1) / 2 / M.FULL, 1.0)
end

local function even(n) -- in tens
	return math.floor(n / 10 + 0.5) * 10
end

function M.wins(amount, level, games, sets)
	return math.max(even(amount * M.WINS[level] * share(games, sets)), 10)
end

function M.prize(round, level, games, sets)
	return M.PRIZES and even((M.ROUNDS[round] or 0) * M.SHARES[level] * share(games, sets)) or 0
end

local function pay(what, n, text, me) -- what: for the log
	local before = purse()
	local after = before ~= nil and book(n) or nil
	if after ~= nil then
		log(string.format("money: %s, +%d, the wallet had %d and has %d", what, n, before, after))
		news[#news + 1] = text
	else
		log("money: " .. what .. ", the wallet doesn't answer, +" .. n .. " comes later")
		owed[#owed + 1] = { what = what, n = n, text = text, me = me, left = 30.0, wait = 1.0, before = before }
	end
end

-- The match screen -----------------------------------------------------------------------------------------------------------------------

-- The choices of the row: only what you can pay. Nil: no row.
function M.options()
	key, stake = nil, nil
	if not M.BETS then return nil end
	local cash, list = purse() or 0, { "None" }
	for _, n in M.STAKES do
		if n <= cash then list[#list + 1] = M.text(n) end
	end
	if #list == 1 then list[1] = "Too little cash" end
	return list
end

local function pick(menu, id)
	local _, i = menu:value(id)
	return tonumber(i) or 1
end

-- The line at the bottom. First the bet, then what the script itself wants to say there, and then the prize money for a while.
function M.line(menu, cup, clock, sets, games, other)
	local mode, i = pick(menu, "mode"), pick(menu, "bet")
	local level, many, long = math.clamp(pick(menu, "level"), 1, 4), sets[pick(menu, "sets")] or 1, games[pick(menu, "games")] or 3
	local round = mode == 2 and cup ~= nil and not cup.done and cup.round or 1
	if mode == 2 then level = math.clamp(level + round - 2, 1, 4) end
	local now = mode .. "/" .. level .. "/" .. many .. "/" .. long .. "/" .. i
	if now ~= key then key, tells = now, clock + 16.0 end
	local n = mode ~= 3 and i > 1 and M.STAKES[i - 1] or nil
	if n ~= nil then
		return "Win: +" .. M.text(M.wins(n, level, long, many)) .. "   Loss: -" .. M.text(n)
	elseif other ~= nil then
		return other
	elseif mode == 2 and M.PRIZES and clock < tells then
		return "Prize money for this round: " .. M.text(M.prize(round, level, long, many))
	end
	return nil
end

-- You pressed Play.
function M.choose(menu)
	local i = pick(menu, "bet")
	stake = M.BETS and pick(menu, "mode") ~= 3 and i > 1 and M.STAKES[i - 1] or nil
end

-- The match ------------------------------------------------------------------------------------------------------------------------------

-- Everybody is there and it begins. who: who bets against you. Returns what to tell.
function M.starts(rules, who)
	local n = stake
	stake, bet, news = nil, nil, {}
	if n == nil or rules.mode == 3 then return nil end
	local cash = purse()
	if cash == nil or cash < n then
		log("money: no bet, " .. n .. " is more than the wallet has")
		return "You don't have " .. M.text(n) .. " anymore, so there is no bet."
	end
	bet = { stake = n, wins = M.wins(n, rules.level, rules.games, rules.sets), who = who }
	log(string.format("money: a bet of %d, a win brings %d, the wallet has %d", bet.stake, bet.wins, cash))
	return "Your bet is on. Win: +" .. M.text(bet.wins) .. ". Loss: -" .. M.text(bet.stake) .. "."
end

-- The last ball of the match.
function M.decided(won, me)
	local b = bet
	bet = nil
	if b == nil then return end
	if won then
		pay("bet won", b.wins, b.who == nil and "The crowd pays you " .. M.text(b.wins) .. "." or b.who .. " pays you " .. M.text(b.wins) .. ".", me)
		return
	end
	local before = purse() or 0
	local n = math.min(b.stake, before) -- the wallet may hold less by now
	local after = n > 0 and book(-n) or nil
	log(string.format("money: bet lost, -%d, the wallet had %d and has %s", n, before, tostring(after)))
	if after ~= nil then news[#news + 1] = "Your bet costs you " .. M.text(n) .. "." end
end

-- A round of the Leonida Open is won.
function M.round(round, rules, me)
	local n = M.prize(round, rules.level, rules.games, rules.sets)
	if n > 0 then pay("prize of round " .. round, n, "Prize money: " .. M.text(n) .. ".", me) end
end

-- What there is to say about the money, in the language of the game, to put behind another sentence.
function M.said()
	local out = ""
	for _, text in news do out ..= " " .. get(text) end
	news = {}
	return out
end

-- The match is over, whatever the reason. True if a bet was still open: it never happened.
function M.off()
	local open = bet ~= nil
	stake, bet = nil, nil
	if open then log("money: the match was called off, so the bet doesn't count") end
	return open
end

-- Every tick: what is owed. Only to the same person in the same save, and not for ever. Returns what to tell.
function M.tick(dt, me)
	local o = owed[1]
	if o == nil then return nil end
	o.left -= dt
	o.wait -= dt
	if o.me ~= me or o.left <= 0.0 then
		table.remove(owed, 1)
		log("money: " .. o.what .. ", +" .. o.n .. " could not be paid")
	elseif o.wait <= 0.0 then
		o.wait = 1.0
		local has = purse()
		if has ~= nil and (o.before ~= nil and has >= o.before + o.n or book(o.n) ~= nil) then -- it may have arrived after all
			table.remove(owed, 1)
			log("money: " .. o.what .. ", +" .. o.n .. ", later")
			return o.text
		end
	end
	return nil
end

return M
