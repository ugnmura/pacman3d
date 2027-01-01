class_name Player
extends Node3D
## Port of Player.cs enhanced with live HUD telemetry (power-pellet countdown,
## danger proximity), smooth Power-Mode FOV kick, subtle first-person walk
## head-bob, and live graphics settings sync (FOV & Edge Outlines).

@export var power_pellet_time := 15.0
@export var max_distance := 10.0
@export var glitchout_time := 1.0
@export var slomo_speed := 0.22
@export var slomo_duration := 0.32

var can_kill_ghost := false

var _post_processing: PlayerPostProcessing = null
var _main_cam: Camera3D = null
var _edge_quad: MeshInstance3D = null
var _head: Node3D = null
var _body: PlayerMovement = null
var _power_pellet_timer: Timer = null
var _die_timer: Timer = null
var _reset_timer: Timer = null
var _slomo_timer: Timer = null
var _bob_phase := 0.0
var _heartbeat_cd := 0.0
var _power_warn_sec := 4


func _ready() -> void:
	_body = get_parent() as PlayerMovement
	_head = get_node_or_null("../Head") as Node3D
	_main_cam = get_node_or_null("../WorldView/Main Camera") as Camera3D
	_edge_quad = get_node_or_null("../WorldView/Main Camera/EdgeDetectQuad") as MeshInstance3D
	_post_processing = get_node("../WorldView/Main Camera/PlayerPostProcessing") as PlayerPostProcessing

	_power_pellet_timer = Timer.new(); _power_pellet_timer.one_shot = true; add_child(_power_pellet_timer)
	_die_timer = Timer.new(); _die_timer.one_shot = true; add_child(_die_timer)
	_reset_timer = Timer.new(); _reset_timer.one_shot = true; add_child(_reset_timer)
	_slomo_timer = Timer.new(); _slomo_timer.one_shot = true; _slomo_timer.ignore_time_scale = true; add_child(_slomo_timer)

	Events.power_pellet_collect.connect(_on_power_pellet_collect)
	Events.player_die.connect(_on_die)
	Events.game_clear.connect(_on_game_clear)
	Events.settings_changed.connect(_apply_settings)
	_power_pellet_timer.timeout.connect(_on_power_pellet_end)
	_slomo_timer.timeout.connect(_end_slomo)

	Ghost.reset_kill_count()
	power_pellet_time = maxf(15.0 - float(Events.stage - 1) * 1.2, 7.0)
	Events.power_pellet_duration = power_pellet_time
	Events.power_pellet_time_left = 0.0
	Events.danger_level = 0.0
	Events.set_can_interact(true)
	if Events.lives_left <= 0:
		Events.set_lives_left(3)
	_apply_settings()


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_pellet_collect):
		Events.power_pellet_collect.disconnect(_on_power_pellet_collect)
	if Events.player_die.is_connected(_on_die):
		Events.player_die.disconnect(_on_die)
	if Events.game_clear.is_connected(_on_game_clear):
		Events.game_clear.disconnect(_on_game_clear)
	if Events.settings_changed.is_connected(_apply_settings):
		Events.settings_changed.disconnect(_apply_settings)


func _apply_settings() -> void:
	if _edge_quad:
		_edge_quad.visible = Events.edge_outlines_enabled
	if _main_cam and not can_kill_ghost:
		_main_cam.fov = Events.fov


