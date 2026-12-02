# PROTOTYPE, throwaway. It answers the wayfinder ticket "Deck touch on-device check".
# One file, UI built in code, no tests. It logs every input event and keeps a report that
# maps onto the ticket's six questions. The report is rewritten as evidence arrives.
# Needs the GodotSteam v4.24 GDExtension (linux64 libs only) in addons/godotsteam/, which is gitignored:
#   codeberg.org/godotsteam/godotsteam/releases/download/v4.24-gde/godotsteam-4.24-gdextension-plugin-4.4.zip
# Export: godot --headless --path . --export-debug "Linux Deck probe" build/deck_probe/tabwith_deck_probe.x86_64
# Desktop run: godot --path . res://prototypes/deck_input/deck_input_probe.tscn
# The report and the log land next to the executable (fallback: user://).
extends Control

const APP_ID := 480
const LOG_LINES := 30
const TOUCH_COLORS: Array[Color] = [Color.ORANGE, Color.DEEP_SKY_BLUE, Color.LIME_GREEN, Color.MAGENTA, Color.YELLOW]
const OSK_URL := "steam://open/keyboard?XPosition=0&YPosition=400&Width=1280&Height=400&Mode=0"
const ENV_VARS: Array[String] = ["XDG_SESSION_TYPE", "WAYLAND_DISPLAY", "DISPLAY", "SteamDeck", "SteamGameId", "SteamAppId",
	"SteamOverlayGameId", "SDL_ENABLE_STEAM_SCREEN_KEYBOARD", "GAMESCOPE_WAYLAND_DISPLAY", "SteamClientLaunch", "LD_PRELOAD"]

var _log_lines: PackedStringArray = []
var _log_file: FileAccess
var _report_path := ""
var _dirty := true
var _last_report_ms := 0

# evidence
var _touches: Dictionary = {}  # index -> Vector2 (viewport coords)
var _touch_events := 0
var _drag_events := 0
var _max_touches := 0
var _touch_indices_seen: Dictionary = {}
var _mouse_motion_real := 0
var _mouse_motion_emulated := 0
var _mouse_buttons_seen: Dictionary = {}  # "button N dev D" -> true
var _joy_buttons_seen: Dictionary = {}
var _joy_axes_seen: Dictionary = {}
var _joy_axis_state: Dictionary = {}  # "dev:axis" -> int (-1, 0, 1)
var _keys_seen: Dictionary = {}  # description -> true
var _last_mouse_ms := -100000
var _last_joy_ms := -100000
var _mouse_and_joy_interleaved := false
var _last_motion_log_ms := 0
var _corners: Array[bool] = [false, false, false, false]  # TL TR BL BR
var _osk_result := "not tried"
var _osk_text_typed := false
var _steam: Object = null
var _steam_status := "not initialised (press Init Steam)"
var _steam_info := ""
var _overlay_toggled := false
var _lobby_id := 0
var _lobby_invite_seen := ""
var _join_requested_seen := ""
var _lobby_joined_seen := ""
var _connect_lobby_arg := ""
var _inputs_after_steam: Dictionary = {"touch": 0, "mouse": 0, "joy": 0, "key": 0}
var _suspend_gaps: PackedStringArray = []
var _focus_events: PackedStringArray = []
var _last_wall := 0.0
var _last_tick := 0

# ui
var _log_label: Label
var _summary_label: Label
var _header_label: Label
var _line_edit: LineEdit


func _ready() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_open_files()
	_build_ui()
	_last_wall = Time.get_unix_time_from_system()
	_last_tick = Time.get_ticks_msec()
	_log("probe started, Godot %s, exe %s" % [Engine.get_version_info().string, OS.get_executable_path()])
	_log("cmdline args: %s | user args: %s" % [OS.get_cmdline_args(), OS.get_cmdline_user_args()])
	for a: String in OS.get_cmdline_args():
		if a == "+connect_lobby":
			_connect_lobby_arg = "present: %s" % [OS.get_cmdline_args()]
	for v: String in ENV_VARS:
		_log("env %s=%s" % [v, OS.get_environment(v)])
	_log("display driver=%s screen=%s scale=%s touchscreen_available=%s" % [DisplayServer.get_name(),
		DisplayServer.screen_get_size(), DisplayServer.screen_get_scale(), DisplayServer.is_touchscreen_available()])
	for d: int in Input.get_connected_joypads():
		_log("joypad %d: %s %s" % [d, Input.get_joy_name(d), Input.get_joy_guid(d)])
	Input.joy_connection_changed.connect(func(d: int, c: bool) -> void:
		_log("joypad %d %s: %s" % [d, "connected" if c else "disconnected", Input.get_joy_name(d)]))


