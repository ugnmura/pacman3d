class_name CameraShake
extends Node3D
## Drives continuous Power-Mode subtle shake plus decaying trauma impact punches
## (Dash, Power Pellet surge, Ghost Eat crunch, Damage hit).

@export var power_pellet_cam_shake := 1.0

var _enabled := false
var _target: Node3D = null
var _base_position := Vector3.ZERO
var _base_rotation := Vector3.ZERO
var _time := 0.0
var _trauma := 0.0


func _ready() -> void:
	_target = get_parent() as Node3D
	if _target:
		_base_position = _target.position
		_base_rotation = _target.rotation
	Events.power_pellet_collect.connect(_on_power_start)
	Events.power_pellet_end.connect(_disable_shake)
	Events.ghost_eaten_score.connect(_on_ghost_eaten)
	Events.player_die.connect(_on_player_die)
	Events.dash_state_changed.connect(_on_dash_state)


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_start):
		Events.power_pellet_collect.disconnect(_on_power_start)
	if Events.power_pellet_end.is_connected(_disable_shake):
		Events.power_pellet_end.disconnect(_disable_shake)
	if Events.ghost_eaten_score.is_connected(_on_ghost_eaten):
		Events.ghost_eaten_score.disconnect(_on_ghost_eaten)
	if Events.player_die.is_connected(_on_player_die):
		Events.player_die.disconnect(_on_player_die)
	if Events.dash_state_changed.is_connected(_on_dash_state):
		Events.dash_state_changed.disconnect(_on_dash_state)


func punch(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _process(delta: float) -> void:
	if _target == null:
		return
	var unscaled_dt := delta / maxf(Engine.time_scale, 0.05) if Engine.time_scale > 0.0 else 0.0
	_trauma = maxf(_trauma - unscaled_dt * 3.2, 0.0)

	var continuous_amp := (0.036 * power_pellet_cam_shake) if (_enabled and Events.screen_shake_enabled) else 0.0
	var punch_amp := (_trauma * _trauma * 0.14) if Events.screen_shake_enabled else 0.0
	var amp := continuous_amp + punch_amp

	if amp <= 0.0001:
		_target.position = _base_position
		_target.rotation = _base_rotation
		return

	_time += unscaled_dt
	var p := fast_noise_3d_2d(_time)
	_target.position = _base_position + Vector3(p.x, p.y, 0.0) * amp
	_target.rotation = _base_rotation + Vector3(p.y, p.x, p.x * 0.6) * amp * 0.5


func fast_noise_3d_2d(t: float) -> Vector2:
	var x := sin(t * 24.7) * 0.5 + sin(t * 11.3) * 0.3 + sin(t * 47.1) * 0.2
	var y := cos(t * 19.3) * 0.5 + cos(t * 8.9) * 0.3 + cos(t * 35.7) * 0.2
	return Vector2(x, y)


func _on_power_start() -> void:
	_enabled = true
	punch(0.45)


func _disable_shake() -> void:
	_enabled = false


func _on_ghost_eaten(_points: int, _combo: int) -> void:
	punch(0.72)


func _on_player_die(_lives: int) -> void:
	punch(0.85)


func _on_dash_state(_charge: float, active: bool) -> void:
	if active:
		punch(0.24)
