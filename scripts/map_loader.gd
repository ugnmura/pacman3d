class_name MapLoader
extends Node
## Port of MapLoader.cs + Map.cs CreateMap(): parses the map texture into the
## maze, then builds the wall meshes, ghost-house walls, minimap, intersections,
## ghost houses, pellets, power pellets, edge portals, ghosts and the player.
##
## Physics layers (matching the original Unity layer collision matrix):
##   4 = normal walls (collides with player + ghosts),
##   9 = ghost-house traversable walls (collides with player + ghosts),
##  10 = ghost trigger spheres, 11 = player body,
##  12 = pellet/power-pellet pick-up areas, 13 = portal trigger volumes,
##  14 = ghost-house + intersection detection areas (seen by ghost spheres).

const GHOST_WALL_LAYER := 1 << 8   # layer 9
const WALL_LAYER := 1 << 3         # layer 4
const GHOST_LAYER := 1 << 9        # layer 10
const PLAYER_LAYER := 1 << 10      # layer 11
const PELLET_LAYER := 1 << 11      # layer 12
const PORTAL_LAYER := 1 << 12      # layer 13
const INTERSECTION_LAYER := 1 << 13  # layer 14
const MINIMAP_RENDER_LAYER := 1 << 1  # render layer 2

var _player_scene := preload("res://prefabs/player.tscn")
var _ghost_scenes := {
	"red": preload("res://prefabs/red_ghost.tscn"),
	"cyan": preload("res://prefabs/cyan_ghost.tscn"),
	"pink": preload("res://prefabs/pink_ghost.tscn"),
	"orange": preload("res://prefabs/orange_ghost.tscn"),
}
var _wall_material: ShaderMaterial
var _ghost_wall_material: ShaderMaterial


func _ready() -> void:
	MapData.parse_map()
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
	_create_minimap()
	Events.set_pellets_remaining(MapData.pellet_positions.size() + MapData.power_pellet_positions.size(), MapData.pellet_positions.size() + MapData.power_pellet_positions.size())


func _exit_tree() -> void:
	if Events.power_pellet_collect.is_connected(_on_power_pellet_start):
		Events.power_pellet_collect.disconnect(_on_power_pellet_start)
	if Events.power_pellet_end.is_connected(_on_power_pellet_end):
		Events.power_pellet_end.disconnect(_on_power_pellet_end)


func _on_power_pellet_start() -> void:
	if _wall_material:
		var tw := create_tween()
		tw.tween_method(func(v: float): _wall_material.set_shader_parameter("power_mode", v), 0.0, 1.0, 0.35)


func _on_power_pellet_end() -> void:
	if _wall_material:
		var tw := create_tween()
		tw.tween_method(func(v: float): _wall_material.set_shader_parameter("power_mode", v), 1.0, 0.0, 0.45)


## Port of Map.CreateMiniMap: the maze rendered top-down to a 256x256 texture
## by an orthographic camera (size 10, 5 above the player, straight down) that
## culls only the minimap render layer. The minimap walls plane, the player's
## minimap sprite and each pellet's minimap sprite all sit on the minimap
## render layer, so they appear in the corner texture; the UI's Minimap
## TextureRect (ui.tscn / ui_manager.gd) displays this viewport's texture.
func _create_minimap() -> void:
	var t := MapData.TILE_SIZE
	var holder := Node3D.new()
	holder.name = "Minimap"
	add_child(holder)
	# SubViewport sharing the main world (MapLoader is a plain Node, so grab
	# the world from its 3D parent); only the minimap camera inside it renders.
	var svp := SubViewport.new()
	svp.name = "MinimapViewport"
	svp.world_3d = (get_parent() as Node3D).get_world_3d()
	svp.size = Vector2i(256, 256)
	svp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svp.transparent_bg = true
	svp.add_to_group("minimap_viewport")
	holder.add_child(svp)
	var mi := MeshInstance3D.new()
	mi.name = "Walls"
	mi.mesh = MeshGenerator.minimap_mesh(MapData.MAP_WIDTH, MapData.MAP_HEIGHT)
	var tex := ImageTexture.create_from_image(MapData.minimap_wall_texture())
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_energy_multiplier = 1.0
	mat.emission_texture = tex
	mi.material_override = mat
	mi.layers = MINIMAP_RENDER_LAYER
	# place the wall plane under the maze (original: minimapWalls at y=-tileSize)
	mi.position.y = -t
	holder.add_child(mi)
	var cam := Camera3D.new()
	cam.name = "MinimapCamera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	# Unity orthographicSize=10 is half-height -> 20 units full height in Godot.
	cam.size = 20.0
	cam.near = 0.3
	cam.far = 1000.0
	cam.cull_mask = MINIMAP_RENDER_LAYER
	cam.rotation.x = deg_to_rad(-90)
	cam.current = true
	svp.add_child(cam)
	var follow := MinimapCameraFollow.new()
	follow.target_camera = cam
	svp.add_child(follow)


