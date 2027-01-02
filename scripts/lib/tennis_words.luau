-- Words for "Tennis, Anyone?", added by the PengVIn port. The script itself stays English; what reaches the screen passes through here.
-- English stays as it is, German comes from the lists below. Whatever is not listed is shown in English.
-- The letters of the scoreboard have no umlauts, so its words do without them.
local W = { de = false }
local at, clock = -99.0, 0.0
local joaat = vise.joaat
local GERMAN = { [2] = true, [joaat("de") % 4294967296] = true, [joaat("de-de") % 4294967296] = true }

function W.tick(dt)
	clock += dt
	if clock - at < 3.0 or not vise.native.available() then return end
	at = clock
	local ok, id = pcall(vise.native.call, "LOCALIZATION::GET_CURRENT_LANGUAGE", "->i32")
	if ok then W.de = GERMAN[(tonumber(id) or 0) % 4294967296] == true end
end

local LIST = {
	["Very Easy"] = "Sehr leicht", ["Very Easy: slow and into the middle"] = "Sehr leicht: ruhig und in die Mitte",
	["Easy: many balls out or into the net"] = "Leicht: viele Bälle ins Aus oder Netz",
	["Medium: a mistake now and then"] = "Mittel: ab und zu ein Fehler",
	["Hard: fast, and rarely misses"] = "Schwer: schnell und fast fehlerfrei",
	["Pro: hardly ever gives you a point"] = "Profi: schenkt dir kaum einen Punkt",
	Play = "Spielen", Mode = "Modus", ["Single Match"] = "Einzelnes Match", ["Leonida Open"] = "Leonida Open", Practice = "Training",
	Opponent = "Gegner", ["Local Player"] = "Hiesige Spielerin", Outfit = "Kleidung", Sets = "Sätze", ["Best of 3"] = "2 Gewinnsätze",
	["Best of 5"] = "3 Gewinnsätze", ["Games per Set"] = "Spiele pro Satz", Difficulty = "Schwierigkeit", Easy = "Leicht", Medium = "Mittel",
	Hard = "Schwer", Pro = "Profi", ["Time of Day"] = "Tageszeit", Now = "Jetzt", Morning = "Morgen", Midday = "Mittag", Evening = "Abend",
	Night = "Nacht", Crowd = "Publikum", Empty = "Leer", ["A Few"] = "Wenige", Many = "Viele", ["Umpire and Line Judges"] = "Schieds- und Linienrichter",
	Scoreboard = "Anzeigetafel", Camera = "Kamera", ["TV with Cuts"] = "TV mit Schnitten", ["Your Own"] = "Eigene",
	["White and Black"] = "Weiß und Schwarz", ["Black and Navy"] = "Schwarz und Marine", ["Navy and White"] = "Marine und Weiß", Blue = "Blau",
	Grey = "Grau", ["Red and White"] = "Rot und Weiß", ["White and Navy"] = "Weiß und Marine", ["White and Red"] = "Weiß und Rot",
	["Light Blue"] = "Hellblau", ["Black and Red"] = "Schwarz und Rot", Orange = "Orange",
	["PLAY TENNIS"] = "TENNIS SPIELEN", ["WAIT UNTIL IT'S DRY"] = "WARTEN, BIS ES TROCKEN IST",
	["You walked off, so the match is over."] = "Du bist weggegangen, damit ist das Match vorbei.",
	["Go back to the baseline to serve."] = "Geh zum Aufschlag zurück an die Grundlinie.",
	["The court isn't there yet. Try again in a moment."] = "Der Platz ist noch nicht geladen. Versuch es gleich noch einmal.",
	["Tennis needs VISE 1.0.0 or newer."] = "Tennis braucht VISE 1.0.0 oder neuer.",
	["The file lib/tennis_swings.luau is missing. Copy the folder lib of the mod into the scripts folder, too."] = "Die Datei lib/tennis_swings.luau fehlt. Bitte die Mod neu installieren.",
	["No room for a court here. You need about 25 flat metres in front of you."] = "Hier ist kein Platz für ein Spielfeld. Du brauchst etwa 25 ebene Meter vor dir.",
	["Something didn't load. Try again somewhere else."] = "Etwas wurde nicht geladen. Versuch es an einem anderen Ort.",
	["You win the Leonida Open!"] = "Du gewinnst die Leonida Open!",
	["You're out of the Leonida Open. The next one can begin right away."] = "Du bist bei den Leonida Open ausgeschieden. Das nächste Turnier kann sofort beginnen.",
	["Your serve. ~INPUT_ATTACK~ throws the ball up, once more just as you hit it is a fast serve. Aim with the stick."] = "Dein Aufschlag. ~INPUT_ATTACK~ wirft den Ball hoch, noch einmal genau im Treffpunkt gibt einen schnellen Aufschlag. Zielen mit dem Stick.",
	["Your serve. Click once to throw the ball up, and again just as you hit it for a fast serve. Hold A or D to aim."] = "Dein Aufschlag. Einmal klicken wirft den Ball hoch, noch einmal genau im Treffpunkt gibt einen schnellen Aufschlag. Zielen mit A oder D.",
	["Run to the ring and press when it's yellow. ~INPUT_ATTACK~ topspin, ~INPUT_AIM~ slice, ~INPUT_CONTEXT_Y~ lob."] = "Lauf zum Ring und drück, wenn er gelb ist. ~INPUT_ATTACK~ Topspin, ~INPUT_AIM~ Slice, ~INPUT_CONTEXT_Y~ Lob.",
	["Run to the ring and click when it's yellow. Left: topspin. Right: slice, with S a drop shot. Q: lob."] = "Lauf zum Ring und klick, wenn er gelb ist. Links: Topspin. Rechts: Slice, mit S ein Stoppball. Q: Lob.",
	["Step into the yellow circle to play tennis."] = "Tritt in den gelben Kreis, um Tennis zu spielen.",
	Controls = "Steuerung", Back = "Zurück",
	Bet = "Wette", None = "Keine", ["Too little cash"] = "Zu wenig Bargeld",
	["The match doesn't count, and neither does your bet. You keep your money."] = "Das Match zählt nicht und deine Wette auch nicht. Du behältst dein Geld.",
	["Let. Second serve."] = "Netz. Zweiter Aufschlag.", ["Let. First serve."] = "Netz. Erster Aufschlag.", ["Fault. Second serve."] = "Fehler. Zweiter Aufschlag.",
}

