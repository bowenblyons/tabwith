# PROTOTYPE, throwaway. It answers the wayfinder ticket "Keyboard grid-editor feel".
# It's deliberately not production code: one file, snapshot undo, a fixed 4/4 grid, no tuplets and no tests.
# Run: godot --path . res://prototypes/keyboard_grid/keyboard_grid_prototype.tscn
extends Control

const COL_W := 30
const ROW_H := 21
const LEFT := 64
const COLS_PER_MEASURE := 16
const MEASURES := 8
const TOTAL_COLS := COLS_PER_MEASURE * MEASURES
const APPROACH := ["h", "p", "/", "\\", "t"]  # mutually exclusive, drawn before the fret
const BENDS := ["b½", "b1", "b1½"]
const TECH_KEYS := ["h", "p", "/", "\\", "t", "r", "~", "<", ">", "b"]
const SCOPES := ["Cursor", "Beat", "Measure, this Track", "Measure, all Tracks"]
const WINDOWS := [400, 700, 1000, -1]
const DRUM_KEYS := {">": "accent", "g": "ghost", "f": "flam", "c": "choke", "o": "open", "b": "bell", "r": "rim"}
const ART_GLYPH := {"ghost": "g", "flam": "f", "choke": "#", "open": "o", "bell": "b", "rim": "r"}
const DRUM_INFO := {
	"CR": ["x", ["accent", "choke"]],
	"RD": ["x", ["accent", "bell", "choke"]],
	"HH": ["x", ["accent", "ghost", "open"]],
	"SD": ["o", ["accent", "ghost", "flam", "rim"]],
	"HT": ["o", ["accent", "ghost", "flam", "rim"]],
	"FT": ["o", ["accent", "ghost", "flam", "rim"]],
	"BD": ["o", ["accent"]],
}

var tracks: Array = []
var cur_t := 0
var cur_s := 0
var cur_c := 0
var has_anchor := false
var anc_s := 0
var anc_c := 0
var scope_i := 0
var undo_stack: Array = []
var redo_stack: Array = []
var cmd_log: Array = []
var pending := {}  # open two-digit entry window: {tr, s, c, text, time}
var message := ""
var clipboard := {}
var scroll_c := 0

# Variants, switched live with F1–F6
var win_i := 0
var smart_commit := true
var advance_after := true
var cross_tracks := true
var delete_clears := false
var drum_letter_places := true

var font: Font


func _ready() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_size(Vector2i(1280, 800))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["DejaVu Sans Mono", "Menlo", "Consolas", "monospace"])
	font = sf
	_add_track("Guitar", "fretted", ["e", "B", "G", "D", "A", "E"], 24)
	_add_track("Bass", "fretted", ["G", "D", "A", "E"], 24)
	_add_track("Drums", "drum", ["CR", "RD", "HH", "SD", "HT", "FT", "BD"], 0)
	_seed()
	cur_s = 5
	message = "PROTOTYPE. Arrows move and digits type frets. F1–F6 switch variants."


func _add_track(name: String, kind: String, strings: Array, max_fret: int) -> void:
	var cells := []
	for s in strings.size():
		var row := []
		row.resize(TOTAL_COLS)
		cells.append(row)
	tracks.append({"name": name, "kind": kind, "strings": strings, "max_fret": max_fret, "cells": cells})


func _n(v, t := []) -> Dictionary:
	return {"v": v, "t": t.duplicate()}


