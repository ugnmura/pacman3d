class_name PlayerMovement
extends Movement
## Port of PlayerMovement.cs. Adds the power-pellet speed boost and exposes the
## static Direction / Position the ghost targeting scripts rely on (routed here
## through the PlayerRef autoload).

@export var power_pellet_speed := 0.0

var _orig_speed := 0.0


func _ready() -> void:
	super._ready()
	_orig_speed = speed
	Events.power_pellet_collect.connect(_on_power_pellet_collect)
	Events.power_pellet_end.connect(_on_power_pellet_end)
	PlayerRef.player = self


func _exit_tree() -> void:
	super._exit_tree()
	if Events.power_pellet_collect.is_connected(_on_power_pellet_collect):
		Events.power_pellet_collect.disconnect(_on_power_pellet_collect)
	if Events.power_pellet_end.is_connected(_on_power_pellet_end):
		Events.power_pellet_end.disconnect(_on_power_pellet_end)
	if PlayerRef.player == self:
		PlayerRef.player = null


func get_direction() -> Vector2i:
	# Port of the PlayerMovement.Direction static property.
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
