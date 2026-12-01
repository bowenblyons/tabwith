# Instrument playback in Godot 4.7

Research for ticket [02 Instrument playback in Godot](../issues/02-instrument-playback-in-godot.md). Researched 2026-12-01. Repo metadata (stars, last push, releases) came from the GitHub / Bitbucket REST APIs on that date.

Question: what are the realistic ways to play back guitar, bass and drum Tracks in Godot 4.7 on Linux, Windows, macOS universal and Steam Deck?

---

## 1. What Godot 4.7 itself provides

Godot has **no built-in SoundFont/MIDI synth**. It does have these building blocks:

| Building block | What it does | Source |
|---|---|---|
| `AudioStreamPolyphonic` + `AudioStreamPlaybackPolyphonic` | One player, up to `polyphony` (default 32) voices. `play_stream(stream, from_offset, volume_db, pitch_scale, playback_type, bus) -> id`, plus per-voice `set_stream_pitch_scale`, `set_stream_volume` and `stop_stream`. The docs say "Playback starts immediately". There is no start-at-time parameter. | [AudioStreamPlaybackPolyphonic](https://docs.godotengine.org/en/latest/classes/class_audiostreamplaybackpolyphonic.html), [AudioStreamPolyphonic](https://docs.godotengine.org/en/latest/classes/class_audiostreampolyphonic.html) |
| `AudioStreamGenerator` | You push PCM frames from a script. The docs say "this class is best used from C# or from a compiled language via GDExtension". `buffer_length` defaults to 0.5 s. | [AudioStreamGenerator](https://docs.godotengine.org/en/latest/classes/class_audiostreamgenerator.html) |
| Custom `AudioStreamPlayback` (GDExtension, e.g. `AudioStreamPlaybackResampled._mix_resampled`) | Renders audio on the audio thread itself. This is the path a sample-accurate synth/sampler uses (godot-adaptive-midi does this). | [godot-adaptive-midi README](https://github.com/matteo411/godot-adaptive-midi) |
| Timing helpers | `AudioServer.get_time_to_next_mix()`, `get_time_since_last_mix()` and `get_output_latency()`. | [Sync the gameplay with audio and music](https://docs.godotengine.org/en/latest/tutorials/audio/sync_with_audio.html) |

### Timing facts (scheduling, latency, jitter)

- **Mix block is hard-coded to 512 frames.** In `servers/audio/audio_server.cpp` (`master`), `AudioServer::init()` sets `buffer_size = 512;`. The comment there says this "limits audio latency to an absolute minimum of 11ms with default mix rate". That is about 11.6 ms at 44.1 kHz and about 10.7 ms at 48 kHz. ([source](https://github.com/godotengine/godot/blob/master/servers/audio/audio_server.cpp))
- **Driver output latency** defaults to `audio/driver/output_latency = 15` ms, and `mix_rate = 44100`. ([ProjectSettings](https://docs.godotengine.org/en/latest/classes/class_projectsettings.html))
- **Godot docs on sync:** "Audio is mixed in chunks (not continuously)". The playback position "is not that useful as-is". The hardware clock drifts from the system clock, and the hardware-clock method is "a bit jittery". ([sync_with_audio](https://docs.godotengine.org/en/latest/tutorials/audio/sync_with_audio.html))
- **No scheduled/sample-accurate `play()` in 4.7.** Two attempts exist:
  - Proposal [godot-proposals#1151](https://github.com/godotengine/godot-proposals/issues/1151) ("Add an absolute time (DSP time) feature…") is still open.
  - PR [godot#105510](https://github.com/godotengine/godot/pull/105510) was closed unmerged.
  - Its successor PR [godot#107226](https://github.com/godotengine/godot/pull/107226) ("Implement audio absolute time (DSP time) and scheduled play", which adds `ScheduledAudioStreamPlayer` nodes) is **still open**, milestone `4.x`, last updated 2026-11-14. Do not plan on it.
- **What this means.** If you trigger a note by calling `play()` / `play_stream()` from `_process`, the start is quantised twice: once to the game frame (about 16.7 ms at 60 fps) and again to the next 512-frame mix block (about 11 ms). Expect timing jitter of roughly **10–25 ms per note**. That is audible on tight drum patterns ("not locked-in") but is arguably fine for "good enough to hear the idea". *(Inference from the facts above, not measured.)*
- **The fix is to render on the audio thread with your own event queue.** That means a GDExtension (or possibly C#) `AudioStreamPlayback` that knows the sample position and starts each voice at the exact sample. All the serious SoundFont GDExtensions below do this, either:
  - by pushing into a buffer with timestamps (soundfont-godot: "Sample-accurate playback API to schedule events at precise times"), or
  - by mixing directly on the audio thread (godot-adaptive-midi).
- arlez80's pure-GDScript player dispatches MIDI events from `_process()` (`MidiPlayer.gd`, `func _process(delta)` → `_process_track()`). It therefore has the frame-quantised timing described above, and its own tracker has an issue titled "Low FPS causes inaccurate playing" ([bitbucket #68](https://bitbucket.org/arlez80/godot-midi-player/issues/68/low-fps-causes-inaccurate-playing); I could not read its body through the API).
- **Steam Deck** is Linux x86_64, so it uses the same Linux export (PulseAudio driver, served by PipeWire on SteamOS). I found no Deck-specific audio caveat in primary sources. *(Uncertain: not tested.)*

---

## 2. SoundFont players for Godot 4

There are two native synth engines underneath almost everything:

- **FluidSynth.** LGPL-2.1, very active: v2.6.3 released 2026-11-22, about 2.5k stars ([repo](https://github.com/FluidSynth/fluidsynth)). It is the reference-quality SF2 implementation: full modulators, legato/portamento modes (`fluid_synth_set_basic_channel`, legato modes in `synth.h`) and pitch-wheel sensitivity (`fluid_synth_pitch_wheel_sens`).
- **TinySoundFont (tsf.h).** MIT, single header, last commit 2026-11-16, about 900 stars, no tagged releases ([repo](https://github.com/schellingb/TinySoundFont)). It has per-channel pitch wheel and pitch range (`tsf_channel_set_pitchwheel`, `tsf_channel_set_pitchrange`) and sustain. It has **no SF2 modulator support**. GeneralUser GS's author rates TinySoundFont "Poor: Currently out of spec in crucial ways, no modulator support" ([GeneralUser GS docs](https://github.com/mrbumpy409/GeneralUser-GS/blob/main/documentation/README.md)).

### Godot integrations

| Project | Engine | Godot | Platforms (per README) | License | Activity | Notes |
|---|---|---|---|---|---|---|
| [arlez80/godot-midi-player-g4](https://bitbucket.org/arlez80/godot-midi-player-g4) ([GitHub mirror](https://github.com/arlez80/godot-midi-player-g4)) | Pure GDScript SF2 parser. Each voice is an `AudioStreamPlayer` (`AudioStreamPlayerADSR`), with `pitch_scale` used for pitch/bend. | "4.2 later" | All platforms (no native code) | MIT | Last commit 2025-12-10. Long-lived (Godot 3 version existed earlier). About 5 stars on the mirror. | No native build is needed, but timing is frame-quantised and ADSR runs per frame. It supports pitch bend + RPN bend sensitivity and MIDI input. Not verified on 4.7. |
| [nwhitehead (now amberwhitehead)/soundfont-godot](https://github.com/amberwhitehead/soundfont-godot) | TinySoundFont (vendored `src/tsf`) | 4.x (2024-era godot-cpp) | Prebuilt Linux x86_64, Windows x86_64, "MacOS" | MIT (NOTICE file; GitHub detects none) | **Stale**: last commit 2024-03-23, no GitHub releases, 9 stars | Best-documented timing model. `note_on(time, preset, key, vel)`, `get_time()`, scheduling ahead of time from `_physics_process`. Default 0.1 s generator buffer, and the README recommends leaving at least 20 ms of buffer. |
| [matteo411/godot-adaptive-midi](https://github.com/matteo411/godot-adaptive-midi) | TinySoundFont, rendered on the audio thread (`_mix_resampled`), lock-free queue | 4.5+ | Builds for linux/android/ios/macos (scons). Windows is not mentioned in the README. | MIT | **Brand new**: created 2026-10-20, 0 stars, no releases | Built for game music (layers, sections, stings). Its architecture is the right one, but the API is song-oriented, not note-oriented. |
| [howhow2315/godot-fluidsynth](https://github.com/howhow2315/godot-fluidsynth) | FluidSynth | "4.3+ (4.7)" | Linux and Windows "tested: success"; macOS "builds, untested"; Android fails | MIT (wrapper); FluidSynth is LGPL-2.1 | **Very young**: created 2026-09-25, v0.1.2 on 2026-10-14, last push 2026-11-22, 0 stars | The README admits rushed code ("mass local hotfixing"), has an "ai disclosure", and lists chorus controls as non-working. SF3 is unsupported on Windows. |
| [kenyonxu/clef](https://github.com/kenyonxu/clef) | GDScript SF2 synth on an `AudioStreamPlayer` pool (credits arlez80's design) | 4.6+ | All platforms (GDScript) | MIT | v1.0.0 2026-05-28, last push 2026-06-16, 24 stars | Plays MIDI resources, with pitch bend ±2 semitones and CC. The README is mostly Chinese and the project is bundled with an LLM-composition toolchain. Its README calls GeneralUser GS "CC BY 3.0", which is **wrong** (see §4). |
| [pattlebass/fluidsynth-gdextension](https://github.com/pattlebass/fluidsynth-gdextension) | FluidSynth | ? | ? | Unlicense | "Experimental", last push 2026-09-14, 0 stars | Not evaluated in depth. |
| [johnawerner/godot_fluidsynth_node](https://github.com/johnawerner/godot_fluidsynth_node) | FluidSynth | ? | ? | LGPL-2.1 | Last push 2024-11-27, 0 stars | Not evaluated in depth. |
| [nonameentername/godot-fluidsynth](https://github.com/nonameentername/godot-fluidsynth) | FluidSynth | 4.x | ? | **No license** (all rights reserved by default) | Last push 2023-10-16 | Unusable without a license. |

**Maturity verdict.** No Godot SoundFont addon is both mature and maintained.
- The arlez80 player is the longest-lived, but its timing is frame-quantised.
- The native ones are either stale (soundfont-godot), days-to-weeks old with zero users (adaptive-midi, godot-fluidsynth), or unlicensed.
- The engines underneath are mature: FluidSynth (very active) and TinySoundFont (maintained, but simpler).
- Realistically, the SoundFont route means **writing or forking a thin GDExtension of your own** around FluidSynth or TinySoundFont, using soundfont-godot or adaptive-midi as MIT-licensed reference code.

**Platform and packaging notes for native options:**
- A GDExtension needs a binary per target: Linux x86_64 (which also covers Steam Deck), Windows x86_64, and a macOS universal (arm64+x86_64) dylib/framework.
- `.gdextension` supports `compatibility_minimum` (4.1+) and `compatibility_maximum` (4.3+) ([docs](https://docs.godotengine.org/en/stable/engine_details/engine_api/gdextension/gdextension_file.html)).
- TinySoundFont has no dependencies, so it is trivial to build universal.
- FluidSynth has dependencies (glib historically, plus optional libsndfile and OpenMP; the howhow2315 README mentions "fix openmp fluidsynth cmake deps"), so it is more work per platform. *(Inference.)*

**FluidSynth LGPL-2.1 for a public/Steam release.** It is fine if FluidSynth ships as a separate, replaceable shared library, with the license text included and the source offered. Static linking adds relinking obligations. *(Standard LGPL reading, not legal advice.)* TinySoundFont (MIT) avoids this question entirely.

---

## 3. Sample-set approach

**How it works.** For guitar/bass, use one sample per N semitones per String type, and reach in-between frets by repitching (`pitch_scale = 2^(semitones/12)`). For drums, use one sample (or a few velocity/round-robin layers) per drum String. Play them through `AudioStreamPolyphonic` (one per Track) or a pool of `AudioStreamPlayer`s.

- **Pros:**
  - Pure GDScript, so no native builds for 4 targets.
  - Every Instrument is "just data" (a sample map file plus WAV/OGG files), which fits the map's "adding an instrument should be just data" goal.
  - Drum Strings map 1:1 to samples.
- **Cons:**
  - Timing (§1): `play_stream()` has no start time, so notes land on frame + mix-block boundaries, with about 10–25 ms jitter. The only fix is the same thing a SoundFont GDExtension does: your own `AudioStreamPlayback` with a sample-accurate event queue. At that point you are writing a small sampler, and you might as well use SF2/SFZ.
  - Partial mitigation in GDScript: schedule from a look-ahead clock using `get_time_since_last_mix()` / `get_output_latency()`, and use `from_offset` to skip into a sample that is late. This trims attacks and cannot delay early notes. *(Inference; unverified.)*
- **Envelope.** `stop_stream()` gets Godot's built-in 64-frame fade-out (`LOOKAHEAD_BUFFER_SIZE == 64` in `audio_server.cpp`), so cutting a note won't click. A real release tail or ADSR needs per-frame volume ramps via `set_stream_volume()`, which are frame-quantised.

**Hybrid option.** Many free banks ship SF2 *and* SFZ+WAV/FLAC of the same samples (FreePats, §4). You could load the SFZ/WAV with a GDScript sampler now, and move to a native SF2 engine later without changing sounds.

---

## 4. Redistributable sounds

| Sound | Instruments | Format / size | License (exact) | Notes |
|---|---|---|---|---|
| [FreePats Clean Electric Guitar](https://freepats.zenvoid.org/ElectricGuitar/clean-electric-guitar.html) ("FSBS Electric Guitar Clean #1/#2 (Jazz)", v2026-08-07) | Electric guitar | SF2 / SFZ+FLAC / SFZ+WAV. "Small size" SF2 6.3 MiB; full 129 MiB. | **CC0 1.0** ("Published under the terms of the Creative Commons CC0 1.0 public domain dedication") | Distorted variants also CC0 (v2022-09-11, 121–317 MiB SF2) ([page](https://freepats.zenvoid.org/ElectricGuitar/distorted-electric-guitar.html)). |
| [FreePats Clean Electric Bass](https://freepats.zenvoid.org/ElectricGuitar/clean-electric-bass.html) ("Bass Guitar YR", v2019-09-30) | Bass (pick and finger variants) | SF2 2.2–2.5 MiB, SFZ | **CC0 1.0** | Yamaha RBX, by Andrea Biasior. |
| [FreePats Nylon-String Acoustic Guitar](https://freepats.zenvoid.org/Guitar/acoustic-guitar.html) (v2019-06-18) | Classical guitar | SF2 9.5 MiB, SFZ | **CC0 1.0** | The page says the recording conditions were "far from ideal". |
| [FreePats Acoustic Drum Kit (MuldjordKit)](https://freepats.zenvoid.org/Percussion/acoustic-drum-kit.html) (v2020-10-18) | Full kit: 2 kicks, 4 toms, snare, hi-hat, crashes, rides, china | SF2 53 MiB, SFZ+FLAC 157 MiB, Hydrogen | **CC BY 4.0** (attribution required) | Derived from DrumGizmo's MuldjordKit. |
| [FreePats Steel-String Acoustic](https://freepats.zenvoid.org/Guitar/steel-acoustic-guitar.html), [FreePats GM set](https://freepats.zenvoid.org/SoundSets/general-midi.html) | Steel guitar; partial GM (45 melodic / 43 percussion) | SF2/SFZ | **GPL-3.0-or-later with the FreePats sound exception** ([licenses](https://freepats.zenvoid.org/licenses.html)) | Avoid for bundling. The exception covers *compositions*, not shipping the samples in a non-GPL app. *(Interpretation; GPL bundling in a closed app is the risky case.)* |
| [GeneralUser GS](https://github.com/mrbumpy409/GeneralUser-GS) v2.0.3 (2026-02-22) | Full GM/GS: 261 presets, 13 drum kits, including GM guitars 24–31 (which has *Muted Guitar*, program 28), basses 32–39 and standard drums | SF2, about 32 MB | **Custom "License v2.0"**: "Please feel free to use it in your software projects, and to modify the SoundFont bank or its packaging". The samples' provenance is "not 100% sure" (author's own caveat for commercial software). | Actively maintained. Needs a spec-compliant synth (FluidSynth "Excellent"; TinySoundFont "Poor") ([license](https://github.com/mrbumpy409/GeneralUser-GS/blob/main/documentation/LICENSE.txt), [README](https://github.com/mrbumpy409/GeneralUser-GS/blob/main/documentation/README.md)). |
| FluidR3_GM / FluidR3Mono_GM / MuseScore_General ("MS Basic") | Full GM | SF2/SF3, 24–51 MB as shipped in MuseScore | **MIT** ("I hereby release Fluid under the MIT license"; MuseScore_General "is shared under the MIT license… as was FluidR3Mono and FluidR3 before it"). The acknowledgements "must be included in any derivative work". | License files in [MuseScore share/sound](https://github.com/musescore/MuseScore/tree/main/share/sound). The file naming there is confusing: `FluidR3Mono_License.md` actually describes "MS_General.sf2 0.1 alpha" and says its licensing "may be subject to change". The FluidR3 text itself is unambiguously MIT. |

**Bottom line for licensing.**
- A clean, release-safe set exists: FreePats guitar + bass (CC0) + MuldjordKit drums (CC BY 4.0, credit Lars Muldjord / FreePats), at about 60 MB if you use the small guitar.
- An MIT GM bank (FluidR3 / MuseScore_General) is the release-safe "one file covers everything" fallback.
- GeneralUser GS sounds better but carries a provenance caveat and needs FluidSynth to sound right.

**Uncertainty.** I did not open the FreePats SF2/SFZ files. I don't know whether they contain dedicated **mute/dead-note, slide or harmonic articulations**; the pages describe plain sustained multisamples. Check before relying on them for `x`.

---

## 5. Techniques per approach

The Techniques in scope are `/` slide, `*` sustain, `x` mute, plus bend and hammer-on.

| Technique | SoundFont synth (FluidSynth / TSF, native, sample-accurate) | Sample set via `AudioStreamPolyphonic` (GDScript) |
|---|---|---|
| **Slide `/`** | Ramp the pitch wheel per channel. The default GM bend range is ±2 semitones; raise it with RPN 0 / `fluid_synth_pitch_wheel_sens` / `tsf_channel_set_pitchrange` (e.g. 12–24). Use one MIDI channel per String so the bend affects only that String's note. Slides beyond the range: retrigger, or step chromatically. | Ramp `set_stream_pitch_scale()` on the voice. Updates are frame-quantised (at most per `_process` tick, applied per 11 ms mix block), so the result is slightly steppy but OK for "hear the idea". Long slides stretch the sample's timbre. |
| **Bend** | Same mechanism as slide, with a curve shape. | Same as slide. |
| **Sustain `*`** | Delay the note-off (let ring). CC64 sustain is also available (`tsf_channel_set_sustain`, FluidSynth CC64). | Don't stop the voice; let the sample's natural decay play out. Samples must be long enough. Looped SF2 samples would need loop points, which the polyphonic player won't read from SFZ. |
| **Mute `x`** | GM program 28 "Electric Guitar (muted)" on a separate channel (GeneralUser GS / FluidR3 have it), or a very short note with a fast release. | Short `play_stream` + `stop_stream` (Godot applies a 64-frame fade), plus a low-pass/volume change if desired, or a dedicated dead-note sample if one exists (unverified for FreePats). |
| **Hammer-on / pull-off** | FluidSynth: legato mode on a mono basic channel (`fluid_synth_set_basic_channel` + legato modes in `synth.h`), where the new note doesn't re-attack. TSF: no legato. Fake it with a lower-velocity retrigger or by pitch-bending the ringing note. | Change pitch on the existing voice (`set_stream_pitch_scale`) with no new attack, or retrigger at lower `volume_db`. |
| **Drum articulations** (open/closed hi-hat, ghost, accent) | GM drum map keys (open/closed/pedal hi-hat are separate keys, with exclusive-class choke in good banks such as GeneralUser GS). Velocity controls dynamics. | One sample per articulation, with volume by accent. A hi-hat choke needs `stop_stream` on the open hat when a closed hat plays (manual exclusive class). |

**Key structural point.** Bends, slides and legato are per-note pitch changes. In MIDI/SF2 they are per *channel*, so a guitar Track needs **one channel per String** (6 strings → 6 of 16 channels; FluidSynth can be configured with more channels). Sample voices are per-voice already, so this constraint doesn't apply there.

---

## 6. Summary of options

1. **Native SoundFont GDExtension (own thin wrapper around TinySoundFont, MIT; or FluidSynth, LGPL).**
   - For: sample-accurate timing, real SF2 envelopes/loops, GM banks with muted guitar and drum maps.
   - Against: you maintain 3 native builds (Linux x86_64 for desktop + Deck, Windows x86_64, macOS universal). No existing addon is mature enough to adopt as-is.
2. **Pure-GDScript SoundFont (arlez80 g4 / clef, MIT).**
   - For: zero native code.
   - Against: frame-quantised timing (10–25 ms jitter), per-voice `AudioStreamPlayer` CPU cost, and 4.7 compatibility unverified.
3. **Pure-GDScript sample sets via `AudioStreamPolyphonic`.**
   - For: simplest, data-driven Instruments.
   - Against: the same timing jitter, and techniques done by hand with frame-quantised pitch/volume ramps.
4. **Hybrid.** Start with option 3 using FreePats SFZ/WAV (CC0) + MuldjordKit (CC BY 4.0). Later, replace the player with a GDExtension sampler or TSF renderer behind the same Instrument data.

Not covered and still open: actual measured jitter on each OS/Deck, CPU cost of the GDScript synths, and whether a C# `AudioStreamPlayback` is viable (that depends on [ticket 05](../issues/05-gdscript-vs-csharp.md)).