func _seed() -> void:
	var g: Array = tracks[0].cells
	for c in [0, 2, 3, 6]:
		g[5][c] = _n(0)
	g[5][8] = _n(3); g[4][8] = _n(5)
	g[5][10] = _n(5, ["/"]); g[4][10] = _n(7, ["/"])
	g[3][12] = _n(7); g[3][13] = _n(9, ["h"]); g[3][14] = _n(7, ["p"]); g[3][15] = _n("*")
	g[2][20] = _n(12, ["<"]); g[1][24] = _n(10, ["b1", "~"])
	var b: Array = tracks[1].cells
	for c in [0, 2, 3, 6]:
		b[3][c] = _n(0)
	b[3][8] = _n(3); b[3][10] = _n(5, ["/"]); b[2][12] = _n(7)
	var d: Array = tracks[2].cells
	for c in range(0, 32, 2):
		d[2][c] = {"hit": true, "art": ""}
	d[0][0] = {"hit": true, "art": "accent"}
	for c in [4, 12, 20, 28]:
		d[3][c] = {"hit": true, "art": ""}
	d[3][15] = {"hit": true, "art": "ghost"}
	for c in [0, 8, 10, 16, 24, 26]:
		d[6][c] = {"hit": true, "art": ""}


# ---------- state helpers ----------

func _cell(t: int, s: int, c: int):
	return tracks[t].cells[s][c]


func _put(t: int, s: int, c: int, v) -> void:
	tracks[t].cells[s][c] = v


func _snapshot() -> Array:
	var snap := []
	for tr in tracks:
		snap.append(tr.cells.duplicate(true))
	return snap


func _restore(snap: Array) -> void:
	for i in tracks.size():
		tracks[i].cells = snap[i].duplicate(true)


func _commit(name: String, desc: String, before: Array, merge := false) -> void:
	if before == _snapshot():
		message = "No change, so no Command."
		return
	if merge and not undo_stack.is_empty():
		undo_stack[-1].after = _snapshot()
		undo_stack[-1].desc = desc
		cmd_log.push_front("  ↳ merged into previous undo step: %s %s" % [name, desc])
	else:
		undo_stack.append({"name": name, "desc": desc, "before": before, "after": _snapshot()})
		cmd_log.push_front("%s %s" % [name, desc])
	redo_stack.clear()
	cmd_log = cmd_log.slice(0, 7)


func _undo() -> void:
	if undo_stack.is_empty():
		message = "Nothing to undo."
		return
	var e = undo_stack.pop_back()
	_restore(e.before)
	redo_stack.append(e)
	cmd_log.push_front("Undo: %s %s" % [e.name, e.desc])
	cmd_log = cmd_log.slice(0, 7)


func _redo() -> void:
	if redo_stack.is_empty():
		message = "Nothing to redo."
		return
	var e = redo_stack.pop_back()
	_restore(e.after)
	undo_stack.append(e)
	cmd_log.push_front("Redo: %s %s" % [e.name, e.desc])
	cmd_log = cmd_log.slice(0, 7)


func _frac(c: int) -> String:
	var num := c % COLS_PER_MEASURE
	if num == 0:
		return "0"
	var den := COLS_PER_MEASURE
	var a := num
	var b := den
	while b != 0:
		var tmp := b
		b = a % b
		a = tmp
	return "%d/%d" % [num / a, den / a]


func _addr(t: int, s: int, c: int) -> String:
	return "(%s, String %d, M%d + %s)" % [tracks[t].name, s + 1, c / COLS_PER_MEASURE + 1, _frac(c)]


# ---------- selection ----------

func _sel() -> Dictionary:
	var a_s := anc_s if has_anchor else cur_s
	var a_c := anc_c if has_anchor else cur_c
	var c0 := mini(a_c, cur_c)
	var c1 := maxi(a_c, cur_c)
	var s0 := mini(a_s, cur_s)
	var s1 := maxi(a_s, cur_s)
	var all_strings := scope_i >= 1
	if scope_i == 1:
		c0 = c0 / 4 * 4
		c1 = c1 / 4 * 4 + 3
	elif scope_i >= 2:
		c0 = c0 / COLS_PER_MEASURE * COLS_PER_MEASURE
		c1 = c1 / COLS_PER_MEASURE * COLS_PER_MEASURE + COLS_PER_MEASURE - 1
	var ts: Array = [cur_t]
	if scope_i == 3:
		ts = range(tracks.size())
	return {"tracks": ts, "s0": s0, "s1": s1, "c0": c0, "c1": c1, "all_strings": all_strings}