func _process(delta: float) -> void:
	# Sync power pellet countdown for HUD, ghost warning blink, and 3-2-1 audio tick
	if can_kill_ghost and _power_pellet_timer and not _power_pellet_timer.is_stopped():
		var left := _power_pellet_timer.time_left
		Events.power_pellet_time_left = left
		if left <= 3.05:
			var sec_i := int(ceil(left))
			if sec_i < _power_warn_sec and sec_i >= 1:
				_power_warn_sec = sec_i
				Sound.play_power_warning(sec_i)
		else:
			_power_warn_sec = 4
	else:
		Events.power_pellet_time_left = 0.0
		_power_warn_sec = 4

	# Smooth Power Mode (+10 deg) & Dash (+11 deg) FOV kick
	if _main_cam:
		var fov_boost := (10.0 if can_kill_ghost else 0.0) + (11.0 if (_body and _body.is_dashing) else 0.0)
		var target_fov := Events.fov + fov_boost
		var lerp_rate := 14.0 if (_body and _body.is_dashing) else 6.5
		_main_cam.fov = lerpf(_main_cam.fov, target_fov, clampf(delta * lerp_rate, 0.0, 1.0))

	# Tactile first-person walk head-bob + subtle strafe roll tilt
	if _head and _body:
		var horiz_speed := Vector2(_body.velocity.x, _body.velocity.z).length()
		if Events.can_interact and horiz_speed > 0.5:
			var rate := 10.5 if not can_kill_ghost else 14.0
			_bob_phase += delta * rate
			_head.position.y = lerpf(_head.position.y, sin(_bob_phase) * 0.045, clampf(delta * 12.0, 0.0, 1.0))
		else:
			_head.position.y = lerpf(_head.position.y, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		var target_roll := deg_to_rad(-_body.strafe_input * 1.85) if Events.can_interact else 0.0
		_head.rotation.z = lerpf(_head.rotation.z, target_roll, clampf(delta * 11.0, 0.0, 1.0))

	# Tense rhythmic heartbeat pulse when a deadly ghost gets close
	if Events.can_interact and not can_kill_ghost and Events.danger_level > 0.48:
		_heartbeat_cd -= delta
		if _heartbeat_cd <= 0.0:
			Sound.play_heartbeat(Events.danger_level)
			_heartbeat_cd = lerpf(0.56, 0.24, clampf((Events.danger_level - 0.48) / 0.52, 0.0, 1.0))
	else:
		_heartbeat_cd = 0.0


func _physics_process(_delta: float) -> void:
	if _post_processing and not can_kill_ghost:
		var ghosts := get_tree().get_nodes_in_group("ghosts")
		var closest_sq := INF
		for g in ghosts:
			var gp: Node3D = g
			var gs := gp.get_node_or_null("Ghost") as Ghost
			if gs and gs.is_dead:
				continue
			var d := (gp.global_position - global_position).length_squared()
			if d < closest_sq:
				closest_sq = d
		var dist := sqrt(closest_sq) if closest_sq < INF else max_distance
		var val := 1.0 - clampf(dist / max_distance, 0.0, 1.0)
		Events.danger_level = val
		_post_processing.set_glitch_intensity(val)
	else:
		Events.danger_level = 0.0


func _on_ghost_entered(ghost: Node3D) -> void:
	if not Events.can_interact:
		return
	var ghost_script := ghost.get_node_or_null("Ghost") as Ghost
	if ghost_script == null:
		return
	if not ghost_script.is_dead:
		if can_kill_ghost:
			if _post_processing:
				_post_processing.create_shock_wave()
			ghost_script.die()
			# Reward aggressive ghost hunting: +1.2s bonus Power Mode time per ghost eaten!
			if _power_pellet_timer and not _power_pellet_timer.is_stopped():
				var new_left := minf(_power_pellet_timer.time_left + 1.2, power_pellet_time)
				_power_pellet_timer.start(new_left)
				Events.power_pellet_time_left = new_left
			Slomo.set_time_scale(slomo_speed)
			_slomo_timer.start(slomo_duration)
		else:
			var lives := Events.lives_left - 1
			Events.set_lives_left(lives)
			Events.player_die.emit(lives)


func _end_slomo() -> void:
	Slomo.set_time_scale(1.0)


func _on_power_pellet_collect() -> void:
	can_kill_ghost = true
	Ghost.reset_kill_count()
	Events.danger_level = 0.0
	Events.power_pellet_duration = power_pellet_time
	Events.power_pellet_time_left = power_pellet_time
	if _post_processing:
		_post_processing.set_glitch_intensity(0.0)
	_power_pellet_timer.start(power_pellet_time)


func _on_power_pellet_end() -> void:
	can_kill_ghost = false
	Events.power_pellet_time_left = 0.0
	Events.power_pellet_end.emit()


func _on_game_clear() -> void:
	Sound.play_stage_clear()
	Events.set_can_interact(false)


func _on_die(lives_left: int) -> void:
	Sound.play_die()
	Events.set_can_interact(false)
	Events.danger_level = 0.0
	if lives_left != 0:
		_die_timer.start(glitchout_time)
		_die_timer.timeout.connect(_after_glitchout.bind(lives_left), CONNECT_ONE_SHOT)


func _after_glitchout(lives_left: int) -> void:
	Sound.play_music("game")
	var player_movement: PlayerMovement = get_tree().get_first_node_in_group("player") as PlayerMovement
	if _post_processing:
		_post_processing.reset_player()
	if player_movement:
		player_movement.reset_position()
	_reset_timer.start(Events.respawn_animation_time)
	_reset_timer.timeout.connect(_re_enable.bind(lives_left), CONNECT_ONE_SHOT)


func _re_enable(_lives_left: int) -> void:
	Events.set_can_interact(true)
