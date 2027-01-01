class_name CyanGhostTargeting
extends GhostTargeting
## Port of CyanGhostTargeting.cs: target is 2*(predicted player tile - red tile)
## + red tile (classic "reflection" targeting).

var _red_ghost_transform: Node3D = null


func _ready() -> void:
	var reds := get_tree().get_nodes_in_group("red_ghost")
	if reds.is_empty():
		queue_free()
		return
	_red_ghost_transform = reds.pick_random()


func get_target_tile(_position: Vector2i) -> Vector2:
	if _red_ghost_transform == null:
		return NO_TARGET
	# C#: Vector2 playerPos = Position + Direction * predictionTiles
	#     Vector2Int redPos = Map.PositionToIndex(red.transform.position)
	#     return (playerPos - redPos) * 2 + redPos
	var player_pos := Vector2(PlayerRef.position()) + Vector2(PlayerRef.direction()) * float(prediction_tiles)
	var red_pos := MapData.position_to_index(_red_ghost_transform.global_position)
	return (player_pos - Vector2(red_pos)) * 2.0 + Vector2(red_pos)
