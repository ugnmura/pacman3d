class_name AStarNode
extends RefCounted
## Port of Node.cs (A* pathfinding node).

var walkable := true
var grid_index := Vector2i.ZERO
var parent: AStarNode = null
var g_cost := 0
var h_cost := 0
var heap_index := 0

func _init(walkable_: bool, grid_index_: Vector2i) -> void:
	walkable = walkable_
	grid_index = grid_index_

func get_f_cost() -> int:
	return g_cost + h_cost

func compare_to(other: AStarNode) -> int:
	var compare := get_f_cost() - other.get_f_cost()
	if compare == 0:
		compare = h_cost - other.h_cost
	return -compare
