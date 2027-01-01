class_name PlayerInput
extends Node3D
## Reads WASD, Mouse Look, Arcade Dash ([Space]/[Shift]), Quick-Turn 180
## ([Q]/Right-Click), and Pause ([ESC]).

@export var mouse_sensitivity := 1.0
@export var rotation_clamp := 80.0
@export var cam_transform: Node3D = null

var x_rotation := 0.0
var _player: PlayerMovement = null
var _mouse_accum := Vector2.ZERO
var _had_capture := false


func _ready() -> void:
	_player = get_parent() as PlayerMovement
	if cam_transform == null:
		cam_transform = get_node_or_null("../Head") as Node3D


func _process(_delta: float) -> void:
	if Events.can_interact:
		_move_input()
		_apply_look()
		_pause_input()
		_pause_on_lost_capture()
	elif Engine.time_scale == 0.0:
		_pause_input()
	_apply_cam()


## Browsers keep Esc for themselves: it only releases the mouse, so pause then.
func _pause_on_lost_capture() -> void:
	if not OS.has_feature("web") or not Events.can_interact:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_had_capture = true
	elif _had_capture:
		_had_capture = false
		Events.pause_game.emit()


func _unhandled_input(event: InputEvent) -> void:
	# A browser only grants mouse capture in response to a click.
	if OS.has_feature("web") and event is InputEventMouseButton and event.pressed \
			and Events.can_interact and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_accum += event.relative
	elif Events.can_interact and _player:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_SPACE or event.keycode == KEY_SHIFT:
				_player.trigger_dash()
			elif event.keycode == KEY_Q:
				_player.trigger_quick_turn()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			_player.trigger_quick_turn()


func _apply_cam() -> void:
	x_rotation = clampf(x_rotation, -rotation_clamp, rotation_clamp)
	if cam_transform:
		cam_transform.rotation.x = deg_to_rad(x_rotation)


func _move_input() -> void:
	var sx := Input.get_axis("move_left", "move_right")
	var sz := Input.get_axis("move_up", "move_down")
	var move_input := Vector3(sx, 0.0, sz)
	if move_input.length_squared() > 1.0:
		move_input = move_input.normalized()
	_player.strafe_input = sx
	_player.dir = _player.global_transform.basis * move_input


func _apply_look() -> void:
	var sens := mouse_sensitivity * Events.mouse_sensitivity * 0.15
	var look := _mouse_accum * sens
	_mouse_accum = Vector2.ZERO
	if look == Vector2.ZERO:
		return
	_player.entity_rotation -= look.x
	x_rotation -= look.y


func _pause_input() -> void:
	if Input.is_action_just_pressed("pause"):
		Events.pause_game.emit()
