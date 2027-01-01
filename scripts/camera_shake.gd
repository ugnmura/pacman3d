class_name CameraShake
extends Node3D
## Port of CameraShake.cs. The original uses a Cinemachine Perlin "Basic
## MultiChannel" shaker whose amplitude/frequency gain is set to
## powerPelletCamShake (1) on power-pellet collect and back to 0 on end. We
## approximate it with a frame-driven Perlin offset on the camera.

@export var power_pellet_cam_shake := 1.0

var _enabled := false
var _target: Node3D = null
var _base_position := Vector3.ZERO
var _base_rotation := Vector3.ZERO
var _time := 0.0


func _ready() -> void:
	_target = get_parent() as Node3D
	if _target:
		_base_position = _target.position
		_base_rotation = _target.rotation
	Events.power_pellet_collect.connect(_enable_shake)
	Events.power_pellet_end.connect(_disable_shake)


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_enable_shake):
		Events.power_pellet_collect.disconnect(_enable_shake)
	if Events.power_pellet_end.is_connected(_disable_shake):
		Events.power_pellet_end.disconnect(_disable_shake)


func _process(delta: float) -> void:
	if _target == null:
		return
	if not _enabled or not Events.screen_shake_enabled:
		_target.position = _base_position
		_target.rotation = _base_rotation
		return
	_time += delta
	var p := fast_noise_3d_2d(_time)
	var amp := 0.05 * power_pellet_cam_shake
	_target.position = _base_position + Vector3(p.x, p.y, 0.0) * amp
	_target.rotation = _base_rotation + Vector3(p.y, p.x, 0.0) * amp * 0.5


# Cheap 2-D output from a Perlin-ish sum of sines (matches the Cinemachine
# multi-channel Perlin feel without a per-frame noise-texture allocation).
func fast_noise_3d_2d(t: float) -> Vector2:
	var x := sin(t * 21.7) * 0.5 + sin(t * 9.3) * 0.3 + sin(t * 43.1) * 0.2
	var y := cos(t * 17.3) * 0.5 + cos(t * 7.9) * 0.3 + cos(t * 31.7) * 0.2
	return Vector2(x, y)


func _enable_shake() -> void:
	_enabled = true
	if _target:
		_base_position = _target.position
		_base_rotation = _target.rotation


func _disable_shake() -> void:
	_enabled = false
	if _target:
		_target.position = _base_position
		_target.rotation = _base_rotation
