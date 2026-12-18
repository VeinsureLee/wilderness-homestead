extends Node
## 复古合成音效 + 动态环境氛围音轨（白天微风、夜晚虫鸣、雨声、篝火噼啪声）

const SAMPLE_RATE := 22050
const POOL_SIZE := 12

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _ambient_streams: Dictionary = {}
var _ambient_player: AudioStreamPlayer
var _fire_player: AudioStreamPlayer
var _current_ambient_key: String = ""
var _next_idx: int = 0
var muted: bool = false:
	set(v):
		muted = v
		if muted:
			if _ambient_player != null:
				_ambient_player.stop()
			if _fire_player != null:
				_fire_player.stop()

var _env_timer: float = 0.0

func _ready() -> void:
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.volume_db = -21.0
	add_child(_ambient_player)

	_fire_player = AudioStreamPlayer.new()
	_fire_player.volume_db = -22.0
	add_child(_fire_player)

	_build_default_sounds()
	_build_ambient_loops()

func _process(delta: float) -> void:
	if muted or not GameManager.in_game or TimeManager.paused:
		if _ambient_player.playing:
			_ambient_player.stop()
		if _fire_player.playing:
			_fire_player.stop()
		return

	_env_timer -= delta
	if _env_timer > 0.0:
		return
	_env_timer = 0.6

	var want_key := "day"
	if TimeManager.is_raining():
		want_key = "rain"
	elif TimeManager.is_night():
		want_key = "night"

	if want_key != _current_ambient_key or not _ambient_player.playing:
		_current_ambient_key = want_key
		_ambient_player.stream = _ambient_streams.get(want_key)
		if _ambient_player.stream != null:
			_ambient_player.play()

	var near_fire := false
	if GameManager.world_node != null and GameManager.player_node != null:
		var st: Dictionary = GameManager.world_node.get_nearby_stations(GameManager.player_node.global_position)
		near_fire = bool(st.get("campfire", false))
	if near_fire:
		if not _fire_player.playing:
			_fire_player.stream = _ambient_streams.get("fire")
			_fire_player.play()
	else:
		if _fire_player.playing:
			_fire_player.stop()

func play(sfx_name: String, pitch_variance: float = 0.08, volume_offset_db: float = 0.0) -> void:
	if muted or not _streams.has(sfx_name):
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	p.stream = _streams[sfx_name]
	p.pitch_scale = randf_range(1.0 - pitch_variance, 1.0 + pitch_variance)
	p.volume_db = -8.0 + volume_offset_db
	p.play()

func _build_default_sounds() -> void:
	_register("chop", _synth_tone(170.0, 75.0, 0.09, "noise_punch"))
	_register("mine", _synth_tone(620.0, 220.0, 0.10, "square"))
	_register("till", _synth_tone(140.0, 95.0, 0.11, "noise_punch"))
	_register("water", _synth_tone(320.0, 520.0, 0.14, "sine"))
	_register("pickup", _synth_tone(520.0, 880.0, 0.08, "sine"))
	_register("craft", _synth_arp([440.0, 554.0, 659.0], 0.06))
	_register("cook_done", _synth_arp([523.0, 659.0, 784.0, 1046.0], 0.07))
	_register("chest_open", _synth_arp([392.0, 523.0, 659.0, 784.0], 0.08))
	_register("equip", _synth_tone(360.0, 580.0, 0.09, "sine"))
	_register("eat", _synth_arp([330.0, 420.0], 0.07))
	_register("swing", _synth_tone(280.0, 110.0, 0.08, "noise_soft"))
	_register("bow_shoot", _synth_tone(720.0, 210.0, 0.10, "sine"))
	_register("dash", _synth_tone(240.0, 460.0, 0.10, "noise_soft"))
	_register("hit", _synth_tone(220.0, 90.0, 0.10, "square"))
	_register("hurt", _synth_tone(240.0, 100.0, 0.16, "saw"))
	_register("coin", _synth_arp([784.0, 1046.0], 0.07))
	_register("sleep", _synth_arp([392.0, 330.0, 262.0], 0.14))
	_register("ui_click", _synth_tone(640.0, 720.0, 0.04, "sine"))
	_register("error", _synth_tone(180.0, 130.0, 0.12, "saw"))

