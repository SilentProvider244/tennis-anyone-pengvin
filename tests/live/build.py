# Puts the test player into a copy of the built mod: python3 -I build.py dist/tennis-anyone TARGET [kurz]
import os, shutil, sys
src, out = sys.argv[1:3]; short = sys.argv[3:] == ["kurz"]
shutil.rmtree(out, ignore_errors=True); shutil.copytree(src, out)
here = os.path.dirname(os.path.abspath(__file__))
t = open(os.path.join(here, 'tennis_test.luau'), encoding='utf-8').read()
assert t.count('local SHORT = false') == 1
if short: t = t.replace('local SHORT = false', 'local SHORT = true')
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
    require("tennis_test").hook({ X = 469.4, Y = -513.7, state = function() return state end, clock = function() return clock end, since = function() return since end,
        you = function() return you end, shot = function() return shot end, score = function() return score end, at = function() if exists(me) then return at(me) end return nil end,
        place = place, moment = best_moment, stop = stop, rules = rules, cup = cup, lobby = lobby, money = lobby.money })
end
'''
assert len(s.encode()) <= 262144, len(s.encode())
open(p, 'w', encoding='utf-8').write(s); print(out, len(s.encode()), 'von 262144')
