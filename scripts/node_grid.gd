class_name NodeGrid
extends RefCounted
## Port of NodeGrid.cs.

var grid: Array[Array] = []
var width := 0
var height := 0

func _init(x: int, y: int) -> void:
	width = x
	height = y
	grid.resize(height)
	for y in height:
		grid[y] = []
		grid[y].resize(x)

func get_node(x: int, y: int):
	return grid[y][x]

func set_node(x: int, y: int, node) -> void:
	grid[y][x] = node

func get_neighbour(x: int, y: int) -> Array:
	var result := []
	if x < width - 1:
		result.append(get_node(x + 1, y))
	if x > 0:
		result.append(get_node(x - 1, y))
	if y < height - 1:
		result.append(get_node(x, y + 1))
	if y > 0:
		result.append(get_node(x, y - 1))
	return result
