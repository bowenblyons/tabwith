# Tab notation prior art: TabIt, TuxGuitar, Guitar Pro, ASCII and drum tabs

Researched 2026-12-01 for [ticket 04](../issues/04-tab-notation-prior-art.md). This file gives facts only. The Song domain model decision belongs to the human.

Confidence markers: **[verified]** means read in a primary source today. **[inference]** means my reasoning from those sources. **[uncertain]** means not confirmed.

Project terms follow [GLOSSARY.md](../../../GLOSSARY.md). "String" means a fretted string or a drum piece. Other programs' own words (space, beat, voice, measure) are kept when describing those programs.

---

## 0. Headline findings

1. **In TabIt, `*` means "stop string", not "sustain".** **[verified]** The note value `0x12` is "stop string (shown as `*` in TabIt)". `0x11` is mute, shown as `x`. ([tbt spec][spec]; [tbt-parser `tbt.h`][parser]: `MUTED = 0x11`, `STOPPED = 0x12`). TabIt lets notes ring by default ("Let notes ring", [TabIt 1.2 manual][doc12] §5.8), so a note sustains until the next event on that String. `*` is how you cut it off. **[inference]** This would explain remembering `*` as "sustain": it marks where a sustain ends. Confirm with the user before treating `*` as "hold" in TabWith.
2. **TabIt's grid has a fixed step: one column ("space") is one 16th note.** **[verified]** Bar lines are song-wide. Triplets and 32nds were added in 2.0 as per-track **alternate time regions**, where n spaces fill the time of m (triplet = 3:2). ([spec]; [TabIt revision history][dl])
3. **TuxGuitar and Guitar Pro use a different model, built on durations.** A Song holds shared measure headers (time signature, tempo, repeats) plus Tracks. Each Track holds one measure per header. A measure holds beats, and each beat (per voice) carries a duration and a tuplet ratio. Notes are (string, fret, effects). ([TuxGuitar source][tg])
4. **Drum tab has no single standard.** Row labels (HH, SD/SN, BD, CC, Rd, T1/T2, FT) and hit letters (`x` cymbal, `o` drum, `O` accent, `g` ghost, `f` flam, `#` choke) are common, but sources disagree, especially on open hi-hat. ([Wikipedia drum tablature][wp-drum])

---

## 1. TabIt (GTAB Software)

### Sources and what survives