func _open_files() -> void:
	var dir := OS.get_executable_path().get_base_dir()
	if OS.has_feature("editor") or not DirAccess.dir_exists_absolute(dir):
		dir = OS.get_user_data_dir()
	var probe := FileAccess.open(dir.path_join("deck_probe_log.txt"), FileAccess.WRITE)
	if probe == null:
		dir = OS.get_user_data_dir()
		probe = FileAccess.open(dir.path_join("deck_probe_log.txt"), FileAccess.WRITE)
	_log_file = probe
	_report_path = dir.path_join("deck_probe_report.txt")


func _build_ui() -> void:
	var font := ThemeDB.fallback_font
	_header_label = Label.new()
	_header_label.position = Vector2(12, 6)
	_header_label.add_theme_font_size_override("font_size", 15)
	add_child(_header_label)

	_log_label = Label.new()
	_log_label.position = Vector2(12, 70)
	_log_label.size = Vector2(830, 500)
	_log_label.clip_text = true
	_log_label.add_theme_font_override("font", font)
	_log_label.add_theme_font_size_override("font_size", 12)
	_log_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.75))
	add_child(_log_label)

	_summary_label = Label.new()
	_summary_label.position = Vector2(860, 70)
	_summary_label.size = Vector2(410, 720)
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.add_theme_font_size_override("font_size", 12)
	add_child(_summary_label)

	var box := VBoxContainer.new()
	box.position = Vector2(12, 590)
	box.size = Vector2(830, 200)
	box.add_theme_constant_override("separation", 6)
	add_child(box)

	_line_edit = LineEdit.new()
	_line_edit.placeholder_text = "Type here (OSK test)"
	_line_edit.custom_minimum_size = Vector2(0, 40)
	_line_edit.focus_entered.connect(_open_osk)
	_line_edit.text_changed.connect(func(t: String) -> void:
		_osk_text_typed = t.length() > 0
		_dirty = true)
	box.add_child(_line_edit)

	var grid := GridContainer.new()
	grid.columns = 4
	box.add_child(grid)
	var row1 := grid
	_button(row1, "Open OSK", _open_osk)
	_button(row1, "Close OSK", func() -> void:
		_log("shell_open steam://close/keyboard -> %s" % error_string(OS.shell_open("steam://close/keyboard"))))
	var row2 := grid
	_button(row2, "Init Steam", _init_steam)
	_button(row2, "Overlay", func() -> void:
		if _steam != null:
			_steam.call("activateGameOverlay", "Friends")
			_log("activateGameOverlay(Friends) called"))
	var row3 := grid
	_button(row3, "Host + invite", _host_lobby)
	_button(row3, "Clear touches", func() -> void:
		_touches.clear()
		queue_redraw())
	var row4 := grid
	_button(row4, "Fullscreen ⇄", _toggle_fullscreen)
	_button(row4, "Quit (writes report)", func() -> void:
		_write_report()
		get_tree().quit())


func _button(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(200, 44)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)


