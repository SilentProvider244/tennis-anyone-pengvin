# Draws the overview of the controls: python3 tools/controls.py [TARGET]. Four pictures: German and English, keyboard and controller.
# They are pictures because the game shows only some 360 pieces a frame for all mods together, and every letter would be one of them.
# Needs Pillow and Noto Sans (SIL Open Font License 1.1). The keys are the ones at the top of scripts/tennis_anyone.luau.
import os, sys
from PIL import Image, ImageDraw, ImageFont
out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '../scripts/tennis_anyone')
FONT = '/usr/share/fonts/noto/NotoSans-%s.ttf'
W, H, K = 1536, 1152, 2  # drawn at twice the size, then made smaller, so that edges are smooth
NAVY, LINE, GOLD, WHITE, SOFT, KEY, INK = (8, 18, 58, 240), (70, 92, 168, 255), (255, 200, 30, 255), (255, 255, 255, 255), (196, 208, 240, 255), (244, 246, 252, 255), (12, 22, 64, 255)
font = lambda size, weight='Regular': ImageFont.truetype(FONT % weight, size * K)

# A row: what it does, the keys ("+", "/" and other words between them are plain text), and a line below in small letters.
def words(de, pad):
    t = lambda a, b: a if de else b
    hit, hit2 = (['RT', '/', 'X'], ['RT']) if pad else ([t('Linksklick', 'Left click'), '/', 'X', '/', t('Leertaste', 'Space')], [t('Linksklick', 'Left click')])
    cut, cut2 = (['LT', '/', 'B'], ['LT']) if pad else ([t('Rechtsklick', 'Right click'), '/', 'R'], [t('Rechtsklick', 'Right click')])
    stick = [t('Linker Stick', 'Left stick')]
    board = t('auf der Tastatur', 'on the keyboard')
    left = [
        (t('LAUFEN UND SCHLAGEN', 'RUN AND HIT'), [
            (t('Laufen', 'Run'), stick if pad else ['W', 'A', 'S', 'D'], t('Ist der Ball weit weg, rennst du von allein', 'When the ball is far away, you sprint by yourself')),
            (t('Topspin', 'Topspin'), hit, t('Der normale Schlag', 'The normal stroke')),
            (t('Slice', 'Slice'), cut, t('Bleibt nach dem Aufprall flach', 'Stays low after the bounce')),
            (t('Stoppball', 'Drop shot'), ([t('Stick zurück', 'Stick back')] if pad else ['S']) + ['+'] + cut2, t('Fällt kurz hinter das Netz', 'Falls just behind the net')),
            (t('Lob', 'Lob'), ['Y'] if pad else ['Q'], t('Hoch über eine Gegnerin am Netz', 'High over somebody at the net')),
            (t('Zielen', 'Aim'), stick if pad else ['A', '/', 'D', '/', 'W', '/', 'S'], t('Beim Schlag halten: links, rechts, lang oder kurz', 'Hold it as you hit: left, right, deep or short')),
        ])]
    right = [
        (t('AUFSCHLAG', 'SERVE'), [
            (t('Sicher', 'Safe'), hit2, t('Einmal drücken, mehr nicht', 'Press once, and no more')),
            (t('Schnell', 'Fast'), hit2 + [t('2 ×', '2 ×')], t('Das zweite Mal genau, wenn der Schläger trifft', 'The second time just as the racket hits the ball')),
        ]),
        (t('DER RING AM BODEN', 'THE RING ON THE GROUND'), [
            (t('Weiß', 'White'), 'white', t('Hier hinlaufen', 'Run to this place')),
            (t('Gelb', 'Yellow'), 'gold', t('Jetzt schlagen', 'Hit now')),
        ]),
        (t('AUSSERDEM', 'AND ALSO'), [
            (t('TV-Bild überspringen', 'Skip a TV picture'), hit2, None),
            (t('Kamera wechseln', 'Switch the camera'), ['C'], board if pad else None),
            (t('Match abbrechen', 'Stop the match'), ['T'], board if pad else None),
        ])]
    foot = (t('Im Match: zwischen zwei Punkten', 'In a match: between two points, hold'), ['Y'] if pad else ['C'], t('gedrückt halten zeigt diese Übersicht', 'to see this overview'))
    return t('STEUERUNG', 'CONTROLS'), t('Controller', 'Controller') if pad else t('Tastatur und Maus', 'Keyboard and mouse'), left, right, foot

def picture(de, pad):
    im = Image.new('RGBA', (W * K, H * K), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    box = lambda x, y, w, h, r, **o: d.rounded_rectangle([x * K, y * K, (x + w) * K, (y + h) * K], r * K, **o)
    long = lambda s, f: d.textlength(s, font=f) / K
    def text(s, x, mid, f, colour): d.text((x * K, mid * K), s, font=f, fill=colour, anchor='lm'); return x + long(s, f)
    big, sub, head, name, key, small = font(50, 'Bold'), font(30, 'Medium'), font(25, 'Bold'), font(31, 'Bold'), font(27, 'Bold'), font(23)
    def keys(list_, x, mid, measure=False):
        for s in list_:
            if s in '+/' or s.startswith('2'):
                if not measure: text(s, x, mid, sub, SOFT)
                x += long(s, sub) + 12
            else:
                w = max(long(s, key) + 28, 48)
                if not measure:
                    box(x, mid - 23, w, 48, 9, fill=(150, 162, 198, 255)); box(x, mid - 24, w, 44, 9, fill=KEY)
                    d.text(((x + w / 2) * K, (mid - 2.5) * K), s, font=key, fill=INK, anchor='mm')
                x += w + 12
        return x - 12
    title, device, left, right, foot = words(de, pad)
    box(0, 0, W - 1, H - 1, 26, fill=NAVY)
    text(title, 56, 66, big, WHITE); d.text(((W - 56) * K, 68 * K), device, font=sub, fill=SOFT, anchor='rm')
    d.rectangle([56 * K, 112 * K, (W - 56) * K, 116 * K], fill=GOLD)
    for x, parts in ((56, left), (796, right)):
        y, end = 144, x + 684
        for caption, rows in parts:
            text(caption, x, y + 16, head, GOLD); y += 48
            for what, how, note in rows:
                high = 130 if parts is left else 104 if note else 68
                mid = y + (34 if note else 33)
                after = text(what, x, mid, name, WHITE)
                if isinstance(how, str):
                    d.ellipse([(end - 92) * K, (mid - 8) * K, end * K, (mid + 36) * K], outline=WHITE if how == 'white' else GOLD, width=7 * K)
                else:
                    wide = keys(how, 0, 0, True); assert after + 20 <= end - wide, (what, how)
                    keys(how, end - wide, mid)
                if note:
                    assert x + long(note, small) <= end, note
                    text(note, x, mid + 39, small, SOFT)
                y += high
                d.rectangle([x * K, (y - 2) * K, end * K, (y - 1) * K], fill=LINE)
            y += 24
        assert y <= H - 92, y
    f = sub; a, b, c = foot; mid = H - 50
    wide = long(a, f) + 14 + keys(b, 0, 0, True) + 14 + long(c, f); x = (W - wide) / 2; assert x > 40
    x = text(a, x, mid, f, WHITE) + 14; x = keys(b, x, mid) + 14; text(c, x, mid, f, WHITE)
    im = im.resize((W, H), Image.LANCZOS)
    p = os.path.join(out, 'controls-%s-%s.png' % ('de' if de else 'en', 'pad' if pad else 'keys')); im.save(p, optimize=True); print(p, os.path.getsize(p))

for de in (True, False):
    for pad in (False, True): picture(de, pad)
