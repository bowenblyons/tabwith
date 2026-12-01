# 0006: Our own Sound definition over SoundFont

Status: accepted (2026-12-01)

## Context

Playback needs a concrete format for a **Sound** ([ADR 0004](0004-tracks-copy-their-instrument.md)). SF2 is the obvious choice, because free banks ship in it and every synth reads it. But no Godot SoundFont addon is mature, so SF2 would mean maintaining our own native GDExtension on Linux, Windows and macOS universal from day one. A GDScript SF2 parser and synth would cost more than the sample player we actually need. SFZ is plain text, but it is a large format to support properly.

v1 plays back with a GDScript sample player on `AudioStreamPolyphonic`. A native sampler may replace it later, behind the same compiled event list.

## Decision

A Sound is a folder holding a `sound.json` definition plus OGG samples.

- **Header:** `id` (a namespaced stable string such as `tabwith:clean-electric`, never a path and never reused), `name`, `kind` (`pitched` or `drum`) and `credits`.
- **Pitched Sounds:** zones, each giving a sample, its root MIDI key and the range of keys it covers, reached by repitching. Optional special samples are `dead`, `palm_mute` and `harmonic`.
- **Drum Sounds:** samples keyed by GM key, with optional samples per Articulation, plus choke groups.

A dev-only script converts the FreePats SFZ sources into this format. TabWith never parses SF2 or SFZ at runtime.

## Consequences

- The GDScript player and a later native renderer read the same files, so switching renderers never touches Sounds or Songs.
- Adding a Sound is "just data", which keeps user Sounds in a `user://sounds/` folder a small step after v1.
- We can't drop in an arbitrary SF2 bank. Every Sound goes through the conversion script, which is also where the 50 MB size budget is enforced.
- Once third-party Sounds exist, the format is a public contract and needs versioning like the Song file.