func _sel_range_s(sl: Dictionary, t: int) -> Array:
	if sl.all_strings:
		return [0, tracks[t].strings.size() - 1]
	return [sl.s0, sl.s1]


func _sel_cells() -> Array:
	var sl := _sel()
	var out := []
	for t in sl.tracks:
		var r := _sel_range_s(sl, t)
		for s in range(r[0], r[1] + 1):
			for c in range(sl.c0, sl.c1 + 1):
				out.append([t, s, c])
	return out


func _in_sel(sl: Dictionary, t: int, s: int, c: int) -> bool:
	if not (t in sl.tracks) or c < sl.c0 or c > sl.c1:
		return false
	var r := _sel_range_s(sl, t)
	return s >= r[0] and s <= r[1]


func _sel_desc() -> String:
	var sl := _sel()
	var names := []
	for t in sl.tracks:
		names.append(tracks[t].name)
	var strs := "all Strings" if sl.all_strings else ("String %d" % (sl.s0 + 1) if sl.s0 == sl.s1 else "Strings %d–%d" % [sl.s0 + 1, sl.s1 + 1])
	return "%s, %s, M%d+%s to M%d+%s (%d Columns)" % [", ".join(names), strs,
		sl.c0 / COLS_PER_MEASURE + 1, _frac(sl.c0), sl.c1 / COLS_PER_MEASURE + 1, _frac(sl.c1), sl.c1 - sl.c0 + 1]


# ---------- movement ----------

func _anchor(shift: bool) -> void:
	if shift and not has_anchor:
		has_anchor = true
		anc_s = cur_s
		anc_c = cur_c
	elif not shift:
		has_anchor = false


func _move(ds: int, dc: int, shift: bool) -> void:
	_anchor(shift)
	cur_c = clampi(cur_c + dc, 0, TOTAL_COLS - 1)
	if ds == 0:
		return
	var ns := cur_s + ds
	var n: int = tracks[cur_t].strings.size()
	if ns < 0:
		if cross_tracks and not shift and cur_t > 0:
			cur_t -= 1
			cur_s = tracks[cur_t].strings.size() - 1
	elif ns >= n:
		if cross_tracks and not shift and cur_t < tracks.size() - 1:
			cur_t += 1
			cur_s = 0
	else:
		cur_s = ns


func _goto_col(c: int, shift: bool) -> void:
	_move(0, clampi(c, 0, TOTAL_COLS - 1) - cur_c, shift)


func _jump_measure(d: int, shift: bool) -> void:
	var start := cur_c / COLS_PER_MEASURE * COLS_PER_MEASURE
	if d < 0:
		_goto_col(start - COLS_PER_MEASURE if start == cur_c else start, shift)
	else:
		_goto_col(start + COLS_PER_MEASURE, shift)


func _track(d: int) -> void:
	cur_t = clampi(cur_t + d, 0, tracks.size() - 1)
	cur_s = mini(cur_s, tracks[cur_t].strings.size() - 1)
	has_anchor = false


# ---------- editing ----------

func _close_entry(may_advance: bool) -> void:
	if pending.is_empty():
		return
	var was := pending
	pending = {}
	if may_advance and advance_after and was.tr == cur_t and was.s == cur_s and was.c == cur_c:
		_move(0, 1, false)


