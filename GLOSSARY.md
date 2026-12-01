# TabWith

A tab editor for writing multi-instrument songs together, async or live, with first-class keyboard and Steam Deck controls.

## Language

**Song**:
The whole piece being written: its Tracks and the timeline they share.
_Avoid_: Project, document, file, tab

**Track**:
One part of a Song. It is created from an Instrument and keeps its own copy of that Instrument's Strings and Cell rules, which never change afterwards. It is heard through a Sound, which can be changed at any time.
_Avoid_: Part, channel, layer

**Instrument**:
The template a Track is created from: which Strings it has, what a Cell on them may hold, and which Sound it starts with. Once the Track exists, the Instrument plays no further part in the Song.
_Avoid_: Sound, patch, voice, preset

**Sound**:
What playback uses to make a Track audible, such as Clean Electric, Distorted Electric or Rock Kit. A Sound plays either pitched notes or drum hits, and a Track may use any Sound of its kind. Changing it changes how the Track sounds, never what is written.
_Avoid_: Tone, patch, preset, voice, Instrument

**String**:
One horizontal row of a Track's tab. It can be a fretted string (guitar, bass), a drum piece (snare, hi-hat), or, for instruments added later, a pitch range (piano, horns).
_Avoid_: Lane, line, row, kit piece (as the umbrella term)

**Cell**:
One String at one moment in time. It holds what is played there: a fret and Techniques on a fretted String, or a hit and its Articulation on a drum String.
_Avoid_: Note, slot, square

**Stop**:
A mark (`*`) in a Cell on a fretted String that cuts off whatever is still ringing there. A note rings until the next event on its own String (a new fret, a mute or a Stop), across Measure boundaries. Notes on other Strings keep ringing. Drum Strings have no Stop; cymbals are stopped with the choke Articulation.
_Avoid_: Sustain, mute (a mute, `x`, is a dead note, not a Stop)

**Measure**:
One bar of a Song, shared by every Track. It has a time signature and may start a tempo change, and both carry forward until changed.
_Avoid_: Bar (in code and docs), measure header

**Technique**:
A playing mark on a single Cell, such as a slide, hammer-on, bend or vibrato. A Cell may hold several Techniques, within rules about which ones combine.
_Avoid_: Effect, articulation (articulation is the drum-hit equivalent)

**Articulation**:
How a drum hit is played: accent, ghost, flam, choke, open, bell or rim. The Instrument decides which Articulations its Strings allow.
_Avoid_: Technique (on drum Strings)

**Span**:
A playing mark that covers a range of time on one Track, over one or more Strings, such as palm mute, let ring or tremolo picking.
_Avoid_: Range technique, region

**Tuning**:
The open pitch of each String on a Track. It starts as the Instrument's default and can be changed per Track, along with a capo.
_Avoid_: Transpose (a different operation)

**Column**:
One step of the Song's time grid, a 16th note by default. Every Track shares the same Columns, and Measure boundaries fall between them.
_Avoid_: Space, step, tick, beat

**Tuplet Region**:
A run of Columns on one Track where n Columns take the time of m (3:2 for triplets). Other Tracks keep the normal grid over the same time.
_Avoid_: Alternate time region, triplet bar

**Section**:
A named marker ("Verse", "Chorus") on the Measure where part of a Song begins.
_Avoid_: Part (a Track is not a Section), marker, rehearsal mark

**Command**:
One change to a Song, such as setting a Cell, inserting a Measure or renaming a Track. Commands are the only way a Song changes. Each one is a single undo step and holds the new state outright, not the gesture that produced it.
_Avoid_: Action (an action is the input that may produce a Command), edit, operation, event

**Cursor**:
Where one person is editing: a Track, a String and a moment in time. It is that person's own view state, not part of the Song, and in a Live Session the others see it as Presence.
_Avoid_: Caret, playhead (the playhead is where playback is)

**Selection**:
The Cells one person has marked to act on together, with a scope such as one Track's Measure or every Track's Measure. Like the Cursor, it is view state, not part of the Song.
_Avoid_: Range, region (a Tuplet Region is something else)

**Live Session**:
Two or more people editing one Song at the same time, each on their own machine. It belongs to the Host and ends when the Host leaves.
_Avoid_: Room, lobby (a Steam detail), multiplayer, collab

**Host**:
The person who starts a Live Session. It is their Song: they put everyone's Commands in one order, and only they save the Song's file.
_Avoid_: Server, owner, leader

**Guest**:
A person who joins a Host's Live Session. A Guest edits the same Song but can only save their own copy.
_Avoid_: Peer, client, joiner

**Presence**:
What a person in a Live Session shows the others of their view: their Cursor and Selection, in their colour and with their name. It is not part of the Song and is never undone.
_Avoid_: Awareness, remote cursor (as the umbrella term)