func _input(event: InputEvent) -> void:
	var now := Time.get_ticks_msec()
	var steam_on := _steam != null and _steam_status.begins_with("OK")
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		_touch_events += 1
		_touch_indices_seen[t.index] = true
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		_max_touches = maxi(_max_touches, _touches.size())
		_log("TOUCH idx=%d pressed=%s pos=%s now_down=%d" % [t.index, t.pressed, t.position.round(), _touches.size()])
		if steam_on: _inputs_after_steam.touch += 1
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_drag_events += 1
		_touches[d.index] = d.position
		_max_touches = maxi(_max_touches, _touches.size())
		queue_redraw()
	elif event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		if m.device == InputEvent.DEVICE_ID_EMULATION:
			_mouse_motion_emulated += 1
		else:
			_mouse_motion_real += 1
			_note_mouse(now)
			if steam_on: _inputs_after_steam.mouse += 1
		_check_corners()
		if now - _last_motion_log_ms > 300:
			_last_motion_log_ms = now
			_log("MOTION dev=%d pos=%s window_px=%s" % [m.device, m.position.round(), _mouse_window_px()])
	elif event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		var key := "button %d dev %d%s" % [b.button_index, b.device, " (emulated from touch)" if b.device == InputEvent.DEVICE_ID_EMULATION else ""]
		_mouse_buttons_seen[key] = true
		if b.device != InputEvent.DEVICE_ID_EMULATION:
			_note_mouse(now)
			if steam_on: _inputs_after_steam.mouse += 1
		_log("MOUSEBTN %s pressed=%s pos=%s" % [key, b.pressed, b.position.round()])
	elif event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		_joy_buttons_seen["%d (%s)" % [j.button_index, _joy_button_name(j.button_index)]] = true
		_note_joy(now)
		if steam_on: _inputs_after_steam.joy += 1
		_log("JOYBTN dev=%d btn=%d %s pressed=%s" % [j.device, j.button_index, _joy_button_name(j.button_index), j.pressed])
	elif event is InputEventJoypadMotion:
		var a := event as InputEventJoypadMotion
		var id := "%d:%d" % [a.device, a.axis]
		var state := 0 if absf(a.axis_value) < 0.5 else int(signf(a.axis_value))
		if _joy_axis_state.get(id, 0) != state:
			_joy_axis_state[id] = state
			_joy_axes_seen[a.axis] = true
			_note_joy(now)
			if steam_on: _inputs_after_steam.joy += 1
			_log("JOYAXIS dev=%d axis=%d value=%.2f" % [a.device, a.axis, a.axis_value])
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.echo:
			return
		var desc := "%s (keycode %d, physical %d '%s', label '%s')" % [OS.get_keycode_string(k.keycode), k.keycode,
			k.physical_keycode, OS.get_keycode_string(k.physical_keycode), OS.get_keycode_string(k.key_label)]
		_keys_seen[desc] = true
		if steam_on: _inputs_after_steam.key += 1
		_log("KEY %s pressed=%s dev=%d" % [desc, k.pressed, k.device])
		if k.pressed and k.keycode == KEY_F11:
			_toggle_fullscreen()
		if k.pressed and k.keycode == KEY_Q and k.ctrl_pressed:
			_write_report()
			get_tree().quit()
	else:
		_log("OTHER %s" % event.as_text())
	_dirty = true


func _note_mouse(now: int) -> void:
	_last_mouse_ms = now
	if now - _last_joy_ms < 2000:
		_mouse_and_joy_interleaved = true


func _note_joy(now: int) -> void:
	_last_joy_ms = now
	if now - _last_mouse_ms < 2000:
		_mouse_and_joy_interleaved = true


func _mouse_window_px() -> Vector2i:
	return DisplayServer.mouse_get_position() - DisplayServer.window_get_position()


func _check_corners() -> void:
	var p := _mouse_window_px()
	var s := DisplayServer.window_get_size()
	var near_l := p.x <= 1
	var near_r := p.x >= s.x - 2
	var near_t := p.y <= 1
	var near_b := p.y >= s.y - 2
	var hit: Array[bool] = [near_t and near_l, near_t and near_r, near_b and near_l, near_b and near_r]
	for i in 4:
		if hit[i] and not _corners[i]:
			_corners[i] = true
			_log("CORNER %d reached at window_px=%s (window %s)" % [i, p, s])
			queue_redraw()


func _joy_button_name(i: int) -> String:
	const NAMES := ["A", "B", "X", "Y", "BACK", "GUIDE", "START", "LSTICK", "RSTICK", "LB", "RB", "DPAD_UP",
		"DPAD_DOWN", "DPAD_LEFT", "DPAD_RIGHT", "MISC1", "PADDLE1", "PADDLE2", "PADDLE3", "PADDLE4", "TOUCHPAD"]
	return NAMES[i] if i >= 0 and i < NAMES.size() else "?"


func _open_osk() -> void:
	var env := OS.get_environment("SDL_ENABLE_STEAM_SCREEN_KEYBOARD")
	var err := OS.shell_open(OSK_URL)
	_osk_result = "shell_open -> %s (SDL_ENABLE_STEAM_SCREEN_KEYBOARD='%s')" % [error_string(err), env]
	_log("OSK " + _osk_result)
	_dirty = true


func _toggle_fullscreen() -> void:
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
	_log("window mode -> %s" % ("windowed" if fs else "fullscreen"))


