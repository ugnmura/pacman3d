class_name UIManager
extends Control
## Port of UIManager.cs: score display, lives, pause menu, game-over and
## game-clear screens, and cursor handling. Layout / text / font sizes come
## from the original UI.unity (VT323, score 72, titles 100, buttons 70).

var score_display: Label
var lives_holder: HBoxContainer
var in_game_ui: Control
var pause_menu: Panel
var game_over_screen: Control
var game_clear_screen: Control
var game_clear_score_display: Label
var minimap_container: TextureRect

var _pacman_life_icon: Texture2D = null
var _lives := 3


func _ready() -> void:
	score_display = get_node("InGame/ScoreDisplay") as Label
	lives_holder = get_node("InGame/PacmanLivesLeft") as HBoxContainer
	in_game_ui = get_node("InGame") as Control
	pause_menu = get_node("Paused") as Panel
	game_over_screen = get_node("GameOverScreen") as Control
	game_clear_screen = get_node("GameClearScreen") as Control
	game_clear_score_display = get_node("GameClearScreen/VBox/Score") as Label
	minimap_container = get_node("Minimap") as TextureRect

	Events.set_can_interact(true)
	Events.total_score_changed.connect(_update_score)
	Events.lives_changed.connect(_update_lives)
	Events.game_clear.connect(_on_game_clear)
	Events.pause_game.connect(_toggle_pause)
	_pacman_life_icon = load("res://textures/Pacman.png")
	_setup_lives()
	_update_score(Events.total_score)
	set_cursor(false)
	_show_minimap()


## The map loader's minimap SubViewport3D renders the top-down maze; display
## its texture in the corner (the original shows the same 256x256 RT).
func _show_minimap() -> void:
	var svp := get_tree().get_first_node_in_group("minimap_viewport") as SubViewport
	if svp:
		minimap_container.texture = svp.get_texture()


func _exit_tree() -> void:
	if Events.total_score_changed.is_connected(_update_score):
		Events.total_score_changed.disconnect(_update_score)
	if Events.lives_changed.is_connected(_update_lives):
		Events.lives_changed.disconnect(_update_lives)
	if Events.game_clear.is_connected(_on_game_clear):
		Events.game_clear.disconnect(_on_game_clear)
	if Events.pause_game.is_connected(_toggle_pause):
		Events.pause_game.disconnect(_toggle_pause)


## Port of SetupLives: lives_holder gets one pacman icon per life.
func _setup_lives() -> void:
	for c in lives_holder.get_children():
		c.queue_free()
	for i in _lives:
		var icon := TextureRect.new()
		icon.texture = _pacman_life_icon
		icon.modulate = Color(1, 1, 0, 1)
		icon.custom_minimum_size = Vector2(75, 75)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lives_holder.add_child(icon)


func _update_lives(value: int) -> void:
	_lives = value
	for i in range(lives_holder.get_child_count()):
		if i >= value:
			lives_holder.get_child(i).visible = false
	if value == 0:
		_game_over()


func _update_score(value: int) -> void:
	if score_display:
		score_display.text = str(value)


func _game_over() -> void:
	in_game_ui.visible = false
	pause_menu.visible = false
	game_over_screen.visible = true
	set_cursor(true)


func _on_game_clear() -> void:
	in_game_ui.visible = false
	game_clear_screen.visible = true
	game_clear_score_display.text = "Score: " + str(Events.total_score)
	set_cursor(true)


func set_cursor(visible: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED


## Port of TooglePause.
func _toggle_pause() -> void:
	if game_over_screen.visible or game_clear_screen.visible:
		return
	var now_paused := Engine.time_scale != 0.0
	Engine.time_scale = 0.0 if now_paused else 1.0
	set_cursor(now_paused)
	pause_menu.visible = now_paused
	Events.set_can_interact(not now_paused)


# --- button handlers ---
func _on_continue_pressed() -> void:
	_toggle_pause()

func _on_retry_pressed() -> void:
	Events.set_total_score(0)
	Events.set_lives_left(3)
	SceneLoader.load_scene(SceneLoader.MAIN)

func _on_main_menu_pressed() -> void:
	Events.set_total_score(0)
	Events.set_lives_left(3)
	set_cursor(true)
	SceneLoader.load_scene(SceneLoader.MAIN_MENU)
