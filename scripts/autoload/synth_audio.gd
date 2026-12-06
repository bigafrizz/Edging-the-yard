extends Node
## Procedural synthesized audio manager for tactile engine purr, pull-cord, sparks, and radio.
## Runs cleanly with zero external audio assets and stays silent in headless test mode.

var _engine_player: AudioStreamPlayer
var _engine_playback: AudioStreamGeneratorPlayback
var _sfx_player: AudioStreamPlayer
var _sfx_playback: AudioStreamGeneratorPlayback

var _engine_phase: float = 0.0
var _target_rpm_norm: float = 0.0
var _engine_running: bool = false
var _engine_is_four_stroke: bool = false
var _sample_rate: float = 22050.0
var _audio_enabled: bool = true

var _radio_stations: Array[Dictionary] = [
	{"name": "OFF", "track": "Silence — just birds and grass"},
	{"name": "94.7 Suburban Classic", "track": "Curb Appeal Blues (Instrumental)"},
	{"name": "101.3 HOA Talk AM", "track": "Caller complains about 4mm dandelion overhang"},
	{"name": "88.5 Lo-Fi Mow", "track": "2-Stroke Rain & Fresh Clippings"},
]
var _radio_index: int = 0


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		_audio_enabled = false
		return

	_engine_player = AudioStreamPlayer.new()
	var eng_stream := AudioStreamGenerator.new()
	eng_stream.mix_rate = _sample_rate
	eng_stream.buffer_length = 0.1
	_engine_player.stream = eng_stream
	_engine_player.volume_db = -14.0
	add_child(_engine_player)
	_engine_player.play()
	_engine_playback = _engine_player.get_stream_playback() as AudioStreamGeneratorPlayback

	_sfx_player = AudioStreamPlayer.new()
	var sfx_stream := AudioStreamGenerator.new()
	sfx_stream.mix_rate = _sample_rate
	sfx_stream.buffer_length = 0.2
	_sfx_player.stream = sfx_stream
	_sfx_player.volume_db = -10.0
	add_child(_sfx_player)
	_sfx_player.play()
	_sfx_playback = _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _process(_delta: float) -> void:
	if not _audio_enabled or _engine_playback == null:
		return
	var frames := _engine_playback.get_frames_available()
	if frames <= 0:
		return
	var base_freq := (52.0 if _engine_is_four_stroke else 78.0) + _target_rpm_norm * (130.0 if _engine_is_four_stroke else 195.0)
	var amp := (0.14 + _target_rpm_norm * 0.24) if _engine_running else 0.0
	for _i in range(frames):
		var sample := 0.0
		if amp > 0.001:
			_engine_phase = fmod(_engine_phase + base_freq / _sample_rate, 1.0)
			# Saw + sub-harmonic rumble approximates small gas engine pulse
			var saw := (_engine_phase * 2.0 - 1.0)
			var pulse := sin(_engine_phase * TAU * 0.5)
			sample = (saw * 0.55 + pulse * 0.45) * amp
		_engine_playback.push_frame(Vector2(sample, sample))


func set_engine_state(running: bool, rpm_norm: float, is_four_stroke: bool = false) -> void:
	_engine_running = running
	_target_rpm_norm = clampf(rpm_norm, 0.0, 1.0)
	_engine_is_four_stroke = is_four_stroke


func play_pull_cord(caught: bool) -> void:
	_push_burst(0.14, 180.0 if caught else 110.0, 0.28, true)


func play_spark_hit() -> void:
	_push_burst(0.06, 2600.0, 0.22, true)


func play_kickback_clank() -> void:
	_push_burst(0.12, 340.0, 0.35, false)


func play_bump_feed() -> void:
	_push_burst(0.05, 620.0, 0.2, false)


func play_plunge_cut() -> void:
	_push_burst(0.09, 140.0, 0.25, true)


func cycle_radio() -> Dictionary:
	_radio_index = (_radio_index + 1) % _radio_stations.size()
	var station: Dictionary = _radio_stations[_radio_index]
	EventBus.radio_changed.emit(String(station["name"]), String(station["track"]))
	return station


func get_current_radio() -> Dictionary:
	return _radio_stations[_radio_index]


func _push_burst(duration_sec: float, freq: float, amp: float, noisy: bool) -> void:
	if not _audio_enabled or _sfx_playback == null:
		return
	var count := mini(int(duration_sec * _sample_rate), _sfx_playback.get_frames_available())
	var phase := 0.0
	for i in range(count):
		var env := 1.0 - (float(i) / maxf(1.0, float(count)))
		phase += freq / _sample_rate
		var tone := sin(phase * TAU)
		if noisy:
			tone = tone * 0.45 + randf_range(-1.0, 1.0) * 0.55
		var s := tone * amp * env
		_sfx_playback.push_frame(Vector2(s, s))