local WHY = { ["you're gone"] = "du bist gerade nicht da", ["you're dead"] = "du bist tot", ["the police are here"] = "die Polizei ist hier",
	["you're in a car"] = "du sitzt im Auto", ["you're in a mission"] = "du bist in einer Mission" }
local ROUND = { ["quarter-final"] = "Viertelfinale", ["semi-final"] = "Halbfinale", final = "Finale" }
local NUMBER = { love = "null", fifteen = "fünfzehn", thirty = "dreißig", forty = "vierzig" }
local function first(s) return s:sub(1, 1):upper() .. s:sub(2) end
local function dollars(s) return (s:gsub(",", ".")) .. " $" end -- $1,500 is 1.500 $

-- Sentences with names and numbers in them.
local SHAPES = {
	{ "^Won (%d+)   Lost (%d+)   Titles (%d+)$", function(a, b, c) return "Siege " .. a .. "   Niederlagen " .. b .. "   Titel " .. c end },
	{ "^Won (%d+)   Lost (%d+)$", function(a, b) return "Siege " .. a .. "   Niederlagen " .. b end },
	{ "^Not now: (.*)%.$", function(why) return "Jetzt nicht: " .. (WHY[why] or why) .. "." end },
	{ "^The courts are wet right now%. Come back later, or press (.-) to wait until they're dry%.$", function(k) return "Die Plätze sind gerade nass. Komm später wieder oder drück " .. k .. ", um zu warten, bis sie trocken sind." end },
	{ "^Press (.-) to play tennis%.$", function(k) return "Drück " .. k .. ", um Tennis zu spielen." end },
	{ "^Step into the yellow circle, or press (.-), to play tennis%.$", function(k) return "Tritt in den gelben Kreis oder drück " .. k .. ", um Tennis zu spielen." end },
	{ "^You're in the (.-)%. It waits for you at any court%.$", function(r) return "Du stehst im " .. (ROUND[r] or r) .. ". Es wartet auf jedem Platz auf dich." end },
	{ "^(.-) can't make it today%.$", function(n) return n .. " kann heute nicht." end },
	{ "^(.-) is waiting for you in the ring%.$", function(n) return n .. " wartet im Ring auf dich." end },
	{ "^(.-) doesn't want to play anymore%.$", function(n) return n .. " will nicht mehr spielen." end },
	{ "^Your best rally: (%d+)%.$", function(n) return "Dein bester Ballwechsel: " .. n .. "." end },
	{ "^Match over%. Press (.-) to play again%.$", function(k) return "Match beendet. Drück " .. k .. ", um noch einmal zu spielen." end },
	{ "^Practice with (.-)%. (.-) ends it%.$", function(n, k) return "Training mit " .. n .. ". " .. k .. " beendet es." end },
	{ "^(.-) wins? the match, (%d+) %- (%d+)%. Longest rally: (%d+)%.$", function(n, a, b, r) return (n == "You" and "Du gewinnst" or n .. " gewinnt") .. " das Match, " .. a .. " : " .. b .. ". Längster Ballwechsel: " .. r .. "." end },
	{ "^Nice match! Won (%d+), lost (%d+)%.$", function(a, b) return "Starkes Match! Siege: " .. a .. ", Niederlagen: " .. b .. "." end },
	{ "^%$([%d,]+)$", dollars },
	{ "^Win: %+%$([%d,]+)   Loss: %-%$([%d,]+)$", function(a, b) return "Sieg: +" .. dollars(a) .. "   Niederlage: -" .. dollars(b) end },
	{ "^Prize money for this round: %$([%d,]+)$", function(a) return "Preisgeld in dieser Runde: " .. dollars(a) end },
	{ "^Prize money: %$([%d,]+)%.$", function(a) return "Preisgeld: " .. dollars(a) .. "." end },
	{ "^Your bet is on%. Win: %+%$([%d,]+)%. Loss: %-%$([%d,]+)%.$", function(a, b) return "Deine Wette gilt. Sieg: +" .. dollars(a) .. ". Niederlage: -" .. dollars(b) .. "." end },
	{ "^You don't have %$([%d,]+) anymore, so there is no bet%.$", function(a) return "Du hast keine " .. dollars(a) .. " mehr, deshalb gibt es keine Wette." end },
	{ "^The crowd pays you %$([%d,]+)%.$", function(a) return "Das Publikum zahlt dir " .. dollars(a) .. "." end },
	{ "^(.-) pays you %$([%d,]+)%.$", function(n, a) return n .. " zahlt dir " .. dollars(a) .. "." end },
	{ "^Your bet costs you %$([%d,]+)%.$", function(a) return "Deine Wette kostet dich " .. dollars(a) .. "." end },
	{ "^Close one%. Won (%d+), lost (%d+)%.$", function(a, b) return "Das war knapp. Siege: " .. a .. ", Niederlagen: " .. b .. "." end },
}