- **[verified]** TabIt is by GTAB Software: DOS 1.0–1.2 (1996), Windows 1.x (1999–2000), Windows 2.0–2.03 (2.03 is the last). tabit.net is still live, with a 2.03 download, a FAQ (last updated 2007) and a full revision history. ([tabit.net][home]; [download/revision history][dl]; [archived what's new, 2000][whatsnew])
- **[verified]** The full **TabIt 1.2 DOS manual** (`TABIT.DOC`, 1996-11-15) survives on a 1997 shareware CD image. ([discmaster][doc12]) It is the main primary source for keys and symbols.
- **[verified]** A reverse-engineered **.tbt file-format spec** (CC BY-SA 4.0, based on TabIt 2.03) and a C++ parser give the 2.03 data model. ([spec]; [tbt-parser][parser]) These are third-party, not official.
- **[uncertain]** I did not read the Windows 2.03 help file, which has a "Keyboard Commands" topic. The installer sits behind a EULA that forbids reverse engineering, so I did not download or unpack it. Windows-era keys below come only from the revision history.

### Grid model

- **[verified]** "A space is a slice of notes at one instant of time. A space is typically one 1/16th note in TabIt." Each space has 20 internal slots: 8 String values, 8 per-String effects, 1 track effect, top/bottom text characters, and an effect value. ([spec] "Terminology", "Notes")
- **[verified]** The manual's ruler: long tick = beat (quarter note), medium tick = 8th, short tick = 16th. Default bar lines fall every 4 beats (4/4). File | New asks "how often, if at all, bar lines are created". ([doc12] §5.1)
- **[verified]** **Bars are just bar lines between spaces.** A bar's length changes by inserting or deleting spaces with bar lines moving too (Ctrl+Insert / Ctrl+Delete). "When inserting bar lines and repeat signs they will appear on all tracks." ([doc12] §5.3–5.4) In 2.03, bar lines are stored once per song, as spaces-until-next-bar plus flags for single/double/open repeat/close repeat and a repeat count. ([spec] "Bar Lines")
- **[inference]** So TabIt has no time signature object. Meter is implied by how many 16th spaces sit between bar lines.
- **[verified]** Triplets were not possible in 1.x (the 1996 manual lists "Triplets" as planned). 2.0-beta-1 added "alternate time regions, which allows you to create triplets, 32nd notes, and the like without having to resort to tempo changes". ([doc12] App. C; [dl]) Each per-track region stores a numerator and denominator per space ("for triplets, this is 2 … 3"). Bar lines are counted "as if there are NO Alternate Time Regions", and regions are "made to match the spaces in Bar Lines". ([spec]) **[inference]** Every track keeps the same number of plain 16th spaces, and a region squeezes n columns into m columns' worth of time. The parser author checked that "all tracks have the same number of spaces, accounting for alternate time regions". ([journal][journal])
- **[verified]** Entering a value: "If you type another number at that same space, it will be added to the previous number. For example, entering 1 and then 0 will cause 10." Space or `-` clears the value back to a dash. ([doc12] §5.1) The highest value is 99. ([spec])
- **[verified]** Insert pushes all notes (not bar lines) forward one space; Delete pulls them back. Holding Ctrl moves bar lines too. ([doc12] §5.3)
- **[verified]** Optional lines of free text above and below the staff, for lyrics, chord names and remarks, toggled per track (Track | Blank Lines). ([doc12] §5.1, §5.8; slots 17–18 in [spec])

### Limits and track model (2.03)

- **[verified]** Up to 15 tracks, 32000 spaces per track, 8 strings per track, values up to 99, tempo 30–500 BPM, repeat count up to 255. ([spec] "Sizes of things"; the 1.2 manual allowed 4 tracks, 4–6 strings, repeats of 1–15)
- **[verified]** Per-track metadata: string count, tuning as a per-string offset from standard ("difference in standard tuning for each string"), transpose in half steps, MIDI program/bank/channel, volume, pan, reverb, chorus, a "Dont Let Notes Ring" flag, a drum flag, and "display MIDI note numbers". ([spec] "Metadata") The 1.2 tuning dialog moves each string up or down in half steps and offers preset tunings. ([doc12] §5.8)
- **[verified]** Let ring: when the flag is off, "each string rings independently until the next event on THAT string, like a real guitar". When on, "each string rings until the next event on ANY string". A muted (`x`) value "plays for a 1/64 of a second". ([spec])
- **[verified]** Track effects sit on a space and apply from there: stroke down/up, tempo change, instrument change, volume, pan, chorus, reverb, and (2.0+) modulation and pitch bend (±2400 cents). 2.0 allows several track effects on one space, shown as `+`. ([spec]; [dl])

### Technique symbols (TabIt)

**[verified]** These come from the 1.2 manual §5.6 and the 2.03 effect slot table in [spec]. TabIt places each effect character **before** or **after** the value, or **around** it. The manual: "when you enter an h (hammer on) on a 0 it will display h0, and if you enter ~ (vibrato) on a 0 it will display 0~."

| Key | Meaning | Rendered | Where |
|---|---|---|---|
| `h` | hammer on | `10h12` | before target note |
| `p` | pull off | `3p0` | before |
| `/` | slide up | `2/3` | before |
| `\` | slide down | `12\10` | before |
| `b` | bend to | `3b5` | before |
| `^` | bend up a half step | `3^` | after |
| `r` | release bend | `r3` | before |
| `~` | vibrato | `3~` | after |
| `t` | tap | `t3` | before |
| `(` | soft note | `(3)` | around |
| `<` | harmonic | `<11>` | around |
| `{` | tremolo | `{5}` | around |
| `w` | whammy bar bend | `5w3` | before |
| `s` | slap (2.03 only; not in 1.2 manual) | — | [spec] |
| `x` | muted string (a String *value*, not an effect) | `x` | in place of a number |
| `*` | stop string, ends a ringing note (a String *value*) | `*` | in place of a number |

- **[verified]** Effects are one per String per space: each space has one effect slot per String. ([spec])
- **[inference]** Note the model: a Cell holds one value (fret 0–99, `x` or `*`) plus at most one technique. The slide/hammer/bend sits on the *target* note, and the source note is simply the previous value on that String.

### Keyboard bindings (TabIt 1.2 DOS manual, plus 2.x revision history)

**[verified]** ([doc12] §4.2, 5.2–5.5, 6.2; [dl])

| Key | Action |
|---|---|
| Arrows | Move cursor (scrolls horizontally) |
| Ctrl+Left/Right | Move one bar |
| Ctrl+Home / Ctrl+End | First bar / last note |
| PgUp / PgDn | Previous / next track |
| 0–9 | Enter fret; a second digit appends (1, 0 → 10) |
| Space or `-` | Clear Cell back to dash |
| Insert / Delete | Push / pull notes one space (bar lines stay) |
| Ctrl+Insert / Ctrl+Delete | Same, but bar lines move (resizes bar) |
| `\|` | Toggle bar line (1.x: after cursor; 2.0: before cursor) |
| Ctrl+K | Staff break (double bar; forces a new line on export) |
| Ctrl+S / Ctrl+R | Repeat start / repeat end (asks for count) |
| F10 | Toggle selection marking |
| Ctrl+C / Ctrl+V | Copy / paste (paste overwrites, never inserts; no Cut in 1.2) |
| F5 / F6 / F8 | Play current track / play all tracks / stop |
| F3 | File Open |
| Ctrl+Up / Ctrl+Down | (Win 1.25+) Move note up/down a String; 2.02 moves effects too |
| Ctrl+Backspace | (Win 2.0) Clear track effects on space/selection |
| Ctrl+Alt+Left/Right | (Win 2.02) Previous/next staff break |
| Shift+Insert / Ctrl+Shift+Insert | (Win 2.0) insert variants that grow the song instead of pushing notes off the end |

### Drums in TabIt

- **[verified]** Drum tracks arrived in Windows 1.3 (Feb 2000): "the long-awaited drum track feature". ([whatsnew]) The site says "Up to 47 different drums to augment tabs". ([home])
- **[verified]** In the file, a drum track is an ordinary track with a drum flag. Values on drum tracks "may have higher numbers than the usual number of frets", and the parser sets the highest note to 99 for old 6-string drum tracks. MIDI channel 9 (0-based) is reserved for drums. ([spec]; [internal notes][inotes]; [midi.cpp][parser])
- **[uncertain]** I could not confirm how TabIt maps drum rows to drum sounds. MIDI pitch is computed as value + per-string tuning offset + open-string base for every track ([midi.cpp][parser] `computeMidiNoteOffsetArrays`), and "47 drums" matches GM percussion keys 35–81. **[inference]** TabIt drum rows are probably Strings whose tuning selects a GM drum, with the typed number giving the drum. Rows are not labelled HH/SD/BD with `x`/`o`. The 2.03 help file would settle this.
- **[inference]** Drum tracks share the same 16th-space grid and song-wide bar lines as string tracks, so drum and guitar columns line up one to one.

---

## 2. TuxGuitar (open source, LGPL) song model

Source: `common/TuxGuitar-lib/src/main/java/app/tuxguitar/song/models/` in [helge17/tuxguitar][tg] (current master, read today). **[verified]** for every field listed.

```
TGSong      name, artist, album, author, ..., tracks[], measureHeaders[], channels[]
TGMeasureHeader  number, start, timeSignature, tempo, marker, repeatOpen,
                 repeatAlternative, repeatClose, tripletFeel(none/8th/16th), lineBreak
TGTrack     number, name, strings[TGString], measures[], channelId, offset(-24..24),
            maxFret (default 29), color, lyrics, solo, mute      (1..25 strings)
TGString    number, value (MIDI pitch of open string)
TGMeasure   header -> TGMeasureHeader, clef, keySignature, beats[]
TGBeat      start, chord, text, voices[2], stroke, pickStroke
TGVoice     duration: TGDuration, notes[], direction, empty
TGDuration  value in {1,2,4,8,16,32,64}, dotted, doubleDotted, divisionType
TGDivisionType  enters:times in {1:1, 3:2, 5:4, 6:4, 7:4, 9:8, 10:8, 11:8, 12:8, 13:8}
TGTimeSignature numerator, denominator (a TGDuration)
TGNote      value (fret), velocity, string, tiedNote, effect: TGNoteEffect
TGNoteEffect bend, tremoloBar, harmonic, grace, trill, tremoloPicking (objects),
            vibrato, deadNote, slide, hammer, ghostNote, accentuatedNote,
            heavyAccentuatedNote, palmMute, staccato, tapping, slapping, popping,
            fadeIn, letRing (booleans)
TGChannel   bank, program, volume, balance, chorus, reverb, ...; percussion = bank 128,
            default channel 9
```

- **Measures are split in two.** The time signature, tempo, repeats and triplet feel live on a **shared** `TGMeasureHeader`. Each track has its own `TGMeasure` that points at the header. So meter and tempo are per bar and song-wide, never per track.
- **Durations, not a grid.** A beat's position is `start` in ticks. `QUARTER_TIME = 960` ticks is now marked "legacy … exposed to rounding errors for some time divisions (tuplets)". A newer `preciseStart` uses `WHOLE_PRECISE_DURATION` = lcm(64, all tuplet "enters") × 4, "to make sure computation of durations is performed on integers for all supported tuplets". **[inference]** Even mature editors were caught out by integer ticks plus tuplets. Rational or LCM-based time avoids that.
- **Tuplets are per beat.** Each duration carries an enters:times ratio (3:2 triplet up to 13:8). No nested tuplets.
- **Chords:** one beat per voice holds a list of notes, one per string. Two voices per beat.
- **Percussion:** a track counts as percussion when its channel uses bank 128. Its strings are "arbitrary values (meaningless) for percussion tracks" (pitch 1–100). **[inference]** Here a note's `value` is the GM drum key, not a fret.
- **Per-track tuning:** a list of string MIDI pitches plus an `offset` (transpose) and `maxFret`. Named presets live in `TGTuning` (name, values[]).

## 3. Guitar Pro 8 (commercial)

From the official [GP8 user guide][gp-docs]. **[verified]** unless marked.

- **Bars are shared across tracks.** "Each track in Guitar Pro starts with at least one bar, synchronized across all tracks." A bar "shares the same time signature and key signature as bars on tracks T1, T2, and the other tracks." "A repeat sign applied to a bar affects all tracks." ([gp-bars])
- **Bar fill checks:** bars that are too short or too long are shown in red, an incomplete bar "is automatically completed with a duration matching the previous note value", and "the cursor automatically moves to the next bar once the current bar reaches the limit defined by its time signature." ([gp-bars])
- **Tuplets:** a triplet tool, plus "divisions from 2 to 13 notes, or an n:m ratio where n notes replace m notes", and **nested tuplets** (for example quintuplets inside a triplet). ([gp-tuplet])
- **Voices:** "Each track in Guitar Pro 8 has four voices: one main voice and three secondary voices." ([gp-voices])
- **Tuning:** per track, "between 3 and 10 strings", tunings come from a library or are saved by the user, plus capo and partial capo. ([gp-tuning])
- **Entry:** `+`/`-` change duration, and "A short delay allows entering two-digit fret numbers." ([gp-input]) **[inference]** This is a timer-based answer to the problem TabIt solved by appending digits.
- **Drums:** drum tab uses "the MIDI mapping for each element". Elements are GM-style MIDI numbers 27–87 (36 kick, 38 snare, 42 closed HH, 46 open HH, ...). Articulations such as open, half-open and closed hi-hat are "indicated on the same line" and picked with number-pad keys. A Drum View lets you pick kit pieces per beat. ([gp-drums])
- **[uncertain]** I did not confirm GP8's shortest duration (GP traditionally offers down to a 64th; TuxGuitar mirrors GP and stops at 64th) or its time signature limits.

## 4. Common ASCII tab technique symbols

The classic reference is Howard Wright's *Guide to Tab Notation* (rec.music.makers.guitar.tablature, last updated 18 April 1995). ([Wright][wright]) Wikipedia's table is broader. ([wp-tab]) Both say conventions vary.

| Symbol | Meaning | Sources | Notes |
|---|---|---|---|
| `h` | hammer-on | Wright, WP, TabIt | |
| `p` | pull-off | Wright, WP, TabIt | in bass tab, `p` under the staff can mean "pop" (Wright) |
| `b` | bend up (`7b9` = bend to the pitch of fret 9; also `7b(9)`) | Wright, WP, TabIt | |
| `r` | release bend (`7b9r7`) | Wright, WP, TabIt | TabIt puts `r` before the note: `r3` |
| `/` `\` | slide up / down | Wright, WP, TabIt | |
| `s` | slide (legato), or slap in bass tab | Wright, WP | TabIt 2.03 `s` = slap |
| `v` or `~` | vibrato | Wright, WP | TabIt uses `~` |
| `t` / `T` | tap | Wright, WP, TabIt | |
| `x` | muted / dead note | Wright, WP, TabIt | |
| `<n>` | natural harmonic | Wright, TabIt | **conflict:** WP lists `<>` as volume swell and `*` as natural harmonic |
| `[n]` | artificial harmonic | WP | |
| `(n)` | ghost / optional / grace note | Wright, TabIt ("soft") | |
| `PM` (or `_` / `.` dashes above) | palm mute, written as a span above the staff | WP | not in Wright 1995 or TabIt |
| `tr` | trill | WP | |
| `TP` | tremolo picking | WP | TabIt uses `{n}` for tremolo |
| `=` | hold bend | WP | |
| `\n/`, `\n`, `n/` | whammy dip / down / up | WP | TabIt uses `w` |
| `*` | natural harmonic (WP) / **stop string (TabIt)** | WP, TabIt | **conflict**, see §0.1 |

- **[verified]** Rhythm in ASCII tab is only implied by spacing. Optional duration letters can go above the staff (W/H/Q/E, `.` dotted, `-` tied; Wright suggests `q`, `e`, and `t` for triplet quarter), as can a count line such as `1 + 2 + …` with `d`/`u` strums. ([Wright][wright]; [wp-tab])
- **[inference]** PM, let ring and tremolo picking work as **spans over several Cells**, not effects on one Cell.

## 5. Drum tab conventions

Source: [Wikipedia, Drum tablature][wp-drum] (it says symbols "may vary"). For cross-checking, see the [Wikibooks tablature/drums][wb-drum] and [onlinedrummer drum key][od-key] legends, which I did not read in full.

- **Row labels (common):** `CC` crash, `Rd`/`RD` ride, `HH` hi-hat, `SN`/`SD` snare, `T1`/`T2` high/mid tom, `FT` floor tom, `BD` bass drum, `Hf`/`FH` hi-hat foot. Short forms (`C`, `H`, `S`, `B`) are common too. Tabs only include the rows a section uses.
- **Cymbal hits:** `x` normal, `X` loose hi-hat or hard crash, `o` open hi-hat, `#` choke, `b` ride bell, plus `s` splash and `c` china as row or hit letters.
- **Drum hits:** `o` normal, `O` accent, `g` ghost, `f` flam, `d` drag, `b`/`B` one-handed roll, `@` rim.
- **Open hi-hat is the least consistent.** Some sources use `o` on the HH row, others use separate rows. ([wp-drum]; secondary guides in search results)
- **Timing:** one character column per subdivision, with a count line underneath (`1 + 2 + 3 + 4 +` for 8ths, `1e+a2e+a…` for 16ths). Bar lines are `|`. Example: `HH|x-x-x-x-x-x-x-x-|`, `SN|----o-------o---|`, `BD|o-------o-------|`.
- **Lining up with string tabs:** **[inference]** There is no written standard. In practice, and in TabIt (shared 16th grid, song-wide bar lines), a column means the same moment on every Track. So drum and guitar Tracks line up when they share the column-to-time mapping. In TuxGuitar and Guitar Pro, alignment comes from shared measure headers plus durations, not from columns.

---

## 6. Implications for the Song domain model (facts to weigh, not decisions)

- **Time division:** TabIt uses a fixed 16th grid plus per-track n:m regions. TuxGuitar and GP use a duration per beat plus a tuplet ratio. The TabIt feel (cursor on a grid, Insert pushes columns) maps most directly onto a column grid. Tuplets, and resolutions finer than a 16th, then need either regions or a finer base grid. **[inference]**
- **Bars and time signatures** are song-wide in all three programs. Per-bar meter lives on a shared header (TuxGuitar/GP), or meter is simply bar-line spacing (TabIt).
- **Tunings** are per Track in all three: a MIDI pitch per String (TuxGuitar), an offset per String from standard (TabIt), or a preset library plus capo (GP).
- **Cell content:** a value (fret 0–99, mute `x`, stop `*`) plus at most one technique (TabIt). Or a note with a set of boolean and parameterised effects (TuxGuitar). Some techniques (PM, let ring, tremolo picking, track effects) are spans or events, not per-Cell.
- **Drums:** every program examined stores drum hits as GM percussion keys. Mapping "drum String plus hit letter" (TabIt-style ASCII) to a GM key plus articulation is TabWith's own choice to make.

---

[doc12]: https://discmaster.textfiles.com/view/2848/Software%20of%20the%20Month%20Club%201997%20March.iso/pc/dos/lg/tabit/tabit.doc "TabIt 1.2 DOS manual, 1996"
[home]: https://www.tabit.net/
[dl]: https://www.tabit.net/download.htm
[whatsnew]: http://web.archive.org/web/20001114232500/http://www.tabit.net:80/whatsnew.htm
[spec]: https://github.com/bostick/tabit-file-format/blob/main/description/tabit-file-format-description.md
[inotes]: https://github.com/bostick/tabit-file-format/blob/main/internal-notes/internal-notes.md
[journal]: https://github.com/bostick/tabit-file-format/blob/main/journal.md
[parser]: https://github.com/bostick/tbt-parser
[tg]: https://github.com/helge17/tuxguitar/tree/master/common/TuxGuitar-lib/src/main/java/app/tuxguitar/song/models
[gp-docs]: https://www.guitar-pro.com/docs/gp8/basics/intro
[gp-bars]: https://www.guitar-pro.com/docs/gp8/score/bars
[gp-tuplet]: https://www.guitar-pro.com/docs/gp8/score/note/tuplet
[gp-voices]: https://www.guitar-pro.com/docs/gp8/score/voices
[gp-tuning]: https://www.guitar-pro.com/docs/gp8/score/track-settings/track-tuning
[gp-input]: https://www.guitar-pro.com/docs/gp8/score/note/note-input
[gp-drums]: https://www.guitar-pro.com/docs/gp8/score/drums
[wright]: https://www.oocities.org/yesmusic/whatistab.htm "Howard Wright, The Guide to Tab Notation, 1995 (mirror)"
[wp-tab]: https://en.wikipedia.org/wiki/Guitar_tab
[wp-drum]: https://en.wikipedia.org/wiki/Drum_tablature
[wb-drum]: https://en.wikibooks.org/wiki/Tablature/Drums
[od-key]: https://www.onlinedrummer.com/drum-key/
