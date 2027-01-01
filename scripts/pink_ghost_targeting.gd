class_name PinkGhostTargeting
extends GhostTargeting
## Port of PinkGhostTargeting.cs: target 4 tiles ahead of the player.

func get_target_tile(_position: Vector2i) -> Vector2:
	# C#: PlayerMovement.Position + PlayerMovement.Direction * predictionTiles
	# (Vector2Int + Vector2Int -> Vector2Int, then Vector2? from it)
	return Vector2(Vector2i(PlayerRef.position()) + Vector2i(PlayerRef.direction()) * prediction_tiles)
