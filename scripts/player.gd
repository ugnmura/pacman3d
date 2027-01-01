class_name Player
extends Node3D
## Port of Player.cs: power-pellet kill window, ghost-proximity glitch,
## death/respawn flow, ghost-kill slow motion, and game-clear handling.

@export var power_pellet_time := 15.0
@export var max_distance := 10.0
@export var glitchout_time := 1.0
@export var slomo_speed := 0.2
@export var slomo_duration := 0.5

var can_kill_ghost := false

var _post_processing: PlayerPostProcessing = null
var _power_pellet_timer: Timer = null
var _die_timer: Timer = null
var _reset_timer: Timer = null
var _slomo_timer: Timer = null


func _ready() -> void:
	_post_processing = get_node("../WorldView/Main Camera/PlayerPostProcessing") as PlayerPostProcessing
	# timers (port of UnityTimer)
	_power_pellet_timer = Timer.new(); _power_pellet_timer.one_shot = true; add_child(_power_pellet_timer)
	_die_timer = Timer.new(); _die_timer.one_shot = true; add_child(_die_timer)
	_reset_timer = Timer.new(); _reset_timer.one_shot = true; add_child(_reset_timer)
	_slomo_timer = Timer.new(); _slomo_timer.one_shot = true; add_child(_slomo_timer)

	Events.power_pellet_collect.connect(_on_power_pellet_collect)
	Events.player_die.connect(_on_die)
	Events.game_clear.connect(_on_game_clear)
	_power_pellet_timer.timeout.connect(_on_power_pellet_end)
	_slomo_timer.timeout.connect(_end_slomo)

	Ghost.reset_kill_count()
	Events.set_can_interact(true)
	Events.set_lives_left(3)


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_pellet_collect):
		Events.power_pellet_collect.disconnect(_on_power_pellet_collect)
	if Events.power_pellet_end.is_connected(_on_power_pellet_end):
		Events.power_pellet_end.disconnect(_on_power_pellet_end)
	if Events.player_die.is_connected(_on_die):
		Events.player_die.disconnect(_on_die)
	if Events.game_clear.is_connected(_on_game_clear):
		Events.game_clear.disconnect(_on_game_clear)


func _physics_process(_delta: float) -> void:
	if _post_processing and not can_kill_ghost:
		var ghosts := get_tree().get_nodes_in_group("ghosts")
		var closest_sq := INF
		for g in ghosts:
			var gp: Node3D = g
			var d := (gp.global_position - global_position).length_squared()
			if d < closest_sq:
				closest_sq = d
		var dist := sqrt(closest_sq) if closest_sq < INF else max_distance
		var val := 1.0 - clampf(dist / max_distance, 0.0, 1.0)
		_post_processing.set_glitch_intensity(val)


## Port of Player.OnTriggerEnter (ghost contact) -> handled here by the player
## Area3D body/area entered callbacks.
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
	if _post_processing:
		_post_processing.set_glitch_intensity(0)
	_power_pellet_timer.start(power_pellet_time)


func _on_power_pellet_end() -> void:
	can_kill_ghost = false
	Events.power_pellet_end.emit()


func _on_game_clear() -> void:
	Events.set_can_interact(false)


## Port of Player.OnDie.
func _on_die(lives_left: int) -> void:
	Events.set_can_interact(false)
	if lives_left != 0:
		_die_timer.start(glitchout_time)
		_die_timer.timeout.connect(_after_glitchout.bind(lives_left), CONNECT_ONE_SHOT)


func _after_glitchout(lives_left: int) -> void:
	# The player body is the root of the player scene (a PlayerMovement).
	var player_movement: PlayerMovement = get_tree().get_first_node_in_group("player") as PlayerMovement
	if _post_processing:
		_post_processing.reset_player()
	if player_movement:
		player_movement.reset_position()
	_reset_timer.start(Events.respawn_animation_time)
	_reset_timer.timeout.connect(_re_enable.bind(lives_left), CONNECT_ONE_SHOT)


func _re_enable(_lives_left: int) -> void:
	Events.set_can_interact(true)
