class_name GridbasedPathfinding
extends RefCounted
## Port of GridbasedPathfinding.cs. Faithful to the original, including its
## (buggy) heuristic `abs(from.x + to.x) + abs(from.y + to.y)`. The runtime
## ghost code never actually calls FindPath — it uses the nearest-direction
## shortcut in GhostMovement.ShortestPath — so this is kept for parity.

var grid: NodeGrid


func create_grid(walls: Array[PackedByteArray]) -> void:
	var map_width := walls[0].size()
	var map_height := walls.size()
	grid = NodeGrid.new(map_width, map_height)
	for x in map_width:
		for y in map_height:
			grid.set_node(x, y, AStarNode.new(walls[y][x] == 0, Vector2i(x, y)))


func _reset_grid() -> void:
	for y in grid.height:
		for x in grid.width:
			var n: AStarNode = grid.get_node(x, y)
			n.g_cost = 0
			n.h_cost = 0
			n.parent = null


static func _find_distance(from: Vector2i, to: Vector2i) -> int:
	# Original bug: sums coordinates instead of differences. Kept for parity.
	return absi(from.x + to.x) + absi(from.y + to.y)


func find_path(start_point: Vector2i, end_point: Vector2i) -> Array[Vector2i]:
	_reset_grid()
	var result: Array[Vector2i] = []
	var open_nodes: Array[AStarNode] = []
	var closed_nodes: Array[AStarNode] = []
	var current: AStarNode = null

	open_nodes.append(grid.get_node(start_point.x, start_point.y))

	while true:
		if open_nodes.is_empty():
			break
		# remove min by f_cost (then h_cost)
		var min_idx := 0
		for i in range(1, open_nodes.size()):
			if open_nodes[i].compare_to(open_nodes[min_idx]) > 0:
				min_idx = i
		current = open_nodes[min_idx]
		open_nodes.remove_at(min_idx)
		closed_nodes.append(current)

		if current.grid_index == grid.get_node(end_point.x, end_point.y).grid_index:
			break

		for neighbour in grid.get_neighbour(current.grid_index.x, current.grid_index.y):
			var nn: AStarNode = neighbour
			if not nn.walkable or closed_nodes.has(nn):
				continue
			if nn.g_cost > current.g_cost + 1 or not open_nodes.has(nn):
				nn.h_cost = _find_distance(nn.grid_index, end_point)
				nn.g_cost = current.g_cost + 1
				nn.parent = current
				if not open_nodes.has(nn):
					open_nodes.append(nn)

	if current != null:
		result.append(current.grid_index)
		while current.parent != null:
			result.append(current.parent.grid_index)
			current = current.parent
		result.reverse()
	return result

func exists_path(start: Vector2i, end: Vector2i) -> bool:
	return not find_path(start, end).is_empty()