func _init_steam() -> void:
	if _steam != null:
		return
	if not Engine.has_singleton("Steam"):
		_steam_status = "GodotSteam singleton missing (extension not loaded)"
		_log(_steam_status)
		return
	_steam = Engine.get_singleton("Steam")
	var r: Dictionary = _steam.call("steamInitEx", APP_ID, true)
	_steam_status = ("OK " if int(r.get("status", -1)) == 0 else "FAILED ") + str(r)
	_log("steamInitEx(480) -> %s" % r)
	if not _steam_status.begins_with("OK"):
		_dirty = true
		return
	_steam_info = "persona=%s steam_id=%s app_id=%s overlay_enabled=%s launch_cmdline='%s'" % [
		_steam.call("getPersonaName"), _steam.call("getSteamID"), _steam.call("getAppID"),
		_steam.call("isOverlayEnabled"), _steam.call("getLaunchCommandLine")]
	_log("steam " + _steam_info)
	_log("env after init: SteamGameId=%s SteamAppId=%s" % [OS.get_environment("SteamGameId"), OS.get_environment("SteamAppId")])
	_steam.connect("overlay_toggled", func(active: bool, user_initiated: bool, app_id: int) -> void:
		_overlay_toggled = true
		_log("SIGNAL overlay_toggled active=%s user=%s app=%d" % [active, user_initiated, app_id])
		_dirty = true)
	_steam.connect("lobby_created", func(result: int, lobby_id: int) -> void:
		_log("SIGNAL lobby_created result=%d lobby=%d" % [result, lobby_id])
		if result == 1:
			_lobby_id = lobby_id
			_steam.call("activateGameOverlayInviteDialog", lobby_id)
			_log("activateGameOverlayInviteDialog(%d) called" % lobby_id)
		_dirty = true)
	_steam.connect("lobby_invite", func(inviter: int, lobby: int, game: int) -> void:
		_lobby_invite_seen = "inviter=%d lobby=%d game=%d" % [inviter, lobby, game]
		_log("SIGNAL lobby_invite " + _lobby_invite_seen)
		_dirty = true)
	_steam.connect("join_requested", func(lobby_id: int, steam_id: int) -> void:
		_join_requested_seen = "lobby=%d from=%d" % [lobby_id, steam_id]
		_log("SIGNAL join_requested " + _join_requested_seen + " -> joinLobby")
		_steam.call("joinLobby", lobby_id)
		_dirty = true)
	_steam.connect("lobby_joined", func(lobby: int, _perm: int, _locked: bool, response: int) -> void:
		_lobby_joined_seen = "lobby=%d response=%d (1 = success)" % [lobby, response]
		_log("SIGNAL lobby_joined " + _lobby_joined_seen)
		_dirty = true)
	_dirty = true


func _host_lobby() -> void:
	if _steam == null:
		_init_steam()
	if _steam == null or not _steam_status.begins_with("OK"):
		return
	var invisible := ClassDB.class_get_integer_constant("Steam", "LOBBY_TYPE_INVISIBLE")
	_steam.call("createLobby", invisible, 4)
	_log("createLobby(INVISIBLE=%d, 4) called" % invisible)


func _process(_delta: float) -> void:
	var wall := Time.get_unix_time_from_system()
	var tick := Time.get_ticks_msec()
	var gap := (wall - _last_wall) - (tick - _last_tick) / 1000.0
	if gap > 3.0:
		var s := "wall clock jumped %.1f s past monotonic (suspend?)" % gap
		_suspend_gaps.append(s)
		_log(s)
		_dirty = true
	_last_wall = wall
	_last_tick = tick
	_header_label.text = "TabWith Deck probe   |   screen %s  window %s %s  driver %s   |   F11 fullscreen, Ctrl+Q quit\nreport: %s" % [
		DisplayServer.screen_get_size(), DisplayServer.window_get_size(),
		"FULLSCREEN" if DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN else "windowed",
		DisplayServer.get_name(), _report_path]
	if _dirty:
		_summary_label.text = _summary()
		if tick - _last_report_ms > 1000:
			_write_report()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED:
			var s := "notification %d at %s" % [what, Time.get_time_string_from_system()]
			_focus_events.append(s)
			_log(s)
			_dirty = true
		NOTIFICATION_WM_CLOSE_REQUEST:
			_write_report()