func _digit(d: int) -> void:
	var tr: Dictionary = tracks[cur_t]
	if tr.kind == "drum":
		message = "Digits do nothing on a drum String. Use x or Enter for a hit."
		return
	has_anchor = false
	if not pending.is_empty():
		var same: bool = pending.tr == cur_t and pending.s == cur_s and pending.c == cur_c
		var text: String = pending.text + str(d)
		if same and pending.text != "0" and int(text) <= tr.max_fret:
			var before := _snapshot()
			var cell = _cell(cur_t, cur_s, cur_c)
			cell.v = int(text)
			_commit("SetCells", "%s = %s" % [_addr(cur_t, cur_s, cur_c), text], before, true)
			pending = {}
			if advance_after:
				_move(0, 1, false)
			return
		_close_entry(true)
	var before := _snapshot()
	var old = _cell(cur_t, cur_s, cur_c)
	var techs: Array = old.t if old != null and typeof(old.v) == TYPE_INT else []
	_put(cur_t, cur_s, cur_c, _n(d, techs))
	_commit("SetCells", "%s = %d" % [_addr(cur_t, cur_s, cur_c), d], before)
	if smart_commit and (d == 0 or d * 10 > tr.max_fret):
		if advance_after:
			_move(0, 1, false)
	else:
		pending = {"tr": cur_t, "s": cur_s, "c": cur_c, "text": str(d), "time": Time.get_ticks_msec()}


func _set_value(v) -> void:
	has_anchor = false
	var before := _snapshot()
	_put(cur_t, cur_s, cur_c, _n(v))
	_commit("SetCells", "%s = %s" % [_addr(cur_t, cur_s, cur_c), str(v)], before)


func _clear() -> void:
	var before := _snapshot()
	var n := 0
	for p in _sel_cells():
		if _cell(p[0], p[1], p[2]) != null:
			n += 1
			_put(p[0], p[1], p[2], null)
	if n == 0:
		message = "Already empty."
		return
	_commit("SetCells", "clear %d Cell(s) in %s" % [n, _sel_desc()], before)


func _technique(key: String) -> void:
	var notes := []
	for p in _sel_cells():
		if tracks[p[0]].kind != "fretted":
			continue
		var cell = _cell(p[0], p[1], p[2])
		if cell != null and typeof(cell.v) == TYPE_INT:
			notes.append(p)
	if notes.is_empty():
		message = "Techniques sit on a fretted note (not x or *). Type the fret first."
		return
	var first = _cell(notes[0][0], notes[0][1], notes[0][2])
	var before := _snapshot()
	var label := ""
	if key == "b":
		var idx := -1
		for i in BENDS.size():
			if BENDS[i] in first.t:
				idx = i
		var next: String = "" if idx == BENDS.size() - 1 else BENDS[idx + 1]
		for p in notes:
			var c = _cell(p[0], p[1], p[2])
			for bb in BENDS:
				c.t.erase(bb)
			if next != "":
				c.t.append(next)
		label = "bend → %s" % (next if next != "" else "off")
	else:
		var on: bool = not (key in first.t)
		for p in notes:
			var c = _cell(p[0], p[1], p[2])
			if on:
				if key in APPROACH:
					for a in APPROACH:
						c.t.erase(a)
				if not (key in c.t):
					c.t.append(key)
			else:
				c.t.erase(key)
		label = "%s %s" % [key, "on" if on else "off"]
	_commit("SetCells", "%s for %d note(s)" % [label, notes.size()], before)


func _drum_hit() -> void:
	has_anchor = false
	var before := _snapshot()
	var cell = _cell(cur_t, cur_s, cur_c)
	_put(cur_t, cur_s, cur_c, {"hit": true, "art": ""} if cell == null else null)
	_commit("SetCells", "%s %s" % [_addr(cur_t, cur_s, cur_c), "hit" if cell == null else "clear"], before)


