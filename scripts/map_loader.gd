class_name MapLoader
extends Node
## Builds the maze, cached wall/collision meshes, single-draw-call PelletField,
## Power Pellets, seamless warp portals, ghosts, ghost-house, intersections, and
## player. Static geometry caching makes retries & Next Stage near-instant.

const GHOST_WALL_LAYER := 1 << 8     # layer 9
const WALL_LAYER := 1 << 3           # layer 4
const GHOST_LAYER := 1 << 9          # layer 10
const PLAYER_LAYER := 1 << 10        # layer 11
const PELLET_LAYER := 1 << 11        # layer 12
const PORTAL_LAYER := 1 << 12        # layer 13
const INTERSECTION_LAYER := 1 << 13  # layer 14

static var _cache_ready := false
static var _cached_vis_mesh: Mesh = null
static var _cached_col_shape: Shape3D = null
static var _cached_gmesh: Mesh = null
static var _cached_gcol_shape: Shape3D = null
static var _shared_box_shape: BoxShape3D = null

var _player_scene := preload("res://prefabs/player.tscn")
var _power_pellet_scene := preload("res://prefabs/power_pellet.tscn")
var _portal_scene := preload("res://prefabs/portal.tscn")
var _wall_shader := preload("res://shaders/maze_wall.gdshader")
var _ghost_wall_shader := preload("res://shaders/ghost_wall.gdshader")
var _ghost_scenes := {
	"red": preload("res://prefabs/red_ghost.tscn"),
	"cyan": preload("res://prefabs/cyan_ghost.tscn"),
	"pink": preload("res://prefabs/pink_ghost.tscn"),
	"orange": preload("res://prefabs/orange_ghost.tscn"),
}
var _wall_material: ShaderMaterial
var _ghost_wall_material: ShaderMaterial


func _ready() -> void:
	Sound.play_music("game")
	MapData.parse_map()
	_ensure_geometry_cache()
	_build_materials()
	Events.power_pellet_collect.connect(_on_power_pellet_start)
	Events.power_pellet_end.connect(_on_power_pellet_end)
	var map := Node3D.new()
	map.name = "Map"
	add_child(map)
	_create_walls(map)
	_create_collectables(map)
	_create_portals(map)
	_create_ghosts(map)
	_create_ghost_house(map)
	_create_intersections(map)
	_create_player(map)


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_pellet_start):
		Events.power_pellet_collect.disconnect(_on_power_pellet_start)
	if Events.power_pellet_end.is_connected(_on_power_pellet_end):
		Events.power_pellet_end.disconnect(_on_power_pellet_end)


static func warm_cache() -> void:
	MapData.parse_map()
	_ensure_geometry_cache()


static func _ensure_geometry_cache() -> void:
	if _cache_ready:
		return
	var has_horiz_warp := false
	for z in MapData.MAP_HEIGHT:
		if not MapData.is_wall(0, z) and not MapData.is_wall(MapData.MAP_WIDTH - 1, z):
			has_horiz_warp = true
			break
	var ext_x := 14 if has_horiz_warp else 0
	_cached_vis_mesh = MeshGenerator.mesh_from_height_map_wrapped(MapData.get_walls(), ext_x, 0)
	var col_mesh := MeshGenerator.mesh_from_height_map(MapData.get_walls())
	_cached_col_shape = col_mesh.create_trimesh_shape()

	var ghost_map: Array[PackedByteArray] = []
	for y in MapData.MAP_HEIGHT:
		var row := PackedByteArray()
		row.resize(MapData.MAP_WIDTH)
		ghost_map.append(row)
	for p in MapData.ghost_traversable_positions:
		ghost_map[p.y][p.x] = 1
	_cached_gmesh = MeshGenerator.mesh_cubes_from_height_map(ghost_map)
	_cached_gcol_shape = _cached_gmesh.create_trimesh_shape()

	_shared_box_shape = BoxShape3D.new()
	_shared_box_shape.size = Vector3(1, 1, 1)
	_cache_ready = true


func _on_power_pellet_start() -> void:
	_tween_power_mode(0.0, 1.0, 0.35)


