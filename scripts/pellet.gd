class_name Pellet
extends Collectable
## Registry for remaining standalone collectable nodes (Power Pellets).
## Regular pellets live in the single-draw-call PelletField MultiMesh.

static var _all_food: Array[Pellet] = []


static func reset_registry() -> void:
	_all_food.clear()


static func get_all_food() -> Array[Pellet]:
	return _all_food


func _ready() -> void:
	super._ready()
	_all_food.append(self)


func _get_collected() -> void:
	_all_food.erase(self)
	super._get_collected()
