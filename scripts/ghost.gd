class_name Ghost
extends Node3D
## Port of Ghost.cs: kill scoring (200, 400, 800, 1600 ...) and the eat flag.

@export var kill_score := 200

static var _killed_ghost := 0

var is_dead := false
var _movement: GhostMovement = null


func _ready() -> void:
	_movement = get_parent() as GhostMovement
	if _movement:
		_movement.ghost_recover.connect(_on_ghost_recover)


static func reset_kill_count() -> void:
	_killed_ghost = 0


func die() -> void:
	if not is_dead:
		_killed_ghost += 1
		var points := int(pow(kill_score / 100.0, float(_killed_ghost))) * 100
		Sound.play_ghost_eat(_killed_ghost)
		Events.set_total_score(Events.total_score + points)
		Events.ghost_eaten_score.emit(points, _killed_ghost)
		_movement.get_eaten()
		is_dead = true


func _on_ghost_recover() -> void:
	is_dead = false
