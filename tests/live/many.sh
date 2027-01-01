#!/bin/bash
# Whole matches of three games in the stand-in, each side serving in turn: many.sh COUNTER MOD MATCHES LEVELS [WAIT-FROM WAIT-TO OFF]
# Tells how many matches and points the player of LIKE wins on each level, and how many balls stay out of reach.
H=$(cd "$(dirname "$0")/.." && pwd); D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
sed "s#H=\$(cd .*pwd)#H=$H#; s/SECONDS or 390/1500/; s/or t:find(\"match,\")/or t:find(\"you missed\") or t:find(\"you swing\")/" "$H/live/sim.sh" > "$D/sim.sh"
for l in $4; do
  python3 -I "$H/live/build.py" "$2" "$D/m$l" mensch >/dev/null; f=$D/m$l/scripts/lib/tennis_test.luau
  sed -i "s/level = HARD and 3 or 2,/level = $l,/; s/^local LIMIT = .*/local LIMIT = 1400.0/; s/^local QUICK, ENOUGH = [^,]*,/local QUICK, ENOUGH = true,/" "$f"
  [ -z "$5" ] || sed -i "s/wait = { [0-9.]*, [0-9.]* }, off = [0-9.]*/wait = { $5, $6 }, off = $7/" "$f"
done
for l in $4; do for i in $(seq "$3"); do echo "$l $i"; done; done | nice -n 19 xargs -P 6 -L1 bash -c "sh $D/sim.sh $1 $D/m\$0 > $D/o-\$0-\$1.txt 2>&1"
python3 -I - "$D" $4 <<'P'
import sys, glob, re
for l in sys.argv[2:]:
    w = g = a = b = c = d = sv = bk = miss = swing = err = rn = 0; ra = 0.0
    for f in glob.glob('%s/o-%s-*.txt' % (sys.argv[1], l)):
        t = open(f).read(); err += t.count('rror'); miss += t.count('you missed'); swing += t.count('you swing')
        m = re.search(r'Gegnerin: (\d+) von (\d+).*Schnitt ([\d.]+).*Punkte (\d+) : (\d+), bei deinem Aufschlag (\d+) : (\d+)', t)
        if not m: err += 1; continue
        x = m.groups(); p = int(x[3]) + int(x[4]); bk += int(x[0]); sv += int(x[1]); ra += float(x[2]) * p; rn += p; a += int(x[3]); b += int(x[4]); c += int(x[5]); d += int(x[6])
        r = re.search(r'Match gegen.*? (gewonnen|verloren)', t)
        if r: g += 1; w += r[1] == 'gewonnen'
    print('Stufe %s: Matches %d von %d, Punkte %d %% (Aufschlag %d %%, Rückschlag %d %%), %d %% der Bälle verfehlt, %.1f Schläge, sie erreicht %d %%, Fehler %d' % (l, w, g, 100 * a / max(a + b, 1), 100 * c / max(c + d, 1), 100 * (a - c) / max(a + b - c - d, 1), 100 * miss / max(miss + swing, 1), ra / max(rn, 1), 100 * bk / max(sv, 1), err))
P
