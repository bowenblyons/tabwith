# 0004: Tracks copy their Instrument, and Sound is separate

Status: accepted (2026-12-01)

## Context

A Song file has to open on a friend's machine, which may have an older or newer TabWith, or lack a custom Instrument file. The options were:
- refer to Instruments by id and version, so files stay small but the app must ship every old built-in forever;
- embed a copy of each Instrument in the Song, which causes conflicts when two copies share an id;
- a hybrid of the two.

Separately, "which Strings a Track has" and "what it sounds like" were bundled together in the Instrument through a playback hint. Players want to change a guitar Track from clean to distorted without touching the tab.

## Decision

An Instrument is only a template. When a Track is created, it copies what it needs: its Strings (name and default pitch, or abbreviation and GM key), allowed Cell values, Techniques and Articulations, plus Tuning. The Song stores no Instrument and no Instrument id, only a free-text Track label such as "Guitar (6-string)".

How a Track sounds is a separate **Sound**, referenced by id from the Track and changed by a `SetTrackSound` Command. A Track may use any Sound of its kind (pitched for fretted Tracks, drum for drum Tracks). If a Sound is missing locally, the Track plays the default Sound for its kind, and the id is kept unchanged in the file.

## Consequences

- Every Song opens anywhere and behaves the same. Changing a built-in Instrument affects new Tracks only, and nothing in an existing Song needs migrating.
- Tracks made from the same Instrument repeat its definition, which costs a few hundred bytes each.
- "No Change Instrument" falls out naturally: a Track's structure is fixed at creation, but its Sound is not.
- A missing Sound only ever degrades how a Song sounds, never whether it opens or what it says.
- The Instrument's "playback hint" from the Song domain model becomes the default Sound for Tracks created from it.
