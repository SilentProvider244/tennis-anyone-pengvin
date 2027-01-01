-- How good the other player is, in one place. Made by the PengVIn port out of the author's own numbers; "Very Easy" is new, and it's number 0, so that the
-- others keep theirs: 1 easy, 2 medium, 3 hard, 4 pro.
local M = {
	NAMES = { "Very Easy", "Easy", "Medium", "Hard", "Pro" }, -- the row on the match screen, from number 0 on
	MEANS = { -- there's room for 38 letters
		"Very Easy: slow and into the middle", "Easy: many balls out or into the net", "Medium: a mistake now and then", "Hard: fast, and rarely misses", "Pro: hardly ever gives you a point",
	},
	FEET = { [0] = 3.2, 3.7, 4.5, 5.3, 6.0 }, -- metres a second
	AWAKE = { [0] = 0.35, 0.2, 0.16, 0.1, 0.06 }, -- seconds before they react
	SLIPS = { [0] = { 12, 7.0 }, { 18, 2.0 }, { 3, 0.6 }, { 2, 0.6 }, { 1, 0.4 } }, -- of 100 balls they hit so many out or into the net, and more with every shot of a rally
	LUNGE = { [0] = 15, 20, 10, 6, 4 }, -- so many more go wrong when there was hardly time
	GETS = { [0] = 2.1, 2.1, 2.5, 2.8, 3.0 }, -- how far away they still get the ball, metres
	AGAIN = { [0] = 50, 50, 100, 100, 100 }, -- of 100 balls they couldn't reach as planned, they go for so many a moment later
	POWER = { [0] = -1.2, 0.0, 0.0, 1.2, 2.2 }, -- metres a second on top
	FAULTS = { [0] = { 25, 4 }, { 42, 16 }, { 32, 8 }, { 26, 5 }, { 22, 3 } }, -- of 100 first and second serves
	-- What you need yourself. REACH: how far away you still get the ball. NEAR: up to here it costs nothing. TIMING: seconds beside the best moment until nothing of
	-- the stroke is left. RING: the ring is so much larger.
	REACH = { [0] = 2.9, 2.1, 2.1, 2.1, 2.1 }, NEAR = { [0] = 2.2, 1.4, 1.4, 1.4, 1.4 }, TIMING = { [0] = 0.9, 0.45, 0.45, 0.45, 0.45 }, RING = { [0] = 0.25, 0.0, 0.0, 0.0, 0.0 },
}

-- The place of the row is one more than the level. It's kept under a name of its own since "Very Easy" came first: whoever had chosen Medium still has it.
M.KEY = "tennis_anyone_level"
function M.keep()
	local function get(k) local ok, v = pcall(vise.storage.get, k) return ok and type(v) == "number" and v or nil end
	local old = get("ui_kit:tennis_anyone:level")
	if get(M.KEY) == nil and old ~= nil then pcall(vise.storage.set, M.KEY, math.clamp(math.floor(old), 1, 4) + 1) end
end

-- round: of the Leonida Open, where each one is a step harder, or nil.
function M.pick(menu, round)
	local _, i = menu:value("level")
	local level = math.clamp((tonumber(i) or 3) - 1, 0, 4)
	return round ~= nil and math.clamp(level + round - 2, math.min(level, 1), 4) or level
end

-- Where the ball goes, across the court. you: where you stand. On "Very Easy" it comes to you, and rather to the middle.
function M.aim(level, you, where)
	return level == 0 and math.clamp(you * 0.7 + (math.random() * 2.0 - 1.0) * 1.1, -2.6, 2.6) or where
end

return M
