extends Node
## Plays the effects and music loops rendered by tools/gen_audio.py.

const SFX_NAMES := ["waka_a", "waka_b", "power", "ghost_1", "ghost_2", "ghost_3", "ghost_4",
	"warp", "dash", "turn180", "bonus_spawn", "bonus_collect", "heartbeat", "power_warn",
	"die", "clear", "ui_click", "ui_hover"]
const MUSIC_DB := -11.0
const FADE := 0.45

var _sounds := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx := 0
var _waka_flip := false
var _music: AudioStreamPlayer = null
var _music_name := ""


func _ready() -> void:
	# UI clicks and music keep playing while the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for sound_name in SFX_NAMES:
		_sounds[sound_name] = load("res://audio/sfx/%s.wav" % sound_name)
	Events.settings_changed.connect(_apply_volume)
	Events.power_pellet_collect.connect(play_music.bind("power"))
	Events.power_pellet_end.connect(_on_power_end)
	_apply_volume()


func play_music(track: String) -> void:
	if track == _music_name:
		return
	_music_name = track
	_fade_out(_music)
	var stream := load("res://audio/music/%s.ogg" % track) as AudioStreamOggVorbis
	stream.loop = true
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = -40.0
	add_child(_music)
	_music.play()
	create_tween().set_ignore_time_scale().tween_property(_music, "volume_db", MUSIC_DB, FADE)


func stop_music() -> void:
	_music_name = ""
	_fade_out(_music)
	_music = null


func _fade_out(player: AudioStreamPlayer) -> void:
	if player == null:
		return
	var tween := create_tween().set_ignore_time_scale()
	tween.tween_property(player, "volume_db", -40.0, FADE)
	tween.tween_callback(player.queue_free)


func _on_power_end() -> void:
	if _music_name == "power":
		play_music("game")


func _apply_volume() -> void:
	var idx := AudioServer.get_bus_index("Master")
	if idx >= 0:
		var v := clampf(Events.master_volume, 0.0, 1.0)
		AudioServer.set_bus_mute(idx, v <= 0.005)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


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
	stop_music()
	_play("die")


func play_stage_clear() -> void:
	stop_music()
	_play("clear")


func play_ui_click() -> void:
	_play("ui_click")


func play_ui_hover() -> void:
	_play("ui_hover")


func _play(sound_name: String, pitch: float = 1.0) -> void:
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _sounds[sound_name]
	p.pitch_scale = pitch
	p.play()
