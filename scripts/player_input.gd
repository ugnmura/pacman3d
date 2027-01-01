class_name PlayerInput
extends Node3D
## Port of PlayerInput.cs + CameraMovement.cs (the look clamping).
## Reads WASD + mouse, drives the player dir/entityRotation and the camera
## pitch, and raises the pause event on Escape.

@export var mouse_sensitivity := 1.0
@export var rotation_clamp := 80.0
@export var cam_transform: Node3D = null

var x_rotation := 0.0
var _player: PlayerMovement = null
var _mouse_accum := Vector2.ZERO


func _ready() -> void:
	# The player body is the parent of this node (root of the player prefab).
	_player = get_parent() as PlayerMovement
	if cam_transform == null:
		cam_transform = get_node_or_null("../Head") as Node3D


func _process(_delta: float) -> void:
	# Original Update(): input when canInteract, pause allowed while paused.
	if Events.can_interact:
		_move_input()
		_apply_look()
		_pause_input()
	elif Engine.time_scale == 0.0:
		_pause_input()
	_apply_cam()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse_accum += event.relative


func _apply_cam() -> void:
	x_rotation = clampf(x_rotation, -rotation_clamp, rotation_clamp)
	if cam_transform:
		cam_transform.rotation.x = deg_to_rad(x_rotation)


func _move_input() -> void:
	# In Godot 3D, -Z is forward and +X is right.
	var move_input := Vector3(
		Input.get_axis("move_left", "move_right"), 0.0,
		Input.get_axis("move_up", "move_down")
	)
	if move_input.length_squared() > 1.0:
		move_input = move_input.normalized()
	_player.dir = _player.global_transform.basis * move_input


func _apply_look() -> void:
	# Scale mouse motion by OptionsMenu sensitivity (0..1) and a tuned factor
	# matching Unity's Mouse X/Y feel. Moving right (+X) decreases Godot Y yaw.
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
