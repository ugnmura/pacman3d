class_name MapData
extends RefCounted
## Port of the data part of Map.cs (ScriptableObject "DefaultMap").
## Parses the 28x31 map texture into wall / pellet / power pellet / ghost wall /
## ghost house / ghost spawn / player start positions, and provides the same
## static helpers the original code uses. All state is static (C# statics), so
## a fresh parse clears and refills it.

const TILE_SIZE := 2
const MAP_WIDTH := 28
const MAP_HEIGHT := 31

# Tile colors from DefaultMap.asset (LinearColor in Unity ~ sRGB here).
const COLOR_WALL := Color8(0, 0, 0)
const COLOR_GHOST_WALL := Color8(0, 255, 0)
const COLOR_PLAYER := Color8(255, 255, 0)
const COLOR_PELLET := Color8(128, 128, 128)
const COLOR_POWER_PELLET := Color8(128, 64, 0)
const COLOR_GHOST_HOUSE := Color8(0, 0, 255)
const COLOR_RED_GHOST := Color8(255, 0, 0)
const COLOR_CYAN_GHOST := Color8(0, 255, 255)
const COLOR_PINK_GHOST := Color8(255, 0, 255)
const COLOR_ORANGE_GHOST := Color8(255, 128, 0)

static var _parsed := false
static var _texture: Image
static var _walls: Array[PackedByteArray]
static var pellet_positions: Array[Vector2i] = []
static var power_pellet_positions: Array[Vector2i] = []
static var ghost_traversable_positions: Array[Vector2i] = []
static var ghost_house_positions: Array[Vector2i] = []
static var red_ghost_positions: Array[Vector2i] = []
static var cyan_ghost_positions: Array[Vector2i] = []
static var pink_ghost_positions: Array[Vector2i] = []
static var orange_ghost_positions: Array[Vector2i] = []
static var player_position := Vector2i.ZERO


static func parse_map() -> void:
	if _parsed:
		return
	_parsed = true
	var tex := load("res://textures/DefaultMap.png") as Texture2D
	_texture = tex.get_image() if tex else Image.load_from_file("res://textures/DefaultMap.png")
	_walls = []
	for y in MAP_HEIGHT:
		var row := PackedByteArray()
		row.resize(MAP_WIDTH)
		row.fill(0)
		_walls.append(row)
	pellet_positions = []
	power_pellet_positions = []
	ghost_traversable_positions = []
	ghost_house_positions = []
	red_ghost_positions = []
	cyan_ghost_positions = []
	pink_ghost_positions = []
	orange_ghost_positions = []
	player_position = Vector2i.ZERO
	for x in MAP_WIDTH:
		for y in MAP_HEIGHT:
			_generate_tile(x, y)


static func _generate_tile(x: int, y: int) -> void:
	var col := _texture.get_pixel(x, y)
	if col.a == 0.0:
		return
	var pos := Vector2i(x, y)
	if _approx(col, COLOR_WALL):
		_walls[y][x] = 1
	elif _approx(col, COLOR_PELLET):
		pellet_positions.append(pos)
	elif _approx(col, COLOR_POWER_PELLET):
		power_pellet_positions.append(pos)
	elif _approx(col, COLOR_GHOST_WALL):
		ghost_traversable_positions.append(pos)
	elif _approx(col, COLOR_RED_GHOST):
		red_ghost_positions.append(pos)
	elif _approx(col, COLOR_CYAN_GHOST):
		cyan_ghost_positions.append(pos)
	elif _approx(col, COLOR_PINK_GHOST):
		pink_ghost_positions.append(pos)
	elif _approx(col, COLOR_ORANGE_GHOST):
		orange_ghost_positions.append(pos)
	elif _approx(col, COLOR_GHOST_HOUSE):
		ghost_house_positions.append(pos)
	elif _approx(col, COLOR_PLAYER):
		player_position = pos


static func _approx(a: Color, b: Color) -> bool:
	return absi(a.r8 - b.r8) <= 8 and absi(a.g8 - b.g8) <= 8 and absi(a.b8 - b.b8) <= 8


static func get_walls() -> Array[PackedByteArray]:
	return _walls


static func in_map(x: int, y: int) -> bool:
	return x >= 0 and x < MAP_WIDTH and y >= 0 and y < MAP_HEIGHT


static func is_wall(x: int, y: int) -> bool:
	return _walls[y][x] != 0


static func position_to_index(position: Vector3) -> Vector2i:
	return Vector2i((Vector2(position.x, position.z) / float(TILE_SIZE)).floor())


static func index_to_position(index: Vector2i) -> Vector3:
	return Vector3(index.x, 0, index.y) * TILE_SIZE + Vector3.ONE * TILE_SIZE * 0.5


## Port of Map.FindValidDirections (4-neighbour open tiles).
static func find_valid_directions(grid_position: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for nx in range(grid_position.x - 1, grid_position.x + 2):
		for ny in range(grid_position.y - 1, grid_position.y + 2):
			if (nx == grid_position.x or ny == grid_position.y) \
					and in_map(nx, ny) \
					and Vector2i(nx, ny) != grid_position \
					and not is_wall(nx, ny):
				result.append(Vector2i(nx - grid_position.x, ny - grid_position.y))
	return result


static func random_tile() -> Vector2i:
	return Vector2i(randi_range(0, MAP_WIDTH - 1), randi_range(0, MAP_HEIGHT - 1))


static func get_random_ghost_house_position() -> Vector2i:
	return ghost_house_positions.pick_random()


## Port of Map.IsIntersection.
static func is_intersection(x: int, y: int) -> bool:
	if is_wall(x, y):
		return false
	var sum := Vector2i.ZERO
	var i := 0
	for nx in range(x - 1, x + 2):
		for ny in range(y - 1, y + 2):
			if nx == x or ny == y:
				if not in_map(nx, ny) or (in_map(nx, ny) and not is_wall(nx, ny)):
					sum += Vector2i(nx - x, ny - y)
					i += 1
	return sum != Vector2i.ZERO or i == 5


## Port of CreateMiniMapWallTexture: black where the map pixel is black, else gray.
static func minimap_wall_texture() -> Image:
	var img := Image.create(MAP_WIDTH, MAP_HEIGHT, false, Image.FORMAT_RGBA8)
	for x in MAP_WIDTH:
		for y in MAP_HEIGHT:
			var px := _texture.get_pixel(x, y)
			img.set_pixel(x, y, Color.BLACK if px == Color.BLACK else Color.GRAY)
	return img