func _build_materials() -> void:
	_wall_material = ShaderMaterial.new()
	_wall_material.shader = load("res://shaders/maze_wall.gdshader")

	_ghost_wall_material = ShaderMaterial.new()
	_ghost_wall_material.shader = load("res://shaders/ghost_wall.gdshader")


## Port of Map.CreateNormalWalls + CreateGhostTraversableWalls.
func _create_walls(map: Node3D) -> void:
	var walls := Node3D.new()
	walls.name = "Walls"
	map.add_child(walls)
	_add_wall_mesh(walls, MeshGenerator.mesh_from_height_map(MapData.get_walls()), _wall_material, WALL_LAYER, "NormalWall")

	# ghost-house traversable walls (blue in the map)
	var ghost_map: Array[PackedByteArray] = []
	for y in MapData.MAP_HEIGHT:
		var row := PackedByteArray()
		for x in MapData.MAP_WIDTH:
			row.append(0)
		ghost_map.append(row)
	for p in MapData.ghost_traversable_positions:
		ghost_map[p.y][p.x] = 1
	_add_wall_mesh(walls, MeshGenerator.mesh_cubes_from_height_map(ghost_map), _ghost_wall_material, GHOST_WALL_LAYER, "GhostTraversableWalls")


func _add_wall_mesh(parent: Node3D, mesh: Mesh, material: Material, layer_mask: int, name: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	if layer_mask != 0:
		# wall collision (walls block both player and ghosts, as in the
		# original layer matrix)
		var body := StaticBody3D.new()
		body.name = name + "_Col"
		body.collision_layer = layer_mask
		body.collision_mask = 0
		var col := CollisionShape3D.new()
		col.shape = mesh.create_trimesh_shape()
		body.add_child(col)
		parent.add_child(body)


## Port of Map.CreateCollectables.
func _create_collectables(map: Node3D) -> void:
	var collectables := Node3D.new()
	collectables.name = "Collectables"
	map.add_child(collectables)
	for i in range(MapData.pellet_positions.size()):
		_spawn(collectables, "res://prefabs/pellet.tscn", "Pellet " + str(i), MapData.index_to_position(MapData.pellet_positions[i]) - Vector3(0, MapData.TILE_SIZE * 0.25, 0), PELLET_LAYER)
	for i in range(MapData.power_pellet_positions.size()):
		_spawn(collectables, "res://prefabs/power_pellet.tscn", "PowerPellet " + str(i), MapData.index_to_position(MapData.power_pellet_positions[i]) - Vector3(0, MapData.TILE_SIZE * 0.25, 0), PELLET_LAYER)


## Port of Map.CreatePortals: pairs of portals on matching open edge tiles.
func _create_portals(map: Node3D) -> void:
	var portals := Node3D.new()
	portals.name = "Portals"
	map.add_child(portals)
	var i := 0
	var t := MapData.TILE_SIZE
	# top / bottom edges (no rotation; original uses identity)
	for x in MapData.MAP_WIDTH:
		if not MapData.is_wall(x, 0) and not MapData.is_wall(x, MapData.MAP_HEIGHT - 1):
			var p1 := _make_portal(portals, Vector3(x, 0, 0) * t + Vector3(1, 1, 0) * t * 0.5, "PortalA " + str(i), 0.0)
			var p2 := _make_portal(portals, Vector3(x, 0, MapData.MAP_HEIGHT) * t + Vector3(1, 1, 0) * t * 0.5, "PortalB " + str(i), 0.0)
			p1.linked_portal = p2
			p2.linked_portal = p1
			i += 1
	# left / right edges (rotated 90 degrees, original Quaternion.AngleAxis(90, up))
	for z in MapData.MAP_HEIGHT:
		if not MapData.is_wall(0, z) and not MapData.is_wall(MapData.MAP_WIDTH - 1, z):
			var p1 := _make_portal(portals, Vector3(0, 0, z) * t + Vector3(0, 1, 1) * t * 0.5, "PortalA " + str(i), deg_to_rad(90))
			var p2 := _make_portal(portals, Vector3(MapData.MAP_WIDTH, 0, z) * t + Vector3(0, 1, 1) * t * 0.5, "PortalB " + str(i), deg_to_rad(90))
			p1.linked_portal = p2
			p2.linked_portal = p1
			i += 1


func _make_portal(parent: Node3D, pos: Vector3, name: String, rotate_y: float) -> Portal:
	var portal_scene := preload("res://prefabs/portal.tscn")
	var portal: Portal = portal_scene.instantiate()
	portal.name = name
	parent.add_child(portal)
	portal.global_position = pos
	portal.rotation.y = rotate_y
	return portal


## Port of Map.CreateGhosts.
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
		g.add_to_group("ghosts")
		g.add_to_group("traveller")
		if tag == "Blinky":
			g.add_to_group("red_ghost")
		parent.add_child(g)
		_set_body_layer(g, layer_mask)


## Port of Map.CreateGhostHouse.
func _create_ghost_house(map: Node3D) -> void:
	for i in range(MapData.ghost_house_positions.size()):
		var area := Area3D.new()
		area.name = "GhostHouse " + str(i)
		area.position = MapData.index_to_position(MapData.ghost_house_positions[i])
		area.add_to_group("ghost_house")
		area.collision_layer = INTERSECTION_LAYER
		area.collision_mask = 0
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1, 1, 1)
		col.shape = box
		area.add_child(col)
		map.add_child(area)