func _on_power_pellet_end() -> void:
	_tween_power_mode(1.0, 0.0, 0.45)


func _tween_power_mode(from_v: float, to_v: float, dur: float) -> void:
	var env_node := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sky_mat: ShaderMaterial = null
	if env_node and env_node.environment and env_node.environment.sky:
		sky_mat = env_node.environment.sky.sky_material as ShaderMaterial
	var tw := create_tween()
	tw.tween_method(func(v: float):
		if _wall_material:
			_wall_material.set_shader_parameter("power_mode", v)
		if sky_mat:
			sky_mat.set_shader_parameter("power_mode", v)
	, from_v, to_v, dur)


func _build_materials() -> void:
	_wall_material = ShaderMaterial.new()
	_wall_material.shader = _wall_shader

	_ghost_wall_material = ShaderMaterial.new()
	_ghost_wall_material.shader = _ghost_wall_shader


func _create_walls(map: Node3D) -> void:
	var walls := Node3D.new()
	walls.name = "Walls"
	map.add_child(walls)
	_add_wall_mesh_cached(walls, _cached_vis_mesh, _cached_col_shape, _wall_material, WALL_LAYER, "NormalWall")
	_add_wall_mesh_cached(walls, _cached_gmesh, _cached_gcol_shape, _ghost_wall_material, GHOST_WALL_LAYER, "GhostTraversableWalls")
	if not MapData.ghost_traversable_positions.is_empty():
		var avg := Vector3.ZERO
		for p in MapData.ghost_traversable_positions:
			avg += MapData.index_to_position(p)
		avg /= float(MapData.ghost_traversable_positions.size())
		var gate_light := OmniLight3D.new()
		gate_light.name = "GhostGateGlow"
		gate_light.position = avg + Vector3(0.0, 0.5, 0.0)
		gate_light.light_color = Color(1.0, 0.58, 0.18, 1.0)
		gate_light.light_energy = 1.15
		gate_light.omni_range = 8.0
		gate_light.omni_attenuation = 1.6
		walls.add_child(gate_light)


