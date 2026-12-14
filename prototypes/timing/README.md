# Playback timing by ear

Throwaway Godot 4.7.2 listening test for [TabWith v1](https://github.com/bowenblyons/tabwith/issues/17). Keep this branch separate from main.

Run the Linux executable directly or run `godot --path .` from the imported project. To rebuild with the Linux export template installed, run `godot --headless --import` then `godot --headless --export-release Linux "$PWD/TabWithTiming.x86_64"`.

On Steam Deck, extract the archive in Desktop Mode, mark the executable as executable if needed and add it to Steam as a non-Steam game. Use the Gamepad layout and launch in Gaming Mode. Use wired headphones or speakers for both runs.

Press Space or A to start and stop. Use Left and Right on the keyboard or D-pad to cycle tempos. Escape or B quits. Each tempo change restarts the riff. Ignore the restart and listen for several loops.

- At 90 and 120 BPM learn the pattern. The hi-hat plays every sixteenth, with an accent every fourth hit. The kick syncopates and the snare hits beats two and four.
- At 150 and 180 BPM listen for unintended lurches, double attacks or dropouts. The guitar hammers on at the second sixteenth and slides up halfway through the Measure.
- Report each device, audio output, first distracting tempo and whether you could follow the idea. The screen reports output latency, which does not measure jitter.

A worker estimates the next audio mix from the mix clock, scheduling against absolute deadlines to avoid accumulating drift. Polyphonic voices still start on mix boundaries. The loop uses a fixed riff and simplified pitch changes. It does not exercise editor load.

## Samples

- [FreePats FSBS clean electric guitar](https://freepats.zenvoid.org/ElectricGuitar/clean-electric-guitar.html), bridge small, 2026-08-07, A2_s2_01, [CC0](https://creativecommons.org/publicdomain/zero/1.0/).
- [MuldjordKit](https://freepats.zenvoid.org/Percussion/acoustic-drum-kit.html), recorded by Lars Muldjord, assembled by roberto@zenvoid.org for FreePats, 2020-10-18, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). KdrumL 20, Snare1 45 and HihatClosed 20.

All four excerpts were trimmed, faded, mixed down to mono and encoded as 44.1 kHz Ogg Vorbis.