## Port of Map.CreateIntersections.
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
				var box := BoxShape3D.new()
				box.size = Vector3(1, 1, 1)
				col.shape = box
				area.add_child(col)
				map.add_child(area)
				i += 1


## Port of Map.CreatePrefab (player; addOffset=false so it sits at the tile
## centre, y=1).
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


func _spawn(parent: Node3D, scene_path: String, name: String, pos: Vector3, layer_mask: int) -> void:
	var scene := load(scene_path) as PackedScene
	var node := scene.instantiate()
	node.name = name
	node.position = pos
	parent.add_child(node)
	if layer_mask != 0:
		var area := node.get_node_or_null("Area") as Area3D
		if area:
			area.collision_layer = layer_mask
			area.collision_mask = PLAYER_LAYER


func _set_body_layer(node: Node3D, layer_mask: int) -> void:
	var body := node as CharacterBody3D
	if body:
		body.collision_layer = layer_mask
		# Ghosts are blocked by normal walls only (the original ghost collider is
		# a trigger; grid pathing keeps them in corridors). They must NOT be
		# blocked by the ghost-traversable exit walls (G), or they could never
		# leave / re-enter the house. The player, by contrast, is blocked by
		# both (see player.tscn collision_mask).
		body.collision_mask = WALL_LAYER
