class_name PlayerMovement
extends Movement
## Enhanced first-person player movement with crisp acceleration, Arcade Dash
## ([Space]/[Shift]) with cooldown gauge, Quick-Turn 180 ([Q]/[RMB]), and
## strafe-tilt telemetry for tactile cornering.

const DASH_DURATION := 0.22
const DASH_COOLDOWN := 2.6
const DASH_SPEED_MULT := 2.15
const ACCEL_RATE := 24.0
const DECEL_RATE := 18.0

@export var power_pellet_speed := 0.0

var strafe_input := 0.0
var is_dashing := false

var _orig_speed := 0.0
var _dash_time_left := 0.0
var _dash_cd_left := 0.0
var _dash_dir := Vector3.ZERO
var _turn_remaining := 0.0


func _ready() -> void:
	super._ready()
	_orig_speed = speed
	Events.power_pellet_collect.connect(_on_power_pellet_collect)
	Events.power_pellet_end.connect(_on_power_pellet_end)
	PlayerRef.player = self
	Events.set_dash_state(1.0, false)


func _exit_tree() -> void:
	super._exit_tree()
	if Events.power_pellet_collect.is_connected(_on_power_pellet_collect):
		Events.power_pellet_collect.disconnect(_on_power_pellet_collect)
	if Events.power_pellet_end.is_connected(_on_power_pellet_end):
		Events.power_pellet_end.disconnect(_on_power_pellet_end)
	if PlayerRef.player == self:
		PlayerRef.player = null


func trigger_dash() -> void:
	if not can_interact or is_dashing or _dash_cd_left > 0.0:
		return
	is_dashing = true
	_dash_time_left = DASH_DURATION
	_dash_cd_left = DASH_COOLDOWN
	var forward := -global_transform.basis.z
	forward.y = 0.0
	_dash_dir = dir.normalized() if dir.length_squared() > 0.04 else forward.normalized()
	Sound.play_dash()
	Events.set_dash_state(0.0, true)


func trigger_quick_turn() -> void:
	if not can_interact or absf(_turn_remaining) > 10.0:
		return
	_turn_remaining = 180.0
	Sound.play_turn180()


func _physics_process(delta: float) -> void:
	if not can_interact:
		velocity = Vector3.ZERO
		return

	# Smooth 0.13s whip-turn 180
	if absf(_turn_remaining) > 0.01:
		var step := minf(absf(_turn_remaining), (180.0 / 0.13) * delta)
		entity_rotation += step
		_turn_remaining -= step

	# Dash timer & recharge
	if is_dashing:
		_dash_time_left -= delta
		if _dash_time_left <= 0.0:
			is_dashing = false
			Events.set_dash_state(1.0 - _dash_cd_left / DASH_COOLDOWN, false)
	elif _dash_cd_left > 0.0:
		_dash_cd_left = maxf(_dash_cd_left - delta, 0.0)
		Events.set_dash_state(1.0 - _dash_cd_left / DASH_COOLDOWN, false)

	var target_vel: Vector3
	if is_dashing:
		target_vel = _dash_dir * (speed * DASH_SPEED_MULT)
		velocity = target_vel
	else:
		target_vel = dir * speed
		var rate := ACCEL_RATE if dir.length_squared() > 0.01 else DECEL_RATE
		velocity.x = lerpf(velocity.x, target_vel.x, clampf(delta * rate, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, target_vel.z, clampf(delta * rate, 0.0, 1.0))
	velocity.y = 0.0
	move_and_slide()
	rotation.y = deg_to_rad(entity_rotation)


func reset_position() -> void:
	super.reset_position()
	is_dashing = false
	_dash_time_left = 0.0
	_dash_cd_left = 0.0
	_turn_remaining = 0.0
	Events.set_dash_state(1.0, false)


func get_direction() -> Vector2i:
	var absolute_dir: Vector3 = dir if dir.length_squared() > 1e-6 else -global_transform.basis.z
	var dir_2d := Vector2(absolute_dir.x, absolute_dir.z).normalized()
	var abs_x := absf(dir_2d.x)
	var abs_y := absf(dir_2d.y)
	if abs_x > abs_y:
		return Vector2i(1 if dir_2d.x > 0.0 else (-1 if dir_2d.x < 0.0 else 0), 0)
	elif abs_y > abs_x:
		return Vector2i(0, 1 if dir_2d.y > 0.0 else (-1 if dir_2d.y < 0.0 else 0))
	return Vector2i.ZERO


func _on_power_pellet_start() -> void:
	speed = power_pellet_speed


func _on_power_pellet_collect() -> void:
	_on_power_pellet_start()


func _on_power_pellet_end() -> void:
	speed = _orig_speed