func _add_wall_mesh_cached(parent: Node3D, vis_mesh: Mesh, col_shape: Shape3D, material: Material, layer_mask: int, node_name: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = vis_mesh
	mi.material_override = material
	parent.add_child(mi)
	if layer_mask != 0 and col_shape != null:
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.collision_layer = layer_mask
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = col_shape
		body.add_child(col)
		parent.add_child(body)


func _create_collectables(map: Node3D) -> void:
	var collectables := Node3D.new()
	collectables.name = "Collectables"
	map.add_child(collectables)

	# 4 corner Power Pellets (standalone scenes with OmniLight3D)
	for i in range(MapData.power_pellet_positions.size()):
		var node := _power_pellet_scene.instantiate()
		node.name = "PowerPellet " + str(i)
		node.position = MapData.index_to_position(MapData.power_pellet_positions[i]) - Vector3(0, MapData.TILE_SIZE * 0.25, 0)
		collectables.add_child(node)
		var area := node.get_node_or_null("Area") as Area3D
		if area:
			area.collision_layer = PELLET_LAYER
			area.collision_mask = PLAYER_LAYER

	# All ~241 regular pellets in ONE MultiMeshInstance3D + Bonus Gem + Streak manager
	var field := PelletField.new()
	field.name = "PelletField"
	collectables.add_child(field)
	field.setup(MapData.pellet_positions, MapData.power_pellet_positions.size())


func _create_portals(map: Node3D) -> void:
	var portals := Node3D.new()
	portals.name = "Portals"
	map.add_child(portals)
	var i := 0
	var t := MapData.TILE_SIZE
	for x in MapData.MAP_WIDTH:
		if not MapData.is_wall(x, 0) and not MapData.is_wall(x, MapData.MAP_HEIGHT - 1):
			var p1 := _make_portal(portals, Vector3(x, 0, 0) * t + Vector3(1, 1, 0) * t * 0.5, "PortalA " + str(i), 0.0)
			var p2 := _make_portal(portals, Vector3(x, 0, MapData.MAP_HEIGHT) * t + Vector3(1, 1, 0) * t * 0.5, "PortalB " + str(i), 0.0)
			p1.linked_portal = p2
			p2.linked_portal = p1
			i += 1
	for z in MapData.MAP_HEIGHT:
		if not MapData.is_wall(0, z) and not MapData.is_wall(MapData.MAP_WIDTH - 1, z):
			var p1 := _make_portal(portals, Vector3(0, 0, z) * t + Vector3(0, 1, 1) * t * 0.5, "PortalA " + str(i), deg_to_rad(90))
			var p2 := _make_portal(portals, Vector3(MapData.MAP_WIDTH, 0, z) * t + Vector3(0, 1, 1) * t * 0.5, "PortalB " + str(i), deg_to_rad(90))
			p1.linked_portal = p2
			p2.linked_portal = p1
			i += 1


func _make_portal(parent: Node3D, pos: Vector3, pname: String, rotate_y: float) -> Portal:
	var portal: Portal = _portal_scene.instantiate()
	portal.name = pname
	parent.add_child(portal)
	portal.global_position = pos
	portal.rotation.y = rotate_y
	return portal


func _create_ghosts(map: Node3D) -> void:
	var ghosts := Node3D.new()
	ghosts.name = "Ghosts"
	map.add_child(ghosts)
	_spawn_ghost(ghosts, _ghost_scenes["red"], "Blinky", MapData.red_ghost_positions, GHOST_LAYER)
	_spawn_ghost(ghosts, _ghost_scenes["cyan"], "Inky", MapData.cyan_ghost_positions, GHOST_LAYER)
	_spawn_ghost(ghosts, _ghost_scenes["pink"], "Pinky", MapData.pink_ghost_positions, GHOST_LAYER)
	_spawn_ghost(ghosts, _ghost_scenes["orange"], "Clyde", MapData.orange_ghost_positions, GHOST_LAYER)


func _spawn_ghost(parent: Node3D, scene: PackedScene, tag: String, positions: Array[Vector2i], layer_mask: int) -> void:
	for i in range(positions.size()):
		var g: Node3D = scene.instantiate()
		g.name = tag + " " + str(i)
		g.position = MapData.index_to_position(positions[i])
		if g is Movement:
			(g as Movement).speed = minf(7.5 * (1.0 + float(Events.stage - 1) * 0.06), 10.5)
		g.add_to_group("ghosts")
		g.add_to_group("traveller")
		if tag == "Blinky":
			g.add_to_group("red_ghost")
		parent.add_child(g)
		_set_body_layer(g, layer_mask)


func _create_ghost_house(map: Node3D) -> void:
	for i in range(MapData.ghost_house_positions.size()):
		var area := Area3D.new()
		area.name = "GhostHouse " + str(i)
		area.position = MapData.index_to_position(MapData.ghost_house_positions[i])
		area.add_to_group("ghost_house")
		area.collision_layer = INTERSECTION_LAYER
		area.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = _shared_box_shape
		area.add_child(col)
		map.add_child(area)


func _create_intersections(map: Node3D) -> void:
	var i := 0
	for x in MapData.MAP_WIDTH:
		for y in MapData.MAP_HEIGHT:
			if MapData.is_intersection(x, y):
				var area := Area3D.new()
				area.name = "Intersection " + str(i)
				area.position = MapData.index_to_position(Vector2i(x, y))
				area.add_to_group("intersection")
				area.collision_layer = INTERSECTION_LAYER
				area.collision_mask = 0
				var col := CollisionShape3D.new()
				col.shape = _shared_box_shape
				area.add_child(col)
				map.add_child(area)
				i += 1


func _create_player(map: Node3D) -> void:
	var player: Node3D = _player_scene.instantiate()
	player.name = "Pacman Player"
	player.position = MapData.index_to_position(MapData.player_position)
	if player is Movement:
		(player as Movement).entity_rotation = -90.0
		player.rotation.y = deg_to_rad(-90.0)
	player.add_to_group("player")
	player.add_to_group("traveller")
	map.add_child(player)


func _set_body_layer(node: Node3D, layer_mask: int) -> void:
	var body := node as CharacterBody3D
	if body:
		body.collision_layer = layer_mask
		body.collision_mask = WALL_LAYER
