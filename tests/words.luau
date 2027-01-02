-- Every sentence of the script, with names and numbers put in, has to come out in German.
vise = { joaat = function(s) return s == "de" and 5 or 6 end, native = { available = function() return true end, call = function() return LANG end } }
LANG = 1
local W = require("tennis_words")
W.tick(4) assert(W.get("Play") == "Play" and not W.de)
LANG = 5 W.tick(4) assert(W.de)
local n = 0
local function has(text, want) local got = W.get(text) n += 1 assert(got ~= text, "nicht übersetzt: " .. text) if want then assert(got == want, got) end if SHOW then print(got) end end
for _, why in { "Net.", "Out!", "Ace!", "Winner!", "Double fault." } do
	for _, s in { "Fifteen - love.", "Love - forty.", "Thirty all.", "Fifteen all.", "Deuce.", "Advantage, Kovac.", "3 all.", "5 - 4, Varela.", "Game, set and match, Duval.", "Game and set, Caminos. 6 - 4.",
		"Game, Pruitt. 1 all.", "Game, Pruitt. Caminos leads 2 - 1.", "Game, Pruitt. 3 all. Tie-break." } do has(why .. " " .. s) end
end
has("Winner! Fifteen - love.", "Punkt! Fünfzehn zu null.") has("Out! Game, Pruitt. 3 all. Tie-break.", "Aus! Spiel, Pruitt. 3 beide. Tie-break.")
for _, why in { "you're gone", "you're dead", "the police are here", "you're in a car", "you're in a mission" } do assert(not W.get("Not now: " .. why .. "."):find("you")) n += 1 end
for _, k in { "~INPUT_CONTEXT_Y~", "T" } do has("The courts are wet right now. Come back later, or press " .. k .. " to wait until they're dry.") end
for _, s in { "Press T to play tennis.", "Step into the yellow circle to play tennis.", "Step into the yellow circle, or press T, to play tennis.", "You're in the semi-final. It waits for you at any court.", "You're in the final. It waits for you at any court.",
	"You win the Leonida Open!", "You're out of the Leonida Open. The next one can begin right away.", "Lucia can't make it today.", "Bianca is waiting for you in the ring.", "Trish doesn't want to play anymore.",
	"You walked off, so the match is over.", "Your best rally: 12.", "Match over. Press T to play again.", "Practice with Jason. T ends it.", "You win the match, 3 - 1. Longest rally: 9.", "Trish wins the match, 3 - 1. Longest rally: 9.",
	"Nice match! Won 3, lost 1.", "Close one. Won 3, lost 1.", "Won 3   Lost 1", "Won 3   Lost 1   Titles 2", "Let. First serve.", "Fault. Second serve.",
	"You play Trish. First to 3 games. T stops the match.", "You play Trish. First to 1 game. T stops the match.", "You play Trish. Best of 3 sets, 4 games each. T stops the match.", "Leonida Open, quarter-final. You play Trish. First to 3 games. T stops the match.",
	"Win: +$15,000   Loss: -$5,000", "Prize money for this round: $10,000", "Prize money: $10,000.", "Your bet is on. Win: +$750. Loss: -$500.", "You don't have $1,000 anymore, so there is no bet.",
	"The crowd pays you $15,000.", "Trish pays you $750.", "Your bet costs you $5,000.", "$2,500", "Very Easy", "Very Easy: slow and into the middle", "Bet", "Controls", "Back", "None", "Too little cash", "The match doesn't count, and neither does your bet. You keep your money.",
	"Something didn't load. Try again somewhere else.", "Go back to the baseline to serve." } do has(s) end
has("The crowd pays you $15,000.", "Das Publikum zahlt dir 15.000 $.") has("Win: +$15,000   Loss: -$5,000", "Sieg: +15.000 $   Niederlage: -5.000 $")
for _, s in { "PERFECT", "GOOD", "EARLY", "LATE" } do n += 1 assert(W.board(s) ~= s, s) end
assert(W.board("BREAK POINT #2") == "BREAKBALL #2" and W.board("3 OF 7") == "3 VON 7" and W.board("VARELA") == "VARELA")
local kit = W.kit({ choice = function(l, o, i, f, p) return { l, o, i, p } end, action = function(l) return l end, menu = 7 })
local r = kit.choice("Sets", { "1", "Best of 3" }, 2, nil, { id = "sets" }) assert(r[1] == "Sätze" and r[2][2] == "2 Gewinnsätze" and r[3] == 2 and r[4].id == "sets" and kit.menu == 7 and kit.action("Play") == "Spielen")
print("words ok", n)
