class_name Pellet
extends Collectable
## Port of Pellet.cs: static registry of live pellets; updates HUD pellet count
## and emits game_clear when the last one is eaten.

static var _all_food: Array[Pellet] = []


static func reset_registry() -> void:
	_all_food.clear()


static func get_all_food() -> Array[Pellet]:
	return _all_food


func _ready() -> void:
	super._ready()
	_all_food.append(self)


func _get_collected() -> void:
	super._get_collected()
	_all_food.erase(self)
	Events.set_pellets_remaining(_all_food.size())
	if _all_food.is_empty():
		Events.game_clear.emit()
	queue_free()
