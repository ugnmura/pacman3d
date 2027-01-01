extends Node
## Replaces the ScriptableObjectArchitecture events/variables used by the
## original C# code (GameEvent / IntGameEvent / BoolVariable / IntVariable /
## FloatVariable). All gameplay scripts talk to this singleton instead.

signal power_pellet_collect
signal power_pellet_end
signal game_clear
signal pause_game
signal player_die(lives_left: int)

signal total_score_changed(value: int)
signal lives_changed(value: int)
signal can_interact_changed(value: bool)

var total_score := 0
var can_interact := false

var respawn_animation_time := 2.0
var mouse_sensitivity := 1.0
var lives_left := 3

func set_total_score(value: int) -> void:
	total_score = value
	total_score_changed.emit(value)

func set_lives_left(value: int) -> void:
	lives_left = value
	lives_changed.emit(value)

func set_can_interact(value: bool) -> void:
	can_interact = value
	can_interact_changed.emit(value)
