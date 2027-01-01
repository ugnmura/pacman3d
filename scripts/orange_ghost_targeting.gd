class_name OrangeGhostTargeting
extends GhostTargeting
## Port of OrangeGhostTargeting.cs: chase the player when within 8 tiles,
## otherwise return "no target" (ghost keeps its scatter/chase target).

const DISTANCE_TO_PLAYER_FOR_SCATTER := 8.0


func get_target_tile(position: Vector2i) -> Vector2:
	var d := Vector2(PlayerRef.position()) - Vector2(position)
	if DISTANCE_TO_PLAYER_FOR_SCATTER * DISTANCE_TO_PLAYER_FOR_SCATTER > d.length_squared():
		return Vector2(PlayerRef.position())
	return NO_TARGET
