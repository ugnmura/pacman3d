extends Node
## Lightweight zero-asset procedural arcade sound synthesizer using
## AudioStreamWAV buffers generated cleanly at startup (0 KB on disk, zero
## runtime audio glitching, full Master Volume control via Events).

var _sounds := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx := 0
var _waka_flip := false


func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)

	_build_sounds()
	Events.settings_changed.connect(_apply_volume)
	_apply_volume()


func _apply_volume() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx >= 0:
		var v := clampf(Events.master_volume, 0.0, 1.0)
		AudioServer.set_bus_mute(idx, v <= 0.005)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


func _build_sounds() -> void:
	_sounds["waka_a"] = _synth_sweep(290.0, 460.0, 0.075, "triangle", 0.24)
	_sounds["waka_b"] = _synth_sweep(440.0, 260.0, 0.075, "triangle", 0.24)
	_sounds["power"] = _synth_chord([220.0, 330.0, 440.0, 660.0], 0.42, 0.30)
	_sounds["ghost_1"] = _synth_sweep(420.0, 960.0, 0.22, "sine", 0.32)
	_sounds["ghost_2"] = _synth_sweep(520.0, 1180.0, 0.24, "sine", 0.32)
	_sounds["ghost_3"] = _synth_sweep(640.0, 1420.0, 0.26, "sine", 0.34)
	_sounds["ghost_4"] = _synth_sweep(780.0, 1760.0, 0.30, "sine", 0.36)
	_sounds["warp"] = _synth_sweep(520.0, 190.0, 0.20, "sine", 0.22)
	_sounds["die"] = _synth_sweep(480.0, 85.0, 0.65, "saw", 0.28)
	_sounds["clear"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.11, 0.28)
	_sounds["ui_click"] = _synth_sweep(620.0, 880.0, 0.045, "triangle", 0.16)
	_sounds["ui_hover"] = _synth_sweep(420.0, 480.0, 0.028, "sine", 0.08)


func play_waka() -> void:
	_waka_flip = not _waka_flip
	_play("waka_a" if _waka_flip else "waka_b", randf_range(0.97, 1.03))


func play_power_pellet() -> void:
	_play("power")


func play_ghost_eat(combo: int) -> void:
	var key := "ghost_" + str(clampi(combo, 1, 4))
	_play(key)


func play_warp() -> void:
	_play("warp")


func play_die() -> void:
	_play("die")


func play_stage_clear() -> void:
	_play("clear")


func play_ui_click() -> void:
	_play("ui_click")


func play_ui_hover() -> void:
	_play("ui_hover")


func _play(sound_name: String, pitch: float = 1.0) -> void:
	if not _sounds.has(sound_name) or _pool.is_empty():
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _sounds[sound_name]
	p.pitch_scale = pitch
	p.play()


func _synth_sweep(f0: float, f1: float, duration: float, wave: String, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var samples := int(rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	for i in samples:
		var t := float(i) / float(samples)
		var freq := lerpf(f0, f1, t)
		phase += TAU * freq / float(rate)
		var s := _wave_sample(phase, wave)
		var env := sin(minf(t * 14.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.35)
		var v := int(clampf(s * env * gain, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return _make_wav(data, rate)


func _synth_chord(freqs: Array, duration: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var samples := int(rate * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / float(samples)
		var sec := float(i) / float(rate)
		var s := 0.0
		for f in freqs:
			var f_now: float = float(f) * (1.0 + 0.12 * t)
			s += sin(TAU * f_now * sec)
		s /= float(freqs.size())
		var env := sin(minf(t * 18.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.1)
		var v := int(clampf(s * env * gain, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	return _make_wav(data, rate)


func _synth_arpeggio(notes: Array, step_dur: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var step_samples := int(rate * step_dur)
	var total := step_samples * notes.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	for n_idx in range(notes.size()):
		var freq: float = float(notes[n_idx])
		for i in step_samples:
			var t := float(i) / float(step_samples)
			var sec := float(i) / float(rate)
			var s := _wave_sample(TAU * freq * sec, "triangle") * 0.7 + sin(TAU * freq * 2.0 * sec) * 0.3
			var env := sin(minf(t * 16.0, 1.0) * PI * 0.5) * pow(1.0 - t, 0.9)
			var idx := (n_idx * step_samples + i) * 2
			data.encode_s16(idx, int(clampf(s * env * gain, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate)


func _wave_sample(phase: float, wave: String) -> float:
	match wave:
		"triangle":
			return (2.0 / PI) * asin(sin(phase))
		"saw":
			return 2.0 * (phase / TAU - floor(phase / TAU + 0.5))
		_:
			return sin(phase)


func _make_wav(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
