-- The overview of the controls for "Tennis, Anyone?", added by the PengVIn port: a screen behind the row "Controls" of the match screen, and the same
-- picture over the court as long as you hold a button between two points. The pictures come from tools/controls.py: one piece to draw instead of 300 letters,
-- because the game has room for some 360 a frame. Whoever changes the keys at the top of tennis_anyone.luau has to draw them again.

local M = { shown = false }
local words, folder, log = nil, "", nil
local HOLD = 0.35 -- seconds: shorter is a press, and the key does what it always did
local held, over, last = 0.0, false, false -- last: it was the key for the camera

function M.setup(own_words, own_folder, line)
	words, folder, log = own_words, own_folder, line
	return M
end

local function picture(draw, pad)
	return draw.picture(folder .. "controls-" .. (words.de and "de" or "en") .. (pad and "-pad" or "-keys") .. ".png")
end

-- In the middle, 4 to 3. False when there is no picture.
function M.paint(draw, pad)
	local one = picture(draw, pad)
	if one == nil then return false end
	local high = 860
	local wide = high * 4 / 3
	draw.image(one, (draw.width() - wide) / 2, 100, wide, high, { 255, 255, 255, 1 })
	return true
end

-- The screen behind the row. It takes the place of the match screen and gives it back as it was.
local screen = {}
function screen:_opened() M.shown, self.is_open = true, true log("the controls are shown, " .. self.kit.input.device()) end
-- Closed by somebody else, when another mod opens a menu of its own: the match screen behind it has to know, or it would wait for ever without a menu.
function screen:_closed()
	M.shown, self.is_open = false, false
	local parent = self.parent
	if parent ~= nil and not parent.is_open then parent:_closed() end
end
function screen:update()
	local input = self.kit.input
	if input.pressed("back") or input.pressed("accept") then
		M.shown = false
		self.kit.replace(self, self.parent)
	end
	return true
end
function screen:draw(on_top)
	local kit = self.kit
	M.paint(kit.draw, kit.input.device() == "pad")
	if on_top then kit.parts.hints({ { "back", words.get("Back") } }) end
end

-- The row, right below "Play". None without what it needs.
function M.row(kit, rows)
	local draw = kit.draw
	if type(kit.submenu) ~= "function" or type(kit.replace) ~= "function" or type(draw) ~= "table" or type(draw.picture) ~= "function" or picture(draw, false) == nil then return end
	screen.kit, M.shown = kit, false
	table.insert(rows, 2, kit.submenu(words.get("Controls"), screen, { id = "controls" }))
end

-- The match screen is gone, for whatever reason.
function M.close()
	if screen.kit ~= nil and screen.is_open then pcall(screen.kit.unfocus, screen) end
	M.shown = false
end

-- Every tick. camera: the key for the camera is held. lob: the button for a lob, or false. free: nobody plays a ball now.
-- Returns whether the picture is up, and true once for a short press of the camera's key.
function M.hold(camera, lob, free, dt)
	local ok, pad = pcall(vise.input.pad_is_down, lob or "Y")
	local short = false
	if camera or lob and ok and pad == true then
		held += dt
		last = camera
		if not free then over = true end -- held through a rally: not now
	else
		short = last and held > 0.0 and held < HOLD
		held, over, last = 0.0, false, false
	end
	local now = held >= HOLD and free and not over
	if now and not M.shown then log("the controls are shown in the match") end
	if now or not screen.is_open then M.shown = now end
	return now, short
end

return M
