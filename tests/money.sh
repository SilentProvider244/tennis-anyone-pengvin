#!/bin/sh
# Every test, in a flat folder as they need it. The argument is the counter of steps that runs them.
set -e
cd "$(dirname "$0")/.."
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
cp scripts/*.luau scripts/lib/*.luau tests/match.luau "$D/"
"$1" "$D" tests/match.luau | head -3
"$1" "$D" tests/words.luau
# The same script, with a way in for the test of the money.
echo 'HOOK = { point = point_to, go = go, stop = stop, rules = rules, cup = cup, lobby = lobby, record = record, state = function() return state end, score = function() return score end, clean = clean_up, eye = eye, her = function() return her end, you = function() return you end, gate = gate, lamps = lamps, crew = crew, place = place }' >> "$D/tennis_anyone.luau"
cat > "$D/ui_kit.luau" <<'K'
-- Stands in for VISE's ui_kit: rows with an id are kept in the storage, like there.
local K = {}
local function key(id) return "ui_kit:tennis_anyone:" .. id end
function K.action(label, f) return { label = label, f = f } end
function K.toggle(label, v, _, o) return { label = label, value = v, id = o.id } end
function K.choice(label, options, i, _, o) return { label = label, options = options, index = i, id = o.id, key = o.key, kind = "choice" } end
function K.menu(_, rows, o)
	local m = { rows = rows, footer = o.footer }
	for _, r in rows do local v = r.id and vise.storage.get(r.key or key(r.id)) if v ~= nil and r.kind then r.index = math.clamp(v, 1, #r.options) end end
	function m:get(id) for _, r in self.rows do if r.id == id then return r end end return nil end
	function m:value(id) local r = self:get(id) if r == nil then return nil end if r.kind then return r.options[r.index], r.index end return r.value end
	function m:set_value(id, v) local r = self:get(id) if r == nil then return end if r.kind then assert(r.options[v], id .. " " .. tostring(v)) r.index = v else r.value = v end vise.storage.set(r.key or key(id), v) end
	function m:close() o.on_close() end
	MENU = m
	return m
end
K.focus, K.unfocus, K.tick = function() end, function() end, function() end
return K
K
"$1" "$D" tests/money.luau
