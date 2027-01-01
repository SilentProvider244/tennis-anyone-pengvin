# Tennis, Anyone? (PengVIn port)

This is a **port** of the mod [Tennis, Anyone?](https://github.com/JCdaLord/tennis-anyone) 0.1.1 by **JCdaLord** (MIT) to native Linux with PengVIn. The game, the strokes, the sounds and the court are the author's work. The port adds the native wrapper, one fix and German words. Please report problems with the port here, not to JCdaLord.

## Play
Needs the VISE mod (1.0.0 or newer) in PengVIn. Press **T**, or step into the yellow circle at a court, and pick opponent, sets, difficulty and time of day.

## Changed in the port
- Wrapped as a native PengVIn mod that hands its script and models to VISE.
- `TASK_SMART_FLEE_PED` does not exist in game version 1.0.2.1; replaced by `TASK_FLEE_PED`.
- German: the mod follows the language of the game (`scripts/lib/tennis_words.luau`).

## Credits
Everything in the game itself is by JCdaLord, the 44 animation files and the scoreboards too. The recordings of hits, serves, slices and bounces are by jamesdrake89 and drivr3joe on Freesound (CC0). The font of the boards has its licence in `scripts/tennis_anyone/FONT-LICENSE.txt`.

## Build
`./build.sh` writes the mod to `dist/tennis-anyone`.

## Licences
- The mod by JCdaLord, and what this port changes in it: MIT, `LICENSE-TENNIS.txt`.
- `libtennis_anyone.so` links `crates/vise-bridge`, which is GPL-3.0-or-later (`LICENSE-GPL-3.0.txt`); its VISE headers are MIT, `LICENSE-VISE.txt`. The library as a whole is therefore under GPL-3.0-or-later.
- `crates/pengvin-mod`: MIT, `LICENSE-pengvin-mod.txt`.
