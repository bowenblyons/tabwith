# 0002: Time is a fixed Column grid, not per-beat durations

Status: accepted (2026-12-01)

## Context

Tab editors model time in one of two ways. TabIt uses a grid with a fixed step. TuxGuitar and Guitar Pro give each beat its own duration, plus tuplets. Durations are more exact musically, and they are what Guitar Pro users expect. TabWith's goal, though, is TabIt's editing feel: the cursor moves one fixed step at a time, and every Track lines up vertically.

## Decision

Every Track shares one song-wide grid of Columns, and a Column is always a 16th note. Finer or uneven rhythms come from per-Track Tuplet Regions, where n Columns take the time of m. A Region must fit inside one Measure and use a ratio from a fixed list (3:2, 5:4, 6:4, 7:4, 2:1, 3:1). Measures add a time signature and tempo to TabIt's plain bar lines. Positions are stored as exact fractions, so playback never drifts.

## Consequences

- Cursor movement, selection and multi-Track editing stay simple, because every Track has the same Columns.
- Rhythms outside the ratio list, and nested tuplets, can't be written. Guitar Pro import/export would need lossy conversion, and that's already out of scope.
- Inside a Tuplet Region a Track's Columns don't line up with other Tracks, so moving the cursor between Tracks snaps it to the nearest time.
- The file format and Commands are built on Column addresses, so switching to durations later would mean a migration.
