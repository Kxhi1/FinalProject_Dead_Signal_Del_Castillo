extends Node
## Procedural retro/synth AudioManager for SFX and atmospheric area music.
## Uses AudioStreamGenerator so zero external .wav/.ogg assets are required.

const SAMPLE_RATE := 22050.0

var _music_player: AudioStreamPlayer
var _music_playback: AudioStreamGeneratorPlayback
var _current_theme := ""
var _music_phase := 0.0
var _music_lfo := 0.0
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_idx := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	gen.buffer_length = 0.25
	_music_player.stream = gen
	_music_player.volume_db = -18.0
	add_child(_music_player)

	for i in 6:
		var p := AudioStreamPlayer.new()
		var sgen := AudioStreamGenerator.new()
		sgen.mix_rate = SAMPLE_RATE
		sgen.buffer_length = 0.35
		p.stream = sgen
		p.volume_db = -9.0
		add_child(p)
		_sfx_pool.append(p)


func _process(delta: float) -> void:
	_music_player.volume_db = linear_to_db(maxf(0.001, 0.13 * GameState.master_volume * GameState.music_volume))
	if _current_theme == "" or not _music_player.playing:
		return
	if _music_playback == null:
		_music_playback = _music_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if _music_playback == null:
		return
	_fill_music_buffer(delta)


func play_music(theme: String) -> void:
	if theme == _current_theme and _music_player.playing:
		return
	_current_theme = theme
	if theme == "":
		_music_player.stop()
		_music_playback = null
		return
	if not _music_player.playing:
		_music_player.play()
	_music_playback = _music_player.get_stream_playback() as AudioStreamGeneratorPlayback


func _fill_music_buffer(_delta: float) -> void:
	var frames := _music_playback.get_frames_available()
	if frames <= 0:
		return
	var base_freq := 73.42  # D2
	var fifth_freq := 110.0
	match _current_theme:
		"menu":
			base_freq = 65.41; fifth_freq = 98.0
		"area1":
			base_freq = 61.74; fifth_freq = 92.5
		"area2":
			base_freq = 55.0; fifth_freq = 82.41
		"area3":
			base_freq = 82.41; fifth_freq = 123.47
		"boss":
			base_freq = 98.0; fifth_freq = 138.59
		"corridor":
			base_freq = 49.0; fifth_freq = 73.42
		"ending":
			base_freq = 110.0; fifth_freq = 164.81

	var dt := 1.0 / SAMPLE_RATE
	for i in frames:
		_music_phase += dt
		_music_lfo += dt * 0.45
		var pulse := 0.65 + 0.35 * sin(_music_lfo * TAU)
		var s1 := sin(_music_phase * base_freq * TAU) * 0.35
		var s2 := sin(_music_phase * fifth_freq * TAU) * 0.22 * pulse
		var s3 := sin(_music_phase * (base_freq * 2.0) * TAU) * 0.12
		var v := clampf((s1 + s2 + s3) * 0.45, -0.8, 0.8)
		_music_playback.push_frame(Vector2(v, v))


func play_sfx(sfx_name: String) -> void:
	if _sfx_pool.is_empty():
		return
	var p := _sfx_pool[_sfx_idx]
	_sfx_idx = (_sfx_idx + 1) % _sfx_pool.size()
	p.volume_db = linear_to_db(maxf(0.001, 0.35 * GameState.master_volume * GameState.sfx_volume))
	p.stop()
	p.play()
	var pb := p.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var duration := 0.12
	var f_start := 440.0
	var f_end := 220.0
	var noise := 0.0
	var wave := 0  # 0=sine, 1=square
	match sfx_name:
		"slash":
			duration = 0.10; f_start = 520.0; f_end = 160.0; noise = 0.35; wave = 1
		"heavy":
			duration = 0.18; f_start = 260.0; f_end = 75.0; noise = 0.45; wave = 1
		"hit":
			duration = 0.09; f_start = 180.0; f_end = 60.0; noise = 0.55; wave = 1
		"dash":
			duration = 0.11; f_start = 320.0; f_end = 640.0; noise = 0.25; wave = 0
		"jump":
			duration = 0.09; f_start = 240.0; f_end = 480.0; noise = 0.0; wave = 0
		"heal":
			duration = 0.24; f_start = 440.0; f_end = 880.0; noise = 0.0; wave = 0
		"pickup":
			duration = 0.22; f_start = 523.25; f_end = 1046.5; noise = 0.0; wave = 0
		"lever":
			duration = 0.14; f_start = 140.0; f_end = 90.0; noise = 0.2; wave = 1
		"hack_ok":
			duration = 0.20; f_start = 660.0; f_end = 990.0; noise = 0.0; wave = 0
		"hack_fail":
			duration = 0.22; f_start = 220.0; f_end = 110.0; noise = 0.3; wave = 1
		"parry":
			duration = 0.14; f_start = 1180.0; f_end = 760.0; noise = 0.1; wave = 1
		"defeat":
			duration = 0.45; f_start = 150.0; f_end = 45.0; noise = 0.15; wave = 0
		"ui_click":
			duration = 0.06; f_start = 620.0; f_end = 780.0; noise = 0.0; wave = 0

	var count := mini(int(duration * SAMPLE_RATE), pb.get_frames_available())
	var phase := 0.0
	for i in count:
		var t := float(i) / maxf(1.0, float(count))
		var freq := lerpf(f_start, f_end, t)
		phase += freq / SAMPLE_RATE
		var env := (1.0 - t) * (1.0 - t)
		var sig := sin(phase * TAU) if wave == 0 else (1.0 if fmod(phase, 1.0) < 0.5 else -1.0)
		if noise > 0.0:
			sig = lerpf(sig, randf_range(-1.0, 1.0), noise)
		var v := clampf(sig * env * 0.55, -0.9, 0.9)
		pb.push_frame(Vector2(v, v))
