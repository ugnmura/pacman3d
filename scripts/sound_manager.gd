extends Node
## Lightweight zero-asset procedural arcade sound synthesizer using compact
## 16 kHz AudioStreamWAV buffers. UI sounds are ready immediately; gameplay
## sounds synthesize lazily on the next idle frame so startup stays instant!

const SAMPLE_RATE := 16000

var _sounds := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx := 0
var _waka_flip := false
var _gameplay_built := false


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)

	# Instant UI feedback (~1 ms), defer gameplay SFX off the boot frame
	_sounds["ui_click"] = _synth_sweep(620.0, 880.0, 0.042, "triangle", 0.16)
	_sounds["ui_hover"] = _synth_sweep(420.0, 480.0, 0.024, "sine", 0.08)
	Events.settings_changed.connect(_apply_volume)
	_apply_volume()
	call_deferred("_build_gameplay_sounds")


func _apply_volume() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx >= 0:
		var v := clampf(Events.master_volume, 0.0, 1.0)
		AudioServer.set_bus_mute(idx, v <= 0.005)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


func _build_gameplay_sounds() -> void:
	if _gameplay_built:
		return
	_gameplay_built = true
	_sounds["waka_a"] = _synth_sweep(290.0, 460.0, 0.068, "triangle", 0.24)
	_sounds["waka_b"] = _synth_sweep(440.0, 260.0, 0.068, "triangle", 0.24)
	_sounds["power"] = _synth_chord([220.0, 330.0, 440.0, 660.0], 0.36, 0.30)
	_sounds["ghost_1"] = _synth_sweep(420.0, 960.0, 0.20, "sine", 0.32)
	_sounds["ghost_2"] = _synth_sweep(520.0, 1180.0, 0.22, "sine", 0.32)
	_sounds["ghost_3"] = _synth_sweep(640.0, 1420.0, 0.24, "sine", 0.34)
	_sounds["ghost_4"] = _synth_sweep(780.0, 1760.0, 0.26, "sine", 0.36)
	_sounds["warp"] = _synth_sweep(520.0, 190.0, 0.18, "sine", 0.22)
	_sounds["dash"] = _synth_sweep(220.0, 680.0, 0.14, "triangle", 0.24)
	_sounds["turn180"] = _synth_sweep(340.0, 520.0, 0.08, "sine", 0.16)
	_sounds["bonus_spawn"] = _synth_arpeggio([587.33, 880.0], 0.085, 0.24)
	_sounds["bonus_collect"] = _synth_arpeggio([587.33, 783.99, 1174.66], 0.085, 0.30)
	_sounds["heartbeat"] = _synth_sweep(105.0, 62.0, 0.11, "sine", 0.20)
	_sounds["power_warn"] = _synth_sweep(740.0, 560.0, 0.065, "triangle", 0.18)
	_sounds["die"] = _synth_sweep(480.0, 85.0, 0.55, "saw", 0.28)
	_sounds["clear"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.10, 0.28)


func play_waka(streak: int = 0) -> void:
	_waka_flip = not _waka_flip
	var pitch_boost := minf(float(streak) * 0.008, 0.34)
	_play("waka_a" if _waka_flip else "waka_b", randf_range(0.98, 1.02) + pitch_boost)


func play_power_pellet() -> void:
	_play("power")


func play_ghost_eat(combo: int) -> void:
	_play("ghost_" + str(clampi(combo, 1, 4)))


func play_warp() -> void:
	_play("warp")


func play_dash() -> void:
	_play("dash", randf_range(0.96, 1.06))


func play_turn180() -> void:
	_play("turn180")


func play_bonus_spawn() -> void:
	_play("bonus_spawn")


func play_bonus_collect() -> void:
	_play("bonus_collect")


func play_heartbeat(intensity: float = 0.5) -> void:
	_play("heartbeat", lerpf(0.92, 1.18, clampf(intensity, 0.0, 1.0)))


func play_power_warning(sec_left: int) -> void:
	var pitch := 1.0 + float(3 - clampi(sec_left, 1, 3)) * 0.16
	_play("power_warn", pitch)


func play_die() -> void:
	_play("die")


func play_stage_clear() -> void:
	_play("clear")


func play_ui_click() -> void:
	_play("ui_click")


func play_ui_hover() -> void:
	_play("ui_hover")


func _play(sound_name: String, pitch: float = 1.0) -> void:
	if not _gameplay_built and not _sounds.has(sound_name):
		_build_gameplay_sounds()
	if not _sounds.has(sound_name) or _pool.is_empty():
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _sounds[sound_name]
	p.pitch_scale = pitch
	p.play()


func _synth_sweep(f0: float, f1: float, duration: float, wave: String, gain: float) -> AudioStreamWAV:
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var phase := 0.0
	var inv_n := 1.0 / float(samples)
	var tau_over_r := TAU / float(SAMPLE_RATE)
	for i in samples:
		var t := float(i) * inv_n
		phase += tau_over_r * lerpf(f0, f1, t)
		var s := _wave_sample(phase, wave)
		var env := minf(t * 14.0, 1.0) * (1.0 - t)
		data.encode_s16(i * 2, int(clampf(s * env * gain, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _synth_chord(freqs: Array, duration: float, gain: float) -> AudioStreamWAV:
	var samples := int(SAMPLE_RATE * duration)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var inv_n := 1.0 / float(samples)
	var inv_r := 1.0 / float(SAMPLE_RATE)
	var inv_f := 1.0 / float(freqs.size())
	for i in samples:
		var t := float(i) * inv_n
		var sec := float(i) * inv_r
		var s := 0.0
		for f in freqs:
			s += sin(TAU * float(f) * (1.0 + 0.12 * t) * sec)
		var env := minf(t * 16.0, 1.0) * (1.0 - t)
		data.encode_s16(i * 2, int(clampf(s * inv_f * env * gain, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _synth_arpeggio(notes: Array, step_dur: float, gain: float) -> AudioStreamWAV:
	var step_samples := int(SAMPLE_RATE * step_dur)
	var data := PackedByteArray()
	data.resize(step_samples * notes.size() * 2)
	var inv_n := 1.0 / float(step_samples)
	var inv_r := 1.0 / float(SAMPLE_RATE)
	for n_idx in range(notes.size()):
		var freq: float = float(notes[n_idx])
		var base := n_idx * step_samples
		for i in step_samples:
			var t := float(i) * inv_n
			var sec := float(i) * inv_r
			var s := _wave_sample(TAU * freq * sec, "triangle") * 0.7 + sin(TAU * freq * 2.0 * sec) * 0.3
			var env := minf(t * 16.0, 1.0) * (1.0 - t)
			data.encode_s16((base + i) * 2, int(clampf(s * env * gain, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _wave_sample(phase: float, wave: String) -> float:
	match wave:
		"triangle":
			var p := phase / TAU
			return 4.0 * absf(p - floor(p + 0.5)) - 1.0
		"saw":
			var p := phase / TAU
			return 2.0 * (p - floor(p + 0.5))
		_:
			return sin(phase)


func _make_wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
