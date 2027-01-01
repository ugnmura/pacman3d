class_name Ghost
extends Node3D
## Port of Ghost.cs: kill scoring (200, 400, 800, 1600 ...) and the eat flag.
## Sits as a child of the Ghost root (a CharacterBody3D running
## GhostMovement) so the two C# components on one GameObject map onto
## parent (movement) + child (scoring).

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
		# totalScore += (int)Mathf.Pow(killScore / 100, killedGhost) * 100
		Events.total_score += int(pow(kill_score / 100.0, float(_killed_ghost))) * 100
		Events.total_score_changed.emit(Events.total_score)
		_movement.get_eaten()
		is_dead = true


func _on_ghost_recover() -> void:
	is_dead = false