func _drum_art(art: String) -> void:
	var hits := []
	for p in _sel_cells():
		if tracks[p[0]].kind == "drum" and _cell(p[0], p[1], p[2]) != null:
			hits.append(p)
	var before := _snapshot()
	if hits.is_empty():
		var single := not has_anchor and scope_i == 0
		if not (single and drum_letter_places):
			message = "No hit to put %s on. Place a hit with x or Enter first." % art
			return
		var sname: String = tracks[cur_t].strings[cur_s]
		if not (art in DRUM_INFO[sname][1]):
			message = "%s isn't allowed on %s." % [art.capitalize(), sname]
			return
		_put(cur_t, cur_s, cur_c, {"hit": true, "art": art})
		_commit("SetCells", "%s hit + %s" % [_addr(cur_t, cur_s, cur_c), art], before)
		return
	var first = _cell(hits[0][0], hits[0][1], hits[0][2])
	var on: bool = first.art != art
	var skipped := {}
	var n := 0
	for p in hits:
		var sname: String = tracks[p[0]].strings[p[1]]
		if not (art in DRUM_INFO[sname][1]):
			skipped[sname] = true
			continue
		_cell(p[0], p[1], p[2]).art = art if on else ""
		n += 1
	if not skipped.is_empty():
		message = "%s isn't allowed on %s, so those were skipped." % [art.capitalize(), ", ".join(skipped.keys())]
	if n == 0:
		return
	_commit("SetCells", "%s %s for %d hit(s)" % [art, "on" if on else "off", n], before)


func _insert_cols() -> void:
	var sl := _sel()
	var n: int = sl.c1 - sl.c0 + 1
	var before := _snapshot()
	var dropped := 0
	var names := []
	for t in sl.tracks:
		names.append(tracks[t].name)
		for row in tracks[t].cells:
			for i in n:
				row.insert(sl.c0, null)
			for i in n:
				if row.pop_back() != null:
					dropped += 1
	_commit("InsertColumns", "%d at M%d+%s on %s" % [n, sl.c0 / COLS_PER_MEASURE + 1, _frac(sl.c0), ", ".join(names)], before)
	if dropped > 0:
		message = "%d Cell(s) fell off the end of the Song. Undo brings them back." % dropped


func _delete_cols() -> void:
	var sl := _sel()
	var n: int = sl.c1 - sl.c0 + 1
	var before := _snapshot()
	var names := []
	for t in sl.tracks:
		names.append(tracks[t].name)
		for row in tracks[t].cells:
			for i in n:
				row.remove_at(sl.c0)
				row.append(null)
	has_anchor = false
	cur_c = sl.c0
	_commit("DeleteColumns", "%d at M%d+%s on %s" % [n, sl.c0 / COLS_PER_MEASURE + 1, _frac(sl.c0), ", ".join(names)], before)


func _copy(cut: bool) -> void:
	var sl := _sel()
	var cts := []
	for t in sl.tracks:
		var r := _sel_range_s(sl, t)
		var rows := []
		var names := []
		for s in range(r[0], r[1] + 1):
			rows.append(tracks[t].cells[s].slice(sl.c0, sl.c1 + 1).duplicate(true))
			names.append(tracks[t].strings[s])
		cts.append({"kind": tracks[t].kind, "rows": rows, "names": names})
	clipboard = {"tracks": cts, "width": sl.c1 - sl.c0 + 1, "from_top": sl.all_strings}
	message = "Copied %s." % _sel_desc()
	if cut:
		_clear()


func _paste() -> void:
	if clipboard.is_empty():
		message = "The clipboard is empty."
		return
	var before := _snapshot()
	var dropped := 0
	for i in clipboard.tracks.size():
		var ct: Dictionary = clipboard.tracks[i]
		var t: int = cur_t + i
		if t >= tracks.size():
			break
		if tracks[t].kind != ct.kind:
			message = "Paste between fretted and drum Tracks is blocked."
			continue
		var s_start: int = 0 if clipboard.from_top else cur_s
		for r in ct.rows.size():
			var s: int = s_start + r
			if ct.kind == "drum":
				s = tracks[t].strings.find(ct.names[r])
			if s < 0 or s >= tracks[t].strings.size():
				dropped += 1
				continue
			for j in clipboard.width:
				var c: int = cur_c + j
				if c >= TOTAL_COLS:
					break
				var v = ct.rows[r][j]
				_put(t, s, c, v.duplicate(true) if v != null else null)
	_commit("SetCells", "paste %d Column(s) at %s" % [clipboard.width, _addr(cur_t, cur_s, cur_c)], before)
	if dropped > 0:
		message = "%d String row(s) had nowhere to go and were dropped." % dropped


