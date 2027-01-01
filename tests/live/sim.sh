#!/bin/sh
# The test player in the small stand-in for the game, before it goes into the real one: sim.sh COUNTER MOD
set -e
H=$(cd "$(dirname "$0")/.." && pwd); D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
cp "$2"/scripts/*.luau "$2"/scripts/lib/*.luau "$H/match.luau" "$D/"
sed -n "/ui_kit.luau/,/^K\$/p" "$H/money.sh" | sed '1d;$d' | sed 's/label = label, f = f }/label = label, on_select = f }/' > "$D/ui_kit.luau"
# With the folder of VISE's own libraries in VISE_LIB the real menus are used.
[ -z "$VISE_LIB" ] || { cp "$VISE_LIB"/*.luau "$D/"; cp "$2"/scripts/lib/*.luau "$D/"; sed -i 's/gameui = { notice/gameui = { picture_load = function() return "0x1" end, notice/' "$D/match.luau"; }
cat > "$D/sim.luau" <<'K'
local wallet = 20000
BONES = @BONES@
PACE = @PACE@
STUCK = @STUCK@
local log = nil
function STEP(w)
	w.N["VISE::_ADD_CASH"] = function(_, n) wallet = math.max(wallet + n, 0) return wallet end
	-- She has to run: 2.3 metres in the first 0.6 seconds, as its author measured it in the title, and then PACE metres a second.
	RUN = function(dt)
		local her, place, world = SIM()
		if her == nil or her.ped == nil or her.goal == nil or w.E[her.ped] == nil or her.goal.steps ~= nil or her.stance then SINCE = 0 return end
		if her.goal ~= GOAL then GOAL, SINCE = her.goal, 0 end
		SINCE += dt
		if her.goal.off ~= nil and SINCE < 0.75 and STUCK then return end -- as measured in the title on 1 January 2027: nothing for 0.75 seconds
		local u, v = place(her) local du, dv = her.goal.u - u, her.goal.w - v local far = math.sqrt(du * du + dv * dv)
		if far < 0.05 then return end
		local step = math.min((SINCE < 0.6 and SINCE / 0.6 * 2.0 * 3.83 or PACE) * dt, far)
		local e = w.E[her.ped] local x, y = world(u + du / far * step, v + dv / far * step, 0.0) e.p = { x, y, e.p[3] }
	end
	w.E[w.ME].p = { 465, -510, 11 }
	local at = { 12, 0 } -- the save's own clock, and after 30 seconds the scene sets it
	w.N["CLOCK::GET_CLOCK_HOURS"] = function() return at[1] end
	w.N["CLOCK::GET_CLOCK_MINUTES"] = function() return at[2] end
	w.N["VISE::_PED_BONE_SET_ROTATION"] = function() if BONES then return true end error("vise.native.call resolve failed for 'VISE::_PED_BONE_SET_ROTATION': not_found", 0) end
	w.run(30) print("-- 30 s, the scene sets the clock") if not NEVER then at[2] = 7 end
	w.run(SECONDS or 390)
	print("most steps", w.most())
end
WATCH = true
require("match")
K
sed -i "s/@BONES@/${3:-false}/; s/@PACE@/${4:-4.5}/; s/@STUCK@/${5:-true}/" "$D/sim.luau"
sed -i 's/log = function(t) if/log = function(t) if WATCH and (t:find("TEST", 1, true) or t:find("money:") or t:find("match,") or t:find("rror")) then print(t) end if/' "$D/match.luau"
echo 'SIM = function() return her, place, world end' >> "$D/tennis_anyone.luau"
sed -i 's/for _, f in ticks do reset()/if RUN then RUN(1 \/ 30) end for _, f in ticks do reset()/' "$D/match.luau"
"$1" "$D" "$D/sim.luau"
