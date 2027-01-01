extends Node
## Shared reference to the live player so ghost targeting scripts can read
## PlayerMovement.Position / PlayerMovement.Direction (which are `static`
## properties in the original that read the singleton instance).

var player = null   # the Player node (has PlayerMovement)


func position() -> Vector2i:
	if player == null:
		return Vector2i.ZERO
	return MapData.position_to_index(player.global_position)


func direction() -> Vector2i:
	if player == null:
		return Vector2i.ZERO
	return player.get_direction()