# ---------- input ----------

func _process(_delta: float) -> void:
	if pending.is_empty():
		return
	var w: int = WINDOWS[win_i]
	if w >= 0 and Time.get_ticks_msec() - pending.time > w:
		_close_entry(true)
		_scroll_to_cursor()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var k := event as InputEventKey
	get_viewport().set_input_as_handled()
	var kc := k.keycode
	var nav := kc in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END]
	if k.echo and not nav:
		return
	message = ""
	var ch := String.chr(k.unicode) if k.unicode > 0 else ""
	var ctrl := k.ctrl_pressed or k.meta_pressed
	var shift := k.shift_pressed
	var is_digit := ch.length() == 1 and ch >= "0" and ch <= "9" and not ctrl
	if not is_digit:
		_close_entry(false)
	if ctrl:
		match kc:
			KEY_Z:
				if shift: _redo()
				else: _undo()
			KEY_Y: _redo()
			KEY_C: _copy(false)
			KEY_X: _copy(true)
			KEY_V: _paste()
			KEY_LEFT: _jump_measure(-1, shift)
			KEY_RIGHT: _jump_measure(1, shift)
			KEY_HOME: _goto_col(0, shift)
			KEY_END: _goto_col(TOTAL_COLS - 1, shift)
			KEY_DELETE: _delete_cols()
			KEY_INSERT, KEY_I: _insert_cols()
	else:
		match kc:
			KEY_LEFT: _move(0, -1, shift)
			KEY_RIGHT: _move(0, 1, shift)
			KEY_UP: _move(-1, 0, shift)
			KEY_DOWN: _move(1, 0, shift)
			KEY_HOME: _goto_col(cur_c / COLS_PER_MEASURE * COLS_PER_MEASURE, shift)
			KEY_END: _goto_col(cur_c / COLS_PER_MEASURE * COLS_PER_MEASURE + COLS_PER_MEASURE - 1, shift)
			KEY_PAGEUP: _track(-1)
			KEY_PAGEDOWN: _track(1)
			KEY_TAB:
				scope_i = (scope_i + (3 if shift else 1)) % SCOPES.size()
				message = "Scope: %s" % SCOPES[scope_i]
			KEY_ESCAPE:
				has_anchor = false
				scope_i = 0
			KEY_INSERT: _insert_cols()
			KEY_DELETE:
				if delete_clears: _clear()
				else: _delete_cols()
			KEY_BACKSPACE, KEY_SPACE: _clear()
			KEY_ENTER, KEY_KP_ENTER:
				if tracks[cur_t].kind == "drum": _drum_hit()
			KEY_F1:
				win_i = (win_i + 1) % WINDOWS.size()
				message = "Two-digit window: %s" % _win_label()
			KEY_F2:
				smart_commit = not smart_commit
				message = "Smart commit: %s" % ("on" if smart_commit else "off")
			KEY_F3:
				advance_after = not advance_after
				message = "After a fret: %s" % ("move right" if advance_after else "stay")
			KEY_F4:
				cross_tracks = not cross_tracks
				message = "Up/Down at a Track edge: %s" % ("cross into the next Track" if cross_tracks else "stop (PgUp/PgDn changes Track)")
			KEY_F5:
				delete_clears = not delete_clears
				message = "Delete: %s" % ("clears Cells (Ctrl+Delete deletes Columns)" if delete_clears else "deletes Columns (TabIt)")
			KEY_F6:
				drum_letter_places = not drum_letter_places
				message = "Articulation letter on an empty drum Cell: %s" % ("places a hit" if drum_letter_places else "refused")
			_:
				if is_digit: _digit(int(ch))
				elif ch != "": _char(ch)
	_scroll_to_cursor()
	queue_redraw()