func _build_ambient_loops() -> void:
	_ambient_streams["day"] = _synth_ambient_loop("day", 2.4)
	_ambient_streams["night"] = _synth_ambient_loop("night", 2.4)
	_ambient_streams["rain"] = _synth_ambient_loop("rain", 2.0)
	_ambient_streams["fire"] = _synth_ambient_loop("fire", 1.8)

func _synth_ambient_loop(kind: String, duration: float) -> AudioStreamWAV:
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var s := 0.0
		if kind == "day":
			lp = lp * 0.94 + white * 0.06
			var breeze := lp * (0.5 + 0.5 * sin(t * TAU / duration))
			var bird := 0.0
			if t > 0.5 and t < 0.66:
				bird = sin(t * TAU * 1850.0) * 0.08 * sin((t - 0.5) / 0.16 * PI)
			s = breeze * 0.55 + bird
		elif kind == "night":
			lp = lp * 0.96 + white * 0.04
			var chirp_gate := maxf(0.0, sin(t * TAU * 3.0)) * maxf(0.0, sin(t * TAU * 18.0))
			var cricket := sin(t * TAU * 3600.0) * chirp_gate * 0.10
			s = lp * 0.30 + cricket
		elif kind == "rain":
			lp = lp * 0.78 + white * 0.22
			s = lp * 0.65
		elif kind == "fire":
			lp = lp * 0.88 + white * 0.12
			var crackle := white * 0.45 if rng.randf() < 0.008 else 0.0
			s = lp * 0.35 + crackle
		var pcm := int(clampf(s, -1.0, 1.0) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	wav.data = data
	return wav

func _register(sfx_name: String, fallback: AudioStreamWAV) -> void:
	var custom_path := "res://assets/sfx/%s.wav" % sfx_name
	if ResourceLoader.exists(custom_path):
		var loaded = load(custom_path)
		if loaded is AudioStream:
			_streams[sfx_name] = loaded
			return
	_streams[sfx_name] = fallback

func _synth_tone(f_start: float, f_end: float, duration: float, wave: String) -> AudioStreamWAV:
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f_start * 13.0 + f_end * 7.0)
	for i in range(samples):
		var t := float(i) / float(max(1, samples - 1))
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.6)
		var s := 0.0
		match wave:
			"sine":
				s = sin(phase)
			"square":
				s = 0.7 if sin(phase) >= 0.0 else -0.7
			"saw":
				s = fmod(phase / TAU, 1.0) * 2.0 - 1.0
			"noise_punch":
				s = (rng.randf_range(-1.0, 1.0) * 0.65 + sin(phase) * 0.35)
			"noise_soft":
				s = rng.randf_range(-0.6, 0.6)
		var pcm := int(clampf(s * env * 0.45, -1.0, 1.0) * 32767.0)
		data[i * 2] = pcm & 0xFF
		data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _synth_arp(freqs: Array, step_dur: float) -> AudioStreamWAV:
	var step_samples := int(SAMPLE_RATE * step_dur)
	var total := step_samples * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	for idx in range(freqs.size()):
		var freq := float(freqs[idx])
		for j in range(step_samples):
			var i := idx * step_samples + j
			var t := float(j) / float(max(1, step_samples - 1))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env := (1.0 - t * 0.75) * (1.0 - float(i) / float(total) * 0.3)
			var s := sin(phase) * 0.75 + sin(phase * 2.0) * 0.25
			var pcm := int(clampf(s * env * 0.42, -1.0, 1.0) * 32767.0)
			data[i * 2] = pcm & 0xFF
			data[i * 2 + 1] = (pcm >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