local function count(n) return n == "1" and " Spiel" or " Spiele" end
local function start(text)
	local cup, rest = text:match("^Leonida Open, (.-)%. (You play .*)$")
	rest = rest or text
	local who, sets, games, key = rest:match("^You play (.-)%. Best of (%d+) sets, (%d+) games? each%. (.-) stops the match%.$")
	local how
	if who then how = (tonumber(sets) + 1) // 2 .. " Gewinnsätze, je " .. games .. count(games)
	else
		who, games, key = rest:match("^You play (.-)%. First to (%d+) games?%. (.-) stops the match%.$")
		if not who then return nil end
		how = "Es geht bis " .. games .. count(games)
	end
	return (cup and "Leonida Open, " .. (ROUND[cup] or cup) .. ". " or "") .. "Du spielst gegen " .. who .. ". " .. how .. ". " .. key .. " bricht das Match ab."
end

-- What the umpire says after a point: the reason, and then the score or the game.
local REASON = { ["Net."] = "Netz.", ["Out!"] = "Aus!", ["Ace!"] = "Ass!", ["Winner!"] = "Punkt!", ["Double fault."] = "Doppelfehler." }
local CALL = {
	{ "^Deuce%.$", function() return "Einstand." end },
	{ "^Advantage, (.-)%.$", function(n) return "Vorteil " .. n .. "." end },
	{ "^(%a+) all%.$", function(a) local n = NUMBER[a:lower()] return n and first(n) .. " beide." end },
	{ "^(%d+) all%.$", function(a) return a .. " beide." end },
	{ "^(%a+) %- (%a+)%.$", function(a, b) local x, y = NUMBER[a:lower()], NUMBER[b] return x and y and first(x) .. " zu " .. y .. "." end },
	{ "^(%d+) %- (%d+), (.-)%.$", function(a, b, n) return a .. " zu " .. b .. ", " .. n .. "." end },
	{ "^Game, set and match, (.-)%.$", function(n) return "Spiel, Satz und Sieg, " .. n .. "." end },
	{ "^Game and set, (.-)%. (%d+) %- (%d+)%.$", function(n, a, b) return "Spiel und Satz, " .. n .. ". " .. a .. " zu " .. b .. "." end },
	{ "^Game, (.-)%. (%d+) all%.(.*)$", function(n, a, t) return "Spiel, " .. n .. ". " .. a .. " beide." .. t end },
	{ "^Game, (.-)%. (.-) leads (%d+) %- (%d+)%.$", function(n, m, a, b) return "Spiel, " .. n .. ". " .. m .. " führt " .. a .. " zu " .. b .. "." end },
}