func _char(ch: String) -> void:
	if ch == "-":
		_clear()
		return
	if tracks[cur_t].kind == "drum":
		if ch == "x":
			_drum_hit()
		elif DRUM_KEYS.has(ch):
			_drum_art(DRUM_KEYS[ch])
		elif ch == "*":
			message = "Drum Strings have no Stop. Choke a cymbal with c."
		elif ch in TECH_KEYS:
			message = "Techniques are for fretted Strings. Drums take Articulations: > g f c o b r."
		return
	match ch:
		"x": _set_value("x")
		"*": _set_value("*")
		">": _technique("<")
		"h", "p", "/", "\\", "t", "r", "~", "<", "b": _technique(ch)
		"g", "f", "c", "o": message = "Articulations are for drum Strings."


func _win_label() -> String:
	return "until you move" if WINDOWS[win_i] < 0 else "%d ms" % WINDOWS[win_i]


# ---------- drawing ----------

func _visible_cols() -> int:
	return int((size.x - LEFT - 12) / COL_W)


func _scroll_to_cursor() -> void:
	var vis := _visible_cols()
	if cur_c < scroll_c + 2:
		scroll_c = maxi(cur_c - 2, 0)
	elif cur_c > scroll_c + vis - 3:
		scroll_c = mini(cur_c - vis + 3, TOTAL_COLS - vis)
	scroll_c = clampi(scroll_c, 0, maxi(TOTAL_COLS - vis, 0))


