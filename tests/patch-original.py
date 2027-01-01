# Applies the port's changes to the author's script. Run once on the original file.
import sys
p=sys.argv[1]; s=open(p,encoding='utf-8').read()
def r(a,b,n=1):
    global s
    assert s.count(a)==n,(s.count(a),a); s=s.replace(a,b)
r('local function tip(text, seconds)\n','''do -- PengVIn port: German words, see lib/tennis_words.luau
    local ok, words = pcall(require, "tennis_words")
    lobby.words = ok and type(words) == "table" and words or { get = function(t) return t end, board = function(t) return t end, kit = function(k) return k end, tick = function() end }
end

local function tip(text, seconds)
    text = lobby.words.get(text)
''')
r('pcall(vise.subtitle.show, text, ','pcall(vise.subtitle.show, lobby.words.get(text), ')
r('function hud.width(text, size)\n','function hud.width(text, size)\n    text = lobby.words.board(text)\n')
r('function hud.text(text, x, y, size, colour, align)\n','function hud.text(text, x, y, size, colour, align)\n    text = lobby.words.board(text)\n')
r('    menu.footer = lobby.tells ~= nil and clock < lobby.tells and lobby.LEVELS[tonumber(level) or 1] or lobby.record()','    menu.footer = lobby.words.get(lobby.tells ~= nil and clock < lobby.tells and lobby.LEVELS[tonumber(level) or 1] or lobby.record())')
r('footer = lobby.record(), on_close','footer = lobby.words.get(lobby.record()), on_close')
r('    local function nth(list, value)\n','    kit = lobby.words.kit(kit)\n    local function nth(list, value)\n')
r('pcall(gate.prompts.at, x, y, z, gate.words)','pcall(gate.prompts.at, x, y, z, lobby.words.get(gate.words))')
r('pcall(gate.prompts.set_text, gate.id, words)','pcall(gate.prompts.set_text, gate.id, lobby.words.get(words))')
i=s.index('vise.on_tick(function(dt)\n')+len('vise.on_tick(function(dt)\n'); assert s.count('vise.on_tick(function(dt)\n')==1
s=s[:i]+'    lobby.words.tick(dt)\n'+s[i:]
open(p,'w',encoding='utf-8').write(s); print(len(s.encode()),'von 262144')
