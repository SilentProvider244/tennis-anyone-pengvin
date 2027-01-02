-- What the game was asked for and hadn't made yet when a match was called off: the other player, the ball, our own net. Added by the PengVIn port.
-- It can come later, and then nobody would take it away. So it's looked for a while longer, but never during a match.
local M = {}
local list, wait = {}, 0.0

-- try: looks once, takes it away and says true, or false when it isn't there.
function M.add(try)
	list[#list + 1] = { try = try, left = 60 } -- half a minute
end

function M.work(dt, idle)
	wait -= dt
	if not idle or wait > 0.0 then return end
	wait = 0.5
	for i = #list, 1, -1 do
		local one = list[i]
		one.left -= 1
		if one.try() == true or one.left <= 0 then table.remove(list, i) end
	end
end

function M.count() return #list end

return M