func _draw() -> void:
	for idx: int in _touches:
		var c: Color = TOUCH_COLORS[idx % TOUCH_COLORS.size()]
		var p: Vector2 = _touches[idx]
		draw_circle(p, 46, Color(c, 0.35))
		draw_arc(p, 46, 0, TAU, 48, c, 3)
		draw_string(ThemeDB.fallback_font, p + Vector2(-8, 8), str(idx), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
	var vs := get_viewport_rect().size
	var pts: Array[Vector2] = [Vector2.ZERO, Vector2(vs.x - 24, 0), Vector2(0, vs.y - 24), vs - Vector2(24, 24)]
	for i in 4:
		draw_rect(Rect2(pts[i], Vector2(24, 24)), Color.LIME_GREEN if _corners[i] else Color.DIM_GRAY)


func _summary() -> String:
	var yn := func(b: bool) -> String: return "YES" if b else "no"
	var lines: PackedStringArray = []
	lines.append("== Q1 multi-touch ==")
	lines.append("ScreenTouch events: %d, drags: %d, indices seen: %s, MAX SIMULTANEOUS: %d" % [_touch_events, _drag_events, _touch_indices_seen.keys(), _max_touches])
	lines.append("mouse motion emulated-from-touch: %d" % _mouse_motion_emulated)
	lines.append("== Q2 trackpad mouse + R2 alongside gamepad ==")
	lines.append("real mouse motion: %d, mouse buttons: %s" % [_mouse_motion_real, _mouse_buttons_seen.keys()])
	lines.append("joy buttons: %s, joy axes: %s" % [_joy_buttons_seen.keys(), _joy_axes_seen.keys()])
	lines.append("mouse and joypad interleaved (<2 s apart): %s" % yn.call(_mouse_and_joy_interleaved))
	lines.append("== Q3 back paddles as keys ==")
	lines.append("keys seen: %s" % ["\n  " + "\n  ".join(PackedStringArray(_keys_seen.keys())) if _keys_seen.size() > 0 else "none"])
	lines.append("== Q4 on-screen keyboard ==")
	lines.append("%s; text typed into field: %s" % [_osk_result, yn.call(_osk_text_typed)])
	lines.append("== Q5 1280x800 fullscreen ==")
	lines.append("screen %s window %s mode %d; corners reached TL TR BL BR: %s" % [DisplayServer.screen_get_size(), DisplayServer.window_get_size(), DisplayServer.window_get_mode(), _corners])
	lines.append("== Q6 Steam on App ID 480 ==")
	lines.append("init: %s" % _steam_status)
	if _steam_info != "": lines.append(_steam_info)
	lines.append("overlay_toggled seen: %s; hosted lobby: %d" % [yn.call(_overlay_toggled), _lobby_id])
	lines.append("lobby_invite: %s; JOIN_REQUESTED: %s; lobby_joined: %s" % [_lobby_invite_seen if _lobby_invite_seen else "no", _join_requested_seen if _join_requested_seen else "no", _lobby_joined_seen if _lobby_joined_seen else "no"])
	lines.append("+connect_lobby on cmdline: %s" % (_connect_lobby_arg if _connect_lobby_arg else "no"))
	lines.append("inputs after Steam init: %s" % _inputs_after_steam)
	lines.append("== extra ==")
	lines.append("suspend gaps: %s; focus notifications: %d" % [_suspend_gaps, _focus_events.size()])
	return "\n".join(lines)


func _write_report() -> void:
	_last_report_ms = Time.get_ticks_msec()
	_dirty = false
	var f := FileAccess.open(_report_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string("TabWith Deck probe report, %s\n\n" % Time.get_datetime_string_from_system())
	f.store_string(_summary() + "\n\n== env ==\n")
	for v: String in ENV_VARS:
		f.store_string("%s=%s\n" % [v, OS.get_environment(v)])
	f.store_string("display=%s joypads=%s\n" % [DisplayServer.get_name(), Input.get_connected_joypads().map(func(d: int) -> String: return Input.get_joy_name(d))])


func _log(s: String) -> void:
	var line := "%7.2f %s" % [Time.get_ticks_msec() / 1000.0, s]
	print(line)
	if _log_file != null:
		_log_file.store_line(line)
		_log_file.flush()
	_log_lines.append(line)
	if _log_lines.size() > LOG_LINES:
		_log_lines.remove_at(0)
	if _log_label != null:
		_log_label.text = "\n".join(_log_lines)
