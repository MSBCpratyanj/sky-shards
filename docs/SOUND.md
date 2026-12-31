# Sound

Everything that is heard was calculated by a Python program in this repository. Nothing was recorded or downloaded.

## How it works

| File | What it does |
| --- | --- |
| `data/sounds.json` | which files a sound has, how loud it is, how far it carries |
| `scripts/sound/sound.gd` | plays sounds, listens to the rest of the game, sets the volumes |
| `scripts/sound/surroundings.gd` | wind, rain, thunder, birds; the nearest fire, stream, waterfall and machine |
| `scripts/sound/voices.gd` | calls and steps of creatures |
| `scripts/sound/music.gd` | chooses the track, fades, pauses, melodies |
| `tools/assets/make_sounds.py` | makes all WAV files; `tools/assets/sound_kit.py` holds its instruments |

`main.sound` is created last. Two calls are enough for everything:

```gdscript
main.sound.play("strike", at)          # once; without a place it is the same everywhere
main.sound.hold("beam", 1.0, at)       # a loop, until hold("beam", 0.0) lets it fade
```

Other systems do not have to call them. `sound.gd` connects to their signals, and where there is none (glider, hook,
weapons, harvest beam, open pages, creatures) it looks at their state.

Attacks are found by the jump of `_rest` in `weapons.gd`. To be independent of that name, `attack()` there can begin with
`if main.sound: main.sound.attack(id, shots_left(id) == 0)`; from the first such call on, `_rest` is not looked at.

**Voices.** 10 players for sounds without a place and 20 for sounds in the world are made at the start and used again and
again. If all are busy, the oldest of the least important ones (`rank`) stops. Loops and music have their own players.

**Buses.** Music, Effects, Ambience and Interface lead into Master, which has a limiter at -1 dB. The volumes are on the
Audio page of the menu and are kept with the graphics settings (`SOUND` in `gfx.gd`).

**Tests are mute.** `silent()` in `sound.gd` is true for `--script`, `--out`, `--bench` and when tests save. Everything is
still played, so that tests can check it with `signal played(id, at)`.

**Music.** A track is a bed of chords that repeats, and melodies that begin on a bar. After 2 to 4 rounds there is a pause of
one to three minutes. `danger` and `guardian` (`"rounds": [0, 0]`) begin at once and stay as long as they are needed.

## Entries of `data/sounds.json`

`"sounds"`: `files` (below `assets/audio`, one is chosen at random, never the same twice), `volume` in dB, `pitch` from and
to, `distance` in metres (0 = no place), `bus`, `gap` (least seconds between two), `most` (at the same time), `rank`
(higher = more important), `loop`.

- `"weapons"`: the sound of a weapon by its id, or else by its `pose` in `weapons.json`. `delay` waits for the `wait` of the
  weapon. A new weapon with a known pose needs no entry.
- `"voices"`: how each species sounds, read by `make_sounds.py`. `kind` is one of `KINDS` there, `pitch` is in Hz.
- `"voice"`: volume and distance of all voices.
- `"notices"`: the sound of the large cards. `"good_news"`: messages with these words are not the sound for "not possible".

## Replace a sound

Put another WAV file with the same name into `assets/audio`. Do not run `make_sounds.py` for that name afterwards, it would
write its own again. A loop needs loop points in the file, or `edit/loop_mode=2` in its `.import` file.

## Add a sound

1. Write a function in `tools/assets/make_sounds.py`:

   ```python
   @sound("bell", count=2)          # bell_1.wav and bell_2.wav in assets/audio/effects
   def bell(r, i):
       return glass(midi(76 + i), SR)
   ```

2. `python tools/assets/make_sounds.py bell` (needs Python 3 with numpy). It makes the loudness equal to the others and checks for
   clipping, clicks, gaps in loops. The same program always gives the same files.
3. `python tools/assets/make_sounds.py --pictures=FOLDER bell` draws the wave and the frequencies (needs Pillow).
4. Import: `godot --headless --path . --import`, and keep the `.import` file.
5. Add an entry to `"sounds"` and play it.

A new species needs an entry in `"voices"`; then run `python tools/assets/make_sounds.py voice_ID`.

## Checks

- `tests/test_sound.gd`: files, loops, every species has a voice, volumes, voice limit, events, 100 s without leftovers.
- `tests/record_mix.gd`: writes a walk, a fight, music, night and storm as WAV files without a sound from the speakers.
- `python tools/assets/make_sounds.py --check`: a table with length, peak and loudness of each file.

These checks measure. They cannot say whether something is pleasant: that needs ears.
