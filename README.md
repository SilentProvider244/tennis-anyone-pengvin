# Tennis, Anyone? (PengVIn port)

This is a **port** of the mod [Tennis, Anyone?](https://github.com/JCdaLord/tennis-anyone) 0.1.1 by **JCdaLord** (MIT) to native Linux with PengVIn. The game, the strokes, the sounds and the court are the author's work. The port adds the native wrapper, one fix and German words. Please report problems with the port here, not to JCdaLord.

## Play
Needs the VISE mod (1.0.0 or newer) in PengVIn. Press **T**, or step into the yellow circle at a court, and pick opponent, sets, difficulty and time of day.

## Controls
| | Keyboard and mouse | Controller |
|---|---|---|
| Start | The button at the circle, or T | The button at the circle |
| Run | W A S D | Left stick |
| Sprint | By itself when the ball is far away | By itself when the ball is far away |
| Safe serve | Left click, X or Space, once | RT or X, once |
| Fast serve | The same again, just as the racket hits the ball | The same again, just as the racket hits the ball |
| Topspin | Left click, X or Space | RT or X |
| Slice | Right click or R | LT or B |
| Drop shot | S and right click | Stick back and LT |
| Lob | Q | Y |
| Aim | Hold A or D as you hit, W for deep, S for short | Left stick |
| Skip a TV picture | Any stroke | Any stroke |
| Switch the camera | C | C on the keyboard |
| Show the controls | Row **Controls** on the match screen, or hold C between two points | Row **Controls**, or hold Y between two points |
| Stop the match | T | T on the keyboard |

A white ring on the ground shows where to go. Hit when it turns yellow.

The overview is a picture. If you change the keys at the top of `scripts/tennis_anyone.luau`, draw it again with `tools/controls.py`.

## Prize money and bets (added by the port)
- **Prize money:** every round you win at the Leonida Open pays, in cash. Quarter-final $1,000, semi-final $3,000, final $10,000 when played on Hard; a twentieth of it on Very Easy, a quarter on Easy, half on Medium, one and a half times on Pro. The tournament gets harder by itself from round to round, and what counts is the difficulty of the round.
- **Bets:** the row **Bet** on the match screen, from $100 to $5,000 and never more than you have on you. It starts at "None" for every match. A win brings 2 % of the stake on Very Easy, 10 % on Easy, 50 % on Medium, 150 % on Hard and 300 % on Pro. A lost match costs the stake.
- A match that is won with fewer than three games pays less, in proportion.
- The stake stays in your wallet until the last ball. If the match is called off, for whatever reason, it costs nothing.
- To switch either off, set `PRIZES` or `BETS` to `false` in `scripts/lib/tennis_money.luau`.

## Changed in the port
- Wrapped as a native PengVIn mod that hands its script and models to VISE.
- `TASK_SMART_FLEE_PED` does not exist in game version 1.0.2.1; replaced by `TASK_FLEE_PED`.
- Prize money and bets, see above (`scripts/lib/tennis_money.luau`). Without a bet, and outside the tournament, everything plays as in the original.
- A match goes on when VISE can't turn bones, which happens when another mod (Kerosene, for example) uses the same function of the game. It used to end after a few seconds. Arms and racket then follow the animations alone.
- The other player is better: reaches further, goes for a ball again when the first plan was too slow, and makes fewer mistakes. On Hard and Pro the balls are faster, too. In this port, on Medium, most good serves were aces before. How it is on Windows has not been measured.
- A difficulty for beginners, Very Easy: slow balls that come to you and rather to the middle, many mistakes, and more room and time for your own strokes (`scripts/lib/tennis_levels.luau`). What you had chosen before stays chosen.
- The crowd starts with up to 20 people and asks for less room than before. The row Crowd goes from Empty to Many.
- The last ball settles the whole match at once: record, bet, prize money and the round of the Leonida Open. Stopping during the pictures after it changes nothing.
- The controls at a glance, in the match screen and between two points (`scripts/lib/tennis_help.luau`). C now switches the camera when you let go of it.
- After a stadium match that ends far away, by a teleport, another save or a switch of characters, nobody is moved to the entrance of the stadium any more.
- A player, a ball or a net that the game makes only after a match was called off is taken away.
- German: the mod follows the language of the game (`scripts/lib/tennis_words.luau`).

## Credits
Everything in the game itself is by JCdaLord, the 44 animation files and the scoreboards too. The recordings of hits, serves, slices and bounces are by jamesdrake89 and drivr3joe on Freesound (CC0). The font of the boards has its licence in `scripts/tennis_anyone/FONT-LICENSE.txt`.

## Build
`./build.sh` writes the mod to `dist/tennis-anyone`.

## Licences
- The mod by JCdaLord, and what this port changes in it: MIT, `LICENSE-TENNIS.txt`.
- `libtennis_anyone.so` links `crates/vise-bridge`, which is GPL-3.0-or-later (`LICENSE-GPL-3.0.txt`); its VISE headers are MIT, `LICENSE-VISE.txt`. The library as a whole is therefore under GPL-3.0-or-later.
- `crates/pengvin-mod`: MIT, `LICENSE-pengvin-mod.txt`.
