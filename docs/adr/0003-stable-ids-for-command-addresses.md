# 0003: Commands address Cells by stable Track and Measure ids

Status: accepted (2026-12-01)

## Context

Every Song change is a Command, and in a live session the host applies both people's Commands in the order they arrive. If a Command addresses a Cell by absolute Column or song position, a Measure inserted by the other person just before it arrives shifts everything after it. The Command then lands on the wrong Cell without any error. The alternatives were absolute fraction positions (simple, but they misfire like this) and an id on every Cell (robust, but heavy in memory, Commands and files).

## Decision

Tracks and Measures get stable ids that never change and are never reused. A Cell is addressed as `(Track id, String index, Measure id, offset within the Measure as an exact fraction)`. Spans and Tuplet Regions use the same addressing for their start and end. A fraction offset also covers positions inside Tuplet Regions.

## Consequences

- Inserting, deleting or reordering Measures and Tracks never sends the other person's in-flight Commands to the wrong place. A Command naming a Measure that has since been deleted fails validation and changes nothing.
- The Song file stores these ids, so the file format is built around them.
- Insert/Delete Column ripples across Measures, so Cells change Measure id when they move. Such Commands still race, and the host's ordering decides the result.
- String index is not stable, but Strings can't be added to a Track (no Change Instrument), so that's safe for now.

## Amendment (2026-12-01): ids are random

Decided in [Song file format](../../.scratch/tabwith-v1/issues/09-song-file-format.md). Ids are short random strings (8 base-36 characters), not counters. Either person in a live session can mint an id locally without asking the host. A collision is rejected by the validator when the Command is applied. The Song itself also has a random id.
