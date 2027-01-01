#!/bin/sh
# The test player in the small stand-in for the game, before it goes into the real one: sim.sh COUNTER MOD
set -e
H=$(cd "$(dirname "$0")/.." && pwd); D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
cp "$2"/scripts/*.luau "$2"/scripts/lib/*.luau "$H/match.luau" "$D/"
sed -n "/ui_kit.luau/,/^K\$/p" "$H/money.sh" | sed '1d;$d' | sed 's/label = label, f = f }/label = label, on_select = f }/' > "$D/ui_kit.luau"
cat > "$D/sim.luau" <<'K'
local wallet = 20000
BONES = @BONES@
local log = nil
function STEP(w)
	w.N["VISE::_ADD_CASH"] = function(_, n) wallet = math.max(wallet + n, 0) return wallet end
	w.N["TASK::TASK_GO_TO_COORD_ANY_MEANS"] = function(h, x, y, z) if w.E[h] then w.E[h].p = { x, y, z + 1 } end end -- at once, or nobody gets a serve back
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
sed -i "s/@BONES@/${3:-false}/" "$D/sim.luau"
sed -i 's/log = function(t) if/log = function(t) if WATCH and (t:find("TEST", 1, true) or t:find("money:") or t:find("match,") or t:find("rror")) then print(t) end if/' "$D/match.luau"
"$1" "$D" "$D/sim.luau"
