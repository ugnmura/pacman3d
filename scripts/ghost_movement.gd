class_name GhostMovement
extends Movement
## Port of GhostMovement.cs: chase / scatter / frightened / eaten state machine,
## intersection-based pathing, scatter-target retarget timer, mode-change timer
## and the scatter probability decay. Faithful to the original including the
## (buggy) SwitchGhostMode branch that never inverts when coming from Eaten or
## Frightened (see README).

enum MovementMode { CHASE, SCATTER, FRIGHTENED, EATEN }

@export var mode: MovementMode = MovementMode.CHASE
@export var min_tile_distance := 0.1
@export var mode_change_interval := 10.0
@export var scatter_convergence_speed := 0.5
@export var scatter_probability := 1.0
@export var target_tile := Vector2.ZERO
@export var scatter_time_interval := 20.0

var is_in_intersection := false
var _ghost_targeting: GhostTargeting = null
var _scatter_timer := 0.0
var _mode_timer := 0.0
var _base_speed := 7.5


func is_eaten() -> bool:
	return mode == MovementMode.EATEN


func _ready() -> void:
	super._ready()
	_base_speed = speed if speed > 0.0 else 7.5
	_ghost_targeting = get_node_or_null("GhostTargeting") as GhostTargeting
	_scatter_timer = scatter_time_interval
	_mode_timer = mode_change_interval
	Events.power_pellet_collect.connect(_start_frightened_mode)
	Events.power_pellet_end.connect(_end_frightened_mode)


func _sync_mode_speed() -> void:
	match mode:
		MovementMode.FRIGHTENED:
			speed = _base_speed * 0.72
		MovementMode.EATEN:
			speed = _base_speed * 1.85
		_:
			speed = _base_speed


func _exit_tree() -> void:
	super._exit_tree()
	if Events.power_pellet_collect.is_connected(_start_frightened_mode):
		Events.power_pellet_collect.disconnect(_start_frightened_mode)
	if Events.power_pellet_end.is_connected(_end_frightened_mode):
		Events.power_pellet_end.disconnect(_end_frightened_mode)


var _in_intersections := {}  # Area3D -> its world center (Vector3)
var _in_ghost_house := false


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not can_interact:
		return
	if dir.length_squared() < 1e-6:
		in_intersection()
	_scatter_timer += delta
	_mode_timer += delta
	if _scatter_timer >= scatter_time_interval:
		_scatter_timer = 0.0
		_select_scatter_target_tile()
	if _mode_timer >= mode_change_interval:
		_mode_timer = 0.0
		switch_ghost_mode()
	_check_triggers()


## Port of the OnTriggerStay/OnTriggerEnter logic (Godot has no "stay", so we
## poll the set of intersections the ghost sphere currently overlaps).
func _check_triggers() -> void:
	for area in _in_intersections.keys():
		var center: Vector3 = _in_intersections[area]
		if not is_in_intersection and (position - center).length_squared() < min_tile_distance * min_tile_distance:
			position = center
			in_intersection()
			is_in_intersection = true
	if _in_ghost_house:
		_in_ghost_house = false
		if mode == MovementMode.EATEN:
			switch_ghost_mode(true)
			ghost_recover.emit()


func _on_area_entered(area: Area3D) -> void:
	if area.is_in_group("intersection"):
		_in_intersections[area] = area.global_position
		is_in_intersection = false
	elif area.is_in_group("ghost_house"):
		_in_ghost_house = true


func _on_area_exited(area: Area3D) -> void:
	_in_intersections.erase(area)


## Port of InIntersection.
func in_intersection() -> void:
	var grid_position := MapData.position_to_index(position)
	var valid_directions := MapData.find_valid_directions(grid_position)
	# Remove the 180-degree turn option (if there's a better choice).
	var current_dir := Vector2i(roundi(dir.x), roundi(dir.z))
	var idx := valid_directions.find(-current_dir)
	if idx >= 0 and valid_directions.size() > 1:
		valid_directions.remove_at(idx)

	match mode:
		MovementMode.CHASE:
			var t: Vector2 = _ghost_targeting.get_target_tile(grid_position) if _ghost_targeting else GhostTargeting.NO_TARGET
			if t != GhostTargeting.NO_TARGET:
				target_tile = t
			shortest_path_movement(grid_position, valid_directions)
		MovementMode.SCATTER:
			shortest_path_movement(grid_position, valid_directions)
		MovementMode.FRIGHTENED:
			frightened_movement(valid_directions)
		MovementMode.EATEN:
			shortest_path_movement(grid_position, valid_directions)

	entity_rotation = _angle_of(dir)
	movement_update()


## Port of ShortestPath: pick the direction whose resulting tile is closest
## (squared distance) to targetTile.
func shortest_path_movement(grid_pos: Vector2i, valid_directions: Array[Vector2i]) -> void:
	var min_sqr := INF
	var index := -1
	for i in range(valid_directions.size()):
		var current := valid_directions[i] + grid_pos
		var sqr_dist := (Vector2(current) - target_tile).length_squared()
		if min_sqr > sqr_dist:
			min_sqr = sqr_dist
			index = i
	if index >= 0:
		apply_direction(valid_directions[index])


func frightened_movement(valid_directions: Array[Vector2i]) -> void:
	if valid_directions.is_empty():
		return
	var selected: Vector2i = valid_directions.pick_random()
	apply_direction(selected)


func apply_direction(direction: Vector2i) -> void:
	dir = Vector3(direction.x, 0.0, direction.y)


func invert_direction() -> void:
	if not is_in_intersection:
		dir = -dir
		entity_rotation = _angle_of(dir)
		movement_update()


func _select_scatter_target_tile() -> void:
	if mode == MovementMode.SCATTER:
		target_tile = Vector2(MapData.random_tile())


## Port of StartFrightenedMode / EndFrightenedMode / SwitchGhostMode / GetEaten.
func _start_frightened_mode() -> void:
	if mode == MovementMode.EATEN:
		return
	mode = MovementMode.FRIGHTENED
	_sync_mode_speed()
	invert_direction()

func _end_frightened_mode() -> void:
	if mode != MovementMode.EATEN:
		switch_ghost_mode(true)

func switch_ghost_mode(from_frightened_or_eaten: bool = false) -> void:
	if mode == MovementMode.CHASE or mode == MovementMode.SCATTER or from_frightened_or_eaten:
		var before: int = mode
		if randf() < scatter_probability:
			mode = MovementMode.SCATTER
			_select_scatter_target_tile()
			scatter_probability = lerpf(scatter_probability, 0.0, scatter_convergence_speed)
		else:
			mode = MovementMode.CHASE

		_sync_mode_speed()
		if before != mode:
			invert_direction()


func get_eaten() -> void:
	mode = MovementMode.EATEN
	_sync_mode_speed()
	target_tile = Vector2(MapData.get_random_ghost_house_position())
	invert_direction()
	ghost_eaten.emit()


## Unity's Vector3.SignedAngle(forward, dir, up): the Y yaw from +Z to dir.
func _angle_of(d: Vector3) -> float:
	var v := Vector3(d.x, 0.0, d.z)
	if v.length_squared() < 1e-6:
		return entity_rotation
	var from := Vector3(0.0, 0.0, 1.0)
	var dot := from.dot(v.normalized())
	var cross := from.cross(v.normalized())
	var angle := acos(clampf(dot, -1.0, 1.0))
	if cross.y < 0.0:
		angle = -angle
	return rad_to_deg(angle)
