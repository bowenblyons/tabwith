extends AudioStreamPlayer
# Throwaway listening probe. Only the scheduler thread touches the running voices.
const HAT = preload("hat.ogg")
const KICK = preload("kick.ogg")
const SNARE = preload("snare.ogg")
const GUITAR = preload("guitar.ogg")
const TEMPOS = [90, 120, 150, 180]
const RIFF = [0, 2, 3, 2, 0, 0, 7, 5, 3, 3, 7, 7, 5, 3, 2, -2]
var worker := Thread.new()
var cancel := Semaphore.new()
var tempo := 1
var running := false
var status := Label.new()
var latency := 0.0
var half_mix := 0.0

func _ready():
	get_tree().auto_accept_quit = false
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = 32
	stream = poly
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.add_child(status)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 28)
	change(0, false)

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		finish()

func finish():
	set_process_input(false)
	halt()
	# Let the audio server release active voices before shutdown.
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

func _input(event):
	if event.is_action_pressed("ui_cancel"):
		finish()
	elif event.is_action_pressed("ui_left"):
		change(-1, running)
	elif event.is_action_pressed("ui_right"):
		change(1, running)
	elif event.is_action_pressed("ui_accept"):
		change(0, not running)

func halt():
	if worker.is_started():
		cancel.post()
		worker.wait_to_finish()
	stop()

func _exit_tree():
	halt()

func change(delta_tempo, start):
	halt()
	tempo = wrapi(tempo + delta_tempo, 0, TEMPOS.size())
	running = start
	latency = AudioServer.get_output_latency()
	half_mix = (AudioServer.get_time_since_last_mix() + AudioServer.get_time_to_next_mix()) / 2.0
	if running:
		play()
		worker.start(schedule.bind(get_stream_playback(), 15.0 / TEMPOS[tempo]))
	status.text = """TABWITH    /    TIMING PROTOTYPE

Do the sixteenths stay even when the guitar slides?

%s     ·     %d BPM

Left / Right    Change tempo       Space / A    Play or stop       Esc / B    Quit

%s    ·    %.1f ms reported output latency

FreePats   ·   Guitar FSBS (CC0)   ·   MuldjordKit by Lars Muldjord (CC BY 4.0)
Trimmed mono samples   ·   creativecommons.org/licenses/by/4.0/""" % [
		"PLAYING" if running else "STOPPED", TEMPOS[tempo],
		AudioServer.get_driver_name(), latency * 1000]
	print(status.text)

func schedule(voices: AudioStreamPlaybackPolyphonic, step: float):
	# Target audible time. Submit at the mix boundary nearest each ideal onset.
	var origin := Time.get_ticks_usec() * 1e-6 + latency + 0.1
	var index := 0
	var guitar := -1
	var slide := 0
	while not cancel.try_wait():
		var last_mix := Time.get_ticks_usec() * 1e-6 - AudioServer.get_time_since_last_mix()
		var horizon := last_mix + latency + 3.0 * half_mix - origin
		var due := (index + slide / 8.0) * step
		if horizon < due:
			OS.delay_usec(500)
			continue
		var i := index % 16
		if slide == 0:
			voices.play_stream(HAT, 0, -2 if i % 4 == 0 else -6)
			if i in [0, 3, 6, 8, 10, 15]:
				voices.play_stream(KICK, 0, -10)
			if i in [4, 12]:
				voices.play_stream(SNARE, 0, -11)
			if i == 1: # Hammer-on without reattacking.
				voices.set_stream_pitch_scale(guitar, pow(2.0, RIFF[i] / 12.0))
			elif i != 10:
				if guitar != -1:
					voices.stop_stream(guitar)
				guitar = voices.play_stream(GUITAR, 0, -18, pow(2.0, RIFF[i] / 12.0))
		else:
			voices.set_stream_pitch_scale(guitar, pow(2.0, (3.0 + slide * 0.5) / 12.0))
		if i == 9 and slide < 8:
			slide += 1
		else:
			index += 1
			slide = 0
