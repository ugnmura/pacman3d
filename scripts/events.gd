extends Node
## Global event bus, persistent settings/high-score store, and live gameplay
## telemetry for HUD & shaders.

const SETTINGS_PATH := "user://pacman3d.cfg"

signal power_pellet_collect
signal power_pellet_end
signal game_clear
signal pause_game
signal player_die(lives_left: int)
signal ghost_eaten_score(points: int, combo: int)
signal streak_changed(streak: int, multiplier: int)
signal bonus_collected(points: int)
signal dash_state_changed(charge_ratio: float, active: bool)

signal total_score_changed(value: int)
signal high_score_changed(value: int)
signal lives_changed(value: int)
signal can_interact_changed(value: bool)
signal pellets_changed(remaining: int, total: int)
signal settings_changed

var total_score := 0
var high_score := 0
var stage := 1
var can_interact := false
var lives_left := 3

var pellets_remaining := 0
var pellets_total := 0
var power_pellet_time_left := 0.0
var power_pellet_duration := 15.0
var danger_level := 0.0
var pellet_streak := 0
var best_run_streak := 0
var streak_multiplier := 1
var dash_charge := 1.0
var dash_active := false

var respawn_animation_time := 2.0
var mouse_sensitivity := 1.0
var master_volume := 0.75
var fov := 68.0
var edge_outlines_enabled := true
var screen_shake_enabled := true


func _ready() -> void:
	load_settings()


func set_total_score(value: int) -> void:
	total_score = value
	total_score_changed.emit(value)
	if total_score > high_score:
		high_score = total_score
		high_score_changed.emit(high_score)
		save_settings()


func set_lives_left(value: int) -> void:
	lives_left = value
	lives_changed.emit(value)


func set_can_interact(value: bool) -> void:
	can_interact = value
	can_interact_changed.emit(value)


func set_pellets_remaining(remaining: int, total: int = -1) -> void:
	pellets_remaining = maxi(remaining, 0)
	if total >= 0:
		pellets_total = total
	pellets_changed.emit(pellets_remaining, pellets_total)


func set_streak(streak: int, mult: int) -> void:
	if streak > best_run_streak:
		best_run_streak = streak
	if pellet_streak == streak and streak_multiplier == mult:
		return
	pellet_streak = streak
	streak_multiplier = mult
	streak_changed.emit(streak, mult)


func set_dash_state(charge: float, active: bool) -> void:
	dash_charge = clampf(charge, 0.0, 1.0)
	dash_active = active
	dash_state_changed.emit(dash_charge, active)


func apply_setting_change() -> void:
	save_settings()
	settings_changed.emit()


func reset_default_settings() -> void:
	mouse_sensitivity = 1.0
	master_volume = 0.75
	fov = 68.0
	edge_outlines_enabled = true
	screen_shake_enabled = true
	apply_setting_change()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	high_score = int(cfg.get_value("stats", "high_score", 0))
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", 1.0)), 0.1, 2.0)
	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 0.75)), 0.0, 1.0)
	fov = clampf(float(cfg.get_value("display", "fov", 68.0)), 55.0, 100.0)
	edge_outlines_enabled = bool(cfg.get_value("graphics", "edge_outlines", true))
	screen_shake_enabled = bool(cfg.get_value("graphics", "screen_shake", true))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "high_score", high_score)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("display", "fov", fov)
	cfg.set_value("graphics", "edge_outlines", edge_outlines_enabled)
	cfg.set_value("graphics", "screen_shake", screen_shake_enabled)
	cfg.save(SETTINGS_PATH)