func _cell_text(t: int, s: int, cell) -> Array:  # [text, color]
	if cell == null:
		return ["-", Color(1, 1, 1, 0.16)]
	if tracks[t].kind == "drum":
		var g: String = DRUM_INFO[tracks[t].strings[s]][0]
		match cell.art:
			"": return [g, Color("#e6e9ef")]
			"accent": return [g.to_upper(), Color("#ffffff")]
			_: return [ART_GLYPH[cell.art], Color("#9ad1ff")]
	if typeof(cell.v) != TYPE_INT:
		return [str(cell.v), Color("#ff9e64") if cell.v == "x" else Color("#f7768e")]
	var pre := ""
	var post := ""
	var body := str(cell.v)
	for a in APPROACH + ["r"]:
		if a in cell.t:
			pre += a
	if "<" in cell.t:
		body = "<%s>" % body
	if "~" in cell.t:
		post += "~"
	for b in BENDS:
		if b in cell.t:
			post += b
	return [pre + body + post, Color("#e6e9ef") if cell.t.is_empty() else Color("#b4f9a0")]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#15171c"))
	var vis := _visible_cols()
	var last := mini(scroll_c + vis, TOTAL_COLS)
	var sl := _sel()
	var dim := Color("#8a93a6")
	var y := 6.0
	for c in range(scroll_c, last):
		if c % COLS_PER_MEASURE == 0:
			draw_string(font, Vector2(LEFT + (c - scroll_c) * COL_W + 3, y + 14), "M%d" % (c / COLS_PER_MEASURE + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, dim)
	y += 20
	for t in tracks.size():
		var tr: Dictionary = tracks[t]
		var head: String = "%s  (%s)" % [tr.name, "fretted, frets 0–%d" % tr.max_fret if tr.kind == "fretted" else "drums"]
		draw_string(font, Vector2(8, y + 15), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffd166") if t == cur_t else Color("#c9d1e0"))
		y += 20
		var top := y
		for s in tr.strings.size():
			draw_string(font, Vector2(14, y + 15), tr.strings[s], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, dim)
			for c in range(scroll_c, last):
				var rect := Rect2(LEFT + (c - scroll_c) * COL_W, y, COL_W, ROW_H)
				if _in_sel(sl, t, s, c):
					draw_rect(rect, Color(0.25, 0.45, 0.9, 0.30))
				var tc := _cell_text(t, s, tr.cells[s][c])
				var fs := 14
				var w := font.get_string_size(tc[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				while w > COL_W - 3 and fs > 8:
					fs -= 1
					w = font.get_string_size(tc[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(font, Vector2(rect.position.x + (COL_W - w) / 2, y + 15), tc[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tc[1])
				if t == cur_t and s == cur_s and c == cur_c:
					draw_rect(rect.grow(-1), Color("#ffd166"), false, 2.0)
				if not pending.is_empty() and pending.tr == t and pending.s == s and pending.c == c:
					var wnd: int = WINDOWS[win_i]
					var f := 1.0 if wnd < 0 else clampf(1.0 - float(Time.get_ticks_msec() - pending.time) / wnd, 0, 1)
					draw_rect(Rect2(rect.position.x + 2, y + ROW_H - 4, (COL_W - 4) * f, 3), Color("#7dcfff"))
			y += ROW_H
		for c in range(scroll_c, last + 1):
			var x := LEFT + (c - scroll_c) * COL_W
			if c % COLS_PER_MEASURE == 0:
				draw_line(Vector2(x, top), Vector2(x, y), Color("#6b7280"), 2)
			elif c % 4 == 0:
				draw_line(Vector2(x, top), Vector2(x, y), Color(1, 1, 1, 0.07), 1)
		y += 8
	_draw_panel(y + 4)


func _draw_panel(y0: float) -> void:
	draw_line(Vector2(0, y0), Vector2(size.x, y0), Color(1, 1, 1, 0.12))
	var fs := 13
	var lh := 18.0
	var txt := Color("#c9d1e0")
	var dim := Color("#8a93a6")
	var tr: Dictionary = tracks[cur_t]
	var c := cur_c % COLS_PER_MEASURE
	var left := [
		["Cursor   %s · String %s (%d of %d) · M%d, Column %d of 16 (beat %d) · offset %s" % [tr.name, tr.strings[cur_s], cur_s + 1,
			tr.strings.size(), cur_c / COLS_PER_MEASURE + 1, c + 1, c / 4 + 1, _frac(cur_c)], txt],
		["Scope    [Tab] %s%s" % [SCOPES[scope_i], "  (Shift+arrows extending)" if has_anchor else ""], txt],
		["Select   %s" % _sel_desc(), txt],
		["Entry    %s" % ("closed" if pending.is_empty() else "'%s' open, waiting for a second digit" % pending.text), txt],
		["Undo     %d step(s) · Redo %d" % [undo_stack.size(), redo_stack.size()], txt],
		[message, Color("#ffd166")],
		["Commands (newest first):", dim],
	]
	for l in cmd_log:
		left.append(["  " + l, Color("#9ece6a")])
	var y := y0 + 18
	for l in left:
		draw_string(font, Vector2(12, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.56 - 20, fs, l[1])
		y += lh
	var right := [
		["VARIANTS", dim],
		["F1 two-digit window: %s" % _win_label(), txt],
		["F2 smart commit (0 or 3–9 on 24 frets): %s" % ("on" if smart_commit else "off"), txt],
		["F3 after a fret: %s" % ("move right" if advance_after else "stay"), txt],
		["F4 Up/Down at Track edge: %s" % ("cross" if cross_tracks else "stop"), txt],
		["F5 Delete key: %s" % ("clear Cells" if delete_clears else "delete Columns"), txt],
		["F6 drum letter on empty Cell: %s" % ("places hit" if drum_letter_places else "refused"), txt],
		["KEYS", dim],
		["Arrows · Ctrl+←/→ Measure · Home/End · PgUp/PgDn Track", txt],
		["0–9 fret · x mute · * Stop · Space - Bksp clear", txt],
		["h p / \\ t r ~ <> · b cycles ½ 1 1½", txt],
		["Drums: x/Enter hit · > accent g ghost f flam", txt],
		["   c choke o open b bell r rim", txt],
		["Shift+arrows select · Tab scope · Esc reset", txt],
		["Insert or Ctrl+I / Delete Columns (ripple)", txt],
		["Ctrl+C X V copy cut paste · Ctrl+Z / Ctrl+Y", txt],
	]
	y = y0 + 18
	var x := size.x * 0.57
	for l in right:
		draw_string(font, Vector2(x, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 8, fs, l[1])
		y += lh
