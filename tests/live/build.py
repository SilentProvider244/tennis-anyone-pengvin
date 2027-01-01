# Puts the test player into a copy of the built mod: python3 -I build.py dist/tennis-anyone TARGET [kurz|mittel|schwer|lucia|stadion|turnier|verlust|mensch|menschs|fps|sofort|kraft|hilfe]
import os, shutil, sys
src, out = sys.argv[1:3]; mode = (sys.argv[3:] or ["lang"])[0]
shutil.rmtree(out, ignore_errors=True); shutil.copytree(src, out)
here = os.path.dirname(os.path.abspath(__file__))
t = open(os.path.join(here, 'tennis_test.luau'), encoding='utf-8').read()
assert t.count('local MODE = "lang"') == 1 and mode in ('lang', 'kurz', 'mittel', 'schwer', 'lucia', 'stadion', 'turnier', 'verlust', 'mensch', 'menschs', 'fps', 'sofort', 'kraft', 'hilfe')
t = t.replace('local MODE = "lang"', 'local MODE = "%s"' % mode)
open(os.path.join(out, 'scripts/lib/tennis_test.luau'), 'w', encoding='utf-8').write(t)
q = os.path.join(out, 'scripts/lib/tennis_swings.luau'); m = open(q, encoding='utf-8').read(); assert m.startswith('--') and m.count('local call = vise.native.call') == 1
m = 'local vise = require("tennis_test").bones() ' + m; assert len(m.encode()) <= 262144
open(q, 'w', encoding='utf-8').write(m)
p = os.path.join(out, 'scripts/tennis_anyone.luau'); s = open(p, encoding='utf-8').read()
s = 'local vise = require("tennis_test").wrap() ' + s  # the first line is a comment, so no line moves
s += '''
do -- TEST COPY: lets tennis_test.luau see what is going on
    local usual = book.near
    function book.near(side, deep) -- your own steps of the game need a real stick, so the mod's steps do all of the way
        local near, need = usual(side, deep)
        return true, near and need or 3.0
    end
    require("tennis_test").hook({ X = @X, Y = @Y, out = will_be_out, guests = crew.present, skip = function() tv.next_point(true) end, enter = function() gate.moved = nil go("enters") end, state = function() return state end, clock = function() return clock end, since = function() return since end,
        you = function() return you end, her = function() return her end, shot = function() return shot end, score = function() return score end, at = function() if exists(me) then return at(me) end return nil end,
        place = place, moment = best_moment, stop = stop, rules = rules, cup = cup, lobby = lobby, money = lobby.money })
end
'''
s = s.replace('@X', '-261.0' if mode in ('stadion', 'fps') else '469.4').replace('@Y', '-1916.8' if mode in ('stadion', 'fps') else '-513.7')
assert len(s.encode()) <= 262144, len(s.encode())
open(p, 'w', encoding='utf-8').write(s); print(out, len(s.encode()), 'von 262144')
