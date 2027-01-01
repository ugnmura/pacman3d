class_name Pellet
extends Collectable
## Port of Pellet.cs: a static registry of live pellets; raises game_clear when
## the last one is eaten.

static var _all_food: Array[Pellet] = []


## Static pellet-registry reset so a fresh map never inherits stale entries
## (the original's static list could hold dead refs across scene reloads).
## Declared here (not on PowerPellet) because scene_loader.gd calls it via
## Pellet, matching the original where the static lives on Pellet.
static func reset_registry() -> void:
	_all_food.clear()


func _ready() -> void:
	super._ready()
	_all_food.append(self)


func _get_collected() -> void:
	super._get_collected()
	_all_food.erase(self)
	if _all_food.is_empty():
		Events.game_clear.emit()
	queue_free()
