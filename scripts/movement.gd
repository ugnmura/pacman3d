class_name Movement
extends CharacterBody3D
## Port of Movement.cs (which derives from PortalTraveller.cs).
## Owns the shared dir / entityRotation / speed state and the physics that
## pushes the body and orients it. Portal-traveller state (graphics clone,
## slice parameters) is handled by the Portal system.

@export var speed := 0.0
@export var graphics_object: Node3D = null   # the visual node (PortalTraveller.graphicsObject)

var dir := Vector3.ZERO
var entity_rotation := 0.0
var can_interact := false

var _orig_position := Vector3.ZERO
var _orig_rotation := 0.0

signal ghost_eaten
signal ghost_recover


func _ready() -> void:
	if graphics_object == null:
		graphics_object = get_node_or_null("Graphics/Ghost Renderer") as Node3D
		if graphics_object == null:
			graphics_object = get_node_or_null("Graphics") as Node3D
	can_interact = Events.can_interact
	Events.can_interact_changed.connect(_on_can_interact_changed)
	Events.player_die.connect(_on_player_die)
	Events.game_clear.connect(_on_game_clear)
	_orig_position = position
	_orig_rotation = entity_rotation


func _exit_tree() -> void:
	if Events.can_interact_changed.is_connected(_on_can_interact_changed):
		Events.can_interact_changed.disconnect(_on_can_interact_changed)
	if Events.player_die.is_connected(_on_player_die):
		Events.player_die.disconnect(_on_player_die)
	if Events.game_clear.is_connected(_on_game_clear):
		Events.game_clear.disconnect(_on_game_clear)


func _physics_process(_delta: float) -> void:
	movement_update()


func movement_update() -> void:
	# Original: Rigidbody with gravity on but FreezePositionY (constraints 116),
	# so the body never falls; XZ velocity is driven from dir * speed. We keep
	# velocity purely horizontal and move along the floor.
	if can_interact:
		velocity = dir * speed
		velocity.y = 0.0
		move_and_slide()
		rotation.y = deg_to_rad(entity_rotation)


func _on_can_interact_changed(value: bool) -> void:
	can_interact = value
	if not can_interact:
		velocity = Vector3.ZERO


func _on_player_die(_lives_left: int) -> void:
	reset_position()


func _on_game_clear() -> void:
	stop_movement()


func reset_position() -> void:
	position = _orig_position
	entity_rotation = _orig_rotation
	stop_movement()


func stop_movement() -> void:
	velocity = Vector3.ZERO
	dir = Vector3.ZERO


## PortalTraveller helpers (portal.gd calls these on any "traveller").
func get_portal_graphics() -> Node3D:
	return graphics_object if graphics_object else self


## The renderable materials of the traveller's body (the ones the portal
## slices). Gathered from all MeshInstance3D under the graphics node.
func get_slice_materials() -> Array[Material]:
	var result: Array[Material] = []
	var target: Node3D = graphics_object if graphics_object else self
	for mi in _find_mesh_instances(target):
		var mesh_inst: MeshInstance3D = mi
		if mesh_inst.material_override:
			result.append(mesh_inst.material_override)
		var count: int = mesh_inst.get_surface_override_material_count()
		for i in count:
			var m: Material = mesh_inst.get_surface_override_material(i)
			if m:
				result.append(m)
			elif mesh_inst.mesh and i < mesh_inst.mesh.get_surface_count():
				var sm: Material = mesh_inst.mesh.surface_get_material(i)
				if sm:
					result.append(sm)
	return result


func _find_mesh_instances(node: Node) -> Array:
	var result := []
	if node is MeshInstance3D:
		result.append(node)
	for c in node.get_children():
		result.append_array(_find_mesh_instances(c))
	return result