local function shaped(list, text)
	for _, one in list do
		local a, b, c, d = text:match(one[1])
		if a then return one[2](a, b, c, d) end
	end
	return nil
end

local known, many = {}, 0
local function german(text)
	local got = LIST[text] or shaped(SHAPES, text) or start(text)
	if got then return got end
	for why, said in REASON do
		if text == why then return said end
		if text:sub(1, #why + 1) == why .. " " then
			local rest = shaped(CALL, text:sub(#why + 2))
			return rest and said .. " " .. rest or nil
		end
	end
	return nil
end

function W.get(text)
	if not W.de or type(text) ~= "string" then return text end
	local got = known[text]
	if got == nil then
		if many > 300 then known, many = {}, 0 end
		got = german(text) or text
		known[text], many = got, many + 1
	end
	return got
end

local BOARD = {
	RALLY = "BALLWECHSEL", BEST = "REKORD", ["DOUBLE FAULTS"] = "DOPPELFEHLER", ACES = "ASSE", ["FIRST SERVES IN"] = "ERSTE AUFSCHL. DRIN",
	["FASTEST SERVE"] = "SCHNELLSTER AUFSCHLAG", WINNERS = "GEWINNSCHLAEGE", ERRORS = "FEHLER", ["BREAK POINTS WON"] = "BREAKBAELLE GENUTZT", POINTS = "PUNKTE",
	["QUARTER-FINALS"] = "VIERTELFINALE", ["SEMI-FINALS"] = "HALBFINALE", FINAL = "FINALE", CHAMPION = "SIEG", ["QUARTER-FINAL"] = "VIERTELFINALE",
	["SEMI-FINAL"] = "HALBFINALE", ["NEXT YEAR"] = "RAUS", ["YOU WIN IT"] = "DU GEWINNST", ["NEW BEST"] = "NEUER REKORD", WINNER = "PUNKT",
	PERFECT = "PERFEKT", GOOD = "GUT", EARLY = "ZU FRUEH", LATE = "ZU SPAET",
	MISSED = "VERFEHLT", NET = "NETZ", OUT = "AUS", IN = "GUT", ["BREAK POINT"] = "BREAKBALL", ["SET POINT"] = "SATZBALL", ["MATCH POINT"] = "MATCHBALL",
}
function W.board(text)
	if not W.de or type(text) ~= "string" then return text end
	local got = BOARD[text]
	if got then return got end
	local point, nth = text:match("^(%a+ POINT) (#%d+)$")
	if point and BOARD[point] then return BOARD[point] .. " " .. nth end
	local a, b = text:match("^(%d+) OF (%d+)$")
	return a and a .. " VON " .. b or text
end

-- The match screen: the same rows, with the words in between. Every row has an id, so what was saved does not depend on the language.
function W.kit(kit)
	local own = {}
	local function all(list)
		local out = {}
		for i, s in list do out[i] = W.get(s) end
		return out
	end
	own.action = function(label, ...) return kit.action(W.get(label), ...) end
	own.toggle = function(label, ...) return kit.toggle(W.get(label), ...) end
	own.choice = function(label, options, ...) return kit.choice(W.get(label), all(options), ...) end
	return setmetatable(own, { __index = kit })
end

return W
