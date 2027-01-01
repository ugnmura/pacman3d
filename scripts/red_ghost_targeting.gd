class_name RedGhostTargeting
extends GhostTargeting
## Port of RedGhostTargeting.cs: target the player's current tile.

func get_target_tile(_position: Vector2i) -> Vector2:
	return Vector2(PlayerRef.position())
