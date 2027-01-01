class_name GhostGraphics
extends Node3D
## Port of GhostGraphics.cs: swaps the ghost body's material to the frightened
## one while a power pellet is active, and hides the body (and eyes) while
## eaten. The body renderer is "Ghost Renderer/Body"; the eyes keep the
## ghost's own material. Both body and eyes use the slice shader material so
## the portal keeps clipping them (the frightened material is a second slice
## material, so slice uniforms keep working across the swap).

@export var frightened_material: Material

var _body: MeshInstance3D = null
var _eyes: Node3D = null
var _orig_material: Material = null
var _movement: GhostMovement = null


func _ready() -> void:
	var renderer := get_node_or_null("Ghost Renderer") as Node3D
	if renderer:
		_body = renderer.get_node_or_null("Body") as MeshInstance3D
		_eyes = renderer.get_node_or_null("Eyeball")
	if _body:
		_orig_material = _body.get_surface_override_material(0)
	# find GhostMovement up the tree
	var current := get_parent()
	while current and not (current is GhostMovement):
		current = current.get_parent()
	_movement = current as GhostMovement
	if _movement:
		_movement.ghost_recover.connect(_on_ghost_recover)
		_movement.ghost_eaten.connect(_on_ghost_eaten)
	Events.power_pellet_collect.connect(_on_power_pellet_start)
	Events.power_pellet_end.connect(_on_power_pellet_end)


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_pellet_start):
		Events.power_pellet_collect.disconnect(_on_power_pellet_start)
	if Events.power_pellet_end.is_connected(_on_power_pellet_end):
		Events.power_pellet_end.disconnect(_on_power_pellet_end)
	if _movement and _movement.ghost_recover.is_connected(_on_ghost_recover):
		_movement.ghost_recover.disconnect(_on_ghost_recover)


func _set_body_material(mat: Material) -> void:
	# set the body material; the eyes keep their own.
	if _body:
		_body.set_surface_override_material(0, mat)


func _on_power_pellet_start() -> void:
	if frightened_material:
		_set_body_material(frightened_material)


func _on_power_pellet_end() -> void:
	_set_body_material(_orig_material)


func _on_ghost_eaten() -> void:
	_on_power_pellet_end()
	_set_visible(false)


func _on_ghost_recover() -> void:
	_set_visible(true)


func _set_visible(visible: bool) -> void:
	if _body:
		_body.visible = visible
	# hide the eyes too when eaten
	if _eyes:
		_eyes.visible = visible
