class_name UIManager
extends Control
## Upgraded arcade HUD & overlay manager: framed toggleable radar minimap,
## animated score/high-score & pellet progress, power-mode countdown bar,
## ghost-eat combo popups, subtle proximity danger border, live pause settings,
## and polished Game Over / Stage Clear screens.

var score_display: Label
var stage_label: Label
var best_label: Label
var pellet_progress: ProgressBar
var pellets_label: Label
var lives_holder: HBoxContainer
var in_game_ui: Control
var pause_menu: Control
var game_over_screen: Control
var game_over_stats: Label
var game_over_new_best: Label
var game_clear_screen: Control
var game_clear_score_display: Label
var game_clear_new_best: Label
var minimap_frame: PanelContainer
var radar_minimap: RadarMinimap
var power_bar_panel: PanelContainer
var power_label: Label
var power_progress: ProgressBar
var combo_popup: Label
var ready_banner: Label
var streak_badge: Label
var dash_bar: ProgressBar
var dash_label: Label
var reticle: TextureRect
var controls_hint: PanelContainer
var danger_overlay: Panel
var flash_overlay: ColorRect
var _flash_tween: Tween = null

var _pause_vol_slider: HSlider
var _pause_vol_val: Label
var _pause_sens_slider: HSlider
var _pause_sens_val: Label
var _pause_fov_slider: HSlider
var _pause_fov_val: Label

var _pacman_life_icon: Texture2D = null
var _lives := 3
var _start_high_score := 0
var _minimap_expanded := false
var _hint_timer := 5.5
var _combo_tween: Tween = null
var _ready_tween: Tween = null


func _ready() -> void:
	score_display = get_node("InGame/ScorePanel/VBox/ScoreDisplay") as Label
	stage_label = get_node("InGame/ScorePanel/VBox/TopRow/StageLabel") as Label
	best_label = get_node("InGame/ScorePanel/VBox/TopRow/BestLabel") as Label
	pellet_progress = get_node("InGame/ScorePanel/VBox/PelletRow/PelletProgress") as ProgressBar
	pellets_label = get_node("InGame/ScorePanel/VBox/PelletRow/PelletsLabel") as Label
	lives_holder = get_node("InGame/LivesPanel/VBox/PacmanLivesLeft") as HBoxContainer
	in_game_ui = get_node("InGame") as Control
	pause_menu = get_node("Paused") as Control
	game_over_screen = get_node("GameOverScreen") as Control
	game_over_stats = get_node("GameOverScreen/Card/VBox/Stats") as Label
	game_over_new_best = get_node("GameOverScreen/Card/VBox/NewBest") as Label
	game_clear_screen = get_node("GameClearScreen") as Control
	game_clear_score_display = get_node("GameClearScreen/Card/VBox/Score") as Label
	game_clear_new_best = get_node("GameClearScreen/Card/VBox/NewBest") as Label
	minimap_frame = get_node("InGame/MinimapFrame") as PanelContainer
	radar_minimap = get_node("InGame/MinimapFrame/VBox/Minimap") as RadarMinimap
	power_bar_panel = get_node("InGame/PowerBarPanel") as PanelContainer
	power_label = get_node("InGame/PowerBarPanel/VBox/PowerLabel") as Label
	power_progress = get_node("InGame/PowerBarPanel/VBox/PowerProgress") as ProgressBar
	combo_popup = get_node("InGame/ComboPopup") as Label
	ready_banner = get_node("InGame/ReadyBanner") as Label
	streak_badge = get_node("InGame/StreakBadge") as Label
	dash_bar = get_node("InGame/DashPanel/VBox/DashBar") as ProgressBar
	dash_label = get_node("InGame/DashPanel/VBox/Top/DashLabel") as Label
	reticle = get_node("InGame/Reticle") as TextureRect
	controls_hint = get_node("InGame/ControlsHint") as PanelContainer
	danger_overlay = get_node("DangerOverlay") as Panel
	flash_overlay = get_node_or_null("FlashOverlay") as ColorRect

	_pause_vol_slider = get_node("Paused/Card/VBox/VolRow/Slider") as HSlider
	_pause_vol_val = get_node("Paused/Card/VBox/VolRow/Val") as Label
	_pause_sens_slider = get_node("Paused/Card/VBox/SensRow/Slider") as HSlider
	_pause_sens_val = get_node("Paused/Card/VBox/SensRow/Val") as Label
	_pause_fov_slider = get_node("Paused/Card/VBox/FovRow/Slider") as HSlider
	_pause_fov_val = get_node("Paused/Card/VBox/FovRow/Val") as Label
	_sync_pause_sliders()
	_pause_vol_slider.value_changed.connect(_on_pause_vol_changed)
	_pause_sens_slider.value_changed.connect(_on_pause_sens_changed)
	_pause_fov_slider.value_changed.connect(_on_pause_fov_changed)
	_wire_button_hover_sfx(self)

	_start_high_score = Events.high_score
	_lives = maxi(Events.lives_left, 1)
	if stage_label:
		stage_label.text = "STAGE %d" % Events.stage
	Events.set_can_interact(true)
	Events.total_score_changed.connect(_update_score)
	Events.high_score_changed.connect(_update_high_score)
	Events.lives_changed.connect(_update_lives)
	Events.pellets_changed.connect(_update_pellets)
	Events.game_clear.connect(_on_game_clear)
	Events.pause_game.connect(_toggle_pause)
	Events.power_pellet_collect.connect(_on_power_start)
	Events.power_pellet_end.connect(_on_power_end)
	Events.ghost_eaten_score.connect(_on_ghost_eaten_score)
	Events.player_die.connect(_on_player_die)
	Events.streak_changed.connect(_on_streak_changed)
	Events.bonus_collected.connect(_on_bonus_collected)
	Events.dash_state_changed.connect(_on_dash_state_changed)

	_pacman_life_icon = load("res://textures/Pacman.png")
	_setup_lives()
	_update_score(Events.total_score)
	_update_high_score(Events.high_score)
	_update_pellets(Events.pellets_remaining, Events.pellets_total)
	set_cursor(false)
	_fade_entry_curtain()
	_show_ready_banner("STAGE %d  —  READY!" % Events.stage)


func _exit_tree() -> void:
	if Events.total_score_changed.is_connected(_update_score):
		Events.total_score_changed.disconnect(_update_score)
	if Events.high_score_changed.is_connected(_update_high_score):
		Events.high_score_changed.disconnect(_update_high_score)
	if Events.lives_changed.is_connected(_update_lives):
		Events.lives_changed.disconnect(_update_lives)
	if Events.pellets_changed.is_connected(_update_pellets):
		Events.pellets_changed.disconnect(_update_pellets)
	if Events.game_clear.is_connected(_on_game_clear):
		Events.game_clear.disconnect(_on_game_clear)
	if Events.pause_game.is_connected(_toggle_pause):
		Events.pause_game.disconnect(_toggle_pause)
	if Events.power_pellet_collect.is_connected(_on_power_start):
		Events.power_pellet_collect.disconnect(_on_power_start)
	if Events.power_pellet_end.is_connected(_on_power_end):
		Events.power_pellet_end.disconnect(_on_power_end)
	if Events.ghost_eaten_score.is_connected(_on_ghost_eaten_score):
		Events.ghost_eaten_score.disconnect(_on_ghost_eaten_score)
	if Events.player_die.is_connected(_on_player_die):
		Events.player_die.disconnect(_on_player_die)
	if Events.streak_changed.is_connected(_on_streak_changed):
		Events.streak_changed.disconnect(_on_streak_changed)
	if Events.bonus_collected.is_connected(_on_bonus_collected):
		Events.bonus_collected.disconnect(_on_bonus_collected)
	if Events.dash_state_changed.is_connected(_on_dash_state_changed):
		Events.dash_state_changed.disconnect(_on_dash_state_changed)


func _process(delta: float) -> void:
	# Power mode countdown bar
	if power_bar_panel and power_bar_panel.visible:
		var left := maxf(Events.power_pellet_time_left, 0.0)
		power_progress.max_value = maxf(Events.power_pellet_duration, 0.1)
		power_progress.value = left
		power_label.text = "POWER MODE   %.1fs" % left
		if left <= 3.5:
			var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 1000.0 * 16.0)
			power_label.modulate = Color(1.0, 0.35 + pulse * 0.55, 0.25 + pulse * 0.45, 1.0)
		else:
			power_label.modulate = Color.WHITE

	# Subtle red danger border when a deadly ghost is close
	if danger_overlay:
		var d := clampf((Events.danger_level - 0.35) / 0.65, 0.0, 1.0)
		var pulse := 0.65 + 0.35 * sin(Time.get_ticks_msec() / 1000.0 * 10.0)
		danger_overlay.modulate.a = d * 0.55 * pulse if Events.can_interact else 0.0

	# Fade out controls hint after first few seconds
	if controls_hint and controls_hint.visible and Events.can_interact:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			controls_hint.modulate.a = maxf(controls_hint.modulate.a - delta * 0.9, 0.0)
			if controls_hint.modulate.a <= 0.01:
				controls_hint.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_M and Events.can_interact:
			_toggle_minimap_size()
			Sound.play_ui_click()
		elif (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_R) and game_clear_screen.visible:
			_on_next_stage_pressed()
		elif event.keycode == KEY_R and (pause_menu.visible or game_over_screen.visible):
			_on_retry_pressed()


func _wire_button_hover_sfx(root: Node) -> void:
	for child in root.get_children():
		if child is BaseButton:
			child.mouse_entered.connect(func(): Sound.play_ui_hover())
		_wire_button_hover_sfx(child)


func _show_ready_banner(msg: String) -> void:
	if ready_banner == null:
		return
	ready_banner.text = msg
	ready_banner.visible = true
	ready_banner.modulate = Color(1.0, 1.0, 1.0, 0.0)
	ready_banner.pivot_offset = ready_banner.size * 0.5
	ready_banner.scale = Vector2(1.18, 1.18)
	if _ready_tween and _ready_tween.is_valid():
		_ready_tween.kill()
	_ready_tween = create_tween()
	_ready_tween.set_parallel(true)
	_ready_tween.tween_property(ready_banner, "modulate:a", 1.0, 0.18)
	_ready_tween.tween_property(ready_banner, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK)
	_ready_tween.set_parallel(false)
	_ready_tween.tween_interval(1.0)
	_ready_tween.tween_property(ready_banner, "modulate:a", 0.0, 0.35)
	_ready_tween.tween_callback(func(): ready_banner.visible = false)


func _fade_entry_curtain() -> void:
	if flash_overlay == null:
		return
	flash_overlay.color = Color(0.02, 0.03, 0.06, 0.82)
	var tw := create_tween()
	tw.tween_property(flash_overlay, "color:a", 0.0, 0.24).set_trans(Tween.TRANS_SINE)


func _screen_flash(col: Color, peak_alpha: float, dur: float = 0.26) -> void:
	if flash_overlay == null:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	flash_overlay.color = Color(col.r, col.g, col.b, peak_alpha)
	_flash_tween = create_tween()
	_flash_tween.tween_property(flash_overlay, "color:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_player_die(lives_remaining: int) -> void:
	_screen_flash(Color(1.0, 0.16, 0.18), 0.34, 0.38)
	if lives_remaining > 0:
		get_tree().create_timer(Events.respawn_animation_time).timeout.connect(
			func():
				if is_instance_valid(self) and Events.can_interact:
					_show_ready_banner("READY!")
		)


func _toggle_minimap_size() -> void:
	_minimap_expanded = not _minimap_expanded
	if radar_minimap:
		radar_minimap.expanded = _minimap_expanded
	var target_size := Vector2(380, 424) if _minimap_expanded else Vector2(244, 274)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(minimap_frame, "size", target_size, 0.18)


## Pacman.png has its mouth pointing up; the HUD shows it facing right.
func _life_icon_facing_right() -> Texture2D:
	var img := _pacman_life_icon.get_image()
	if img.is_compressed():
		img.decompress()
	img.rotate_90(CLOCKWISE)
	return ImageTexture.create_from_image(img)


func _setup_lives() -> void:
	for c in lives_holder.get_children():
		c.queue_free()
	for i in _lives:
		var icon := TextureRect.new()
		icon.texture = _life_icon_facing_right()
		icon.modulate = Color(1, 0.92, 0.15, 1)
		icon.custom_minimum_size = Vector2(54, 54)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lives_holder.add_child(icon)


func _update_lives(value: int) -> void:
	_lives = value
	for i in range(lives_holder.get_child_count()):
		lives_holder.get_child(i).visible = i < value
	if value == 0:
		_game_over()


func _update_score(value: int) -> void:
	if score_display:
		score_display.text = str(value)
		score_display.pivot_offset = score_display.size * 0.5
		if value > 0:
			var tw := create_tween()
			score_display.scale = Vector2(1.16, 1.16)
			tw.tween_property(score_display, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK)


func _update_high_score(value: int) -> void:
	if best_label:
		best_label.text = "BEST " + str(value)


func _update_pellets(remaining: int, total: int) -> void:
	if pellet_progress and total > 0:
		pellet_progress.max_value = float(total)
		pellet_progress.value = float(total - remaining)
	if pellets_label:
		pellets_label.text = "%d LEFT" % remaining


func _on_power_start() -> void:
	_screen_flash(Color(1.0, 0.58, 0.16), 0.18, 0.30)
	if power_bar_panel:
		power_bar_panel.visible = true
	if reticle:
		reticle.modulate = Color(1.0, 0.65, 0.2, 0.72)


func _on_power_end() -> void:
	if power_bar_panel:
		power_bar_panel.visible = false
	if reticle:
		reticle.modulate = Color(1.0, 1.0, 1.0, 0.42)


func _on_ghost_eaten_score(points: int, combo: int) -> void:
	_screen_flash(Color(0.35, 0.95, 1.0), 0.22, 0.26)
	_show_popup("+%d  GHOST ×%d!  (+1.2s)" % [points, combo], Color(0.45, 0.98, 1.0, 1.0))


func _on_bonus_collected(points: int) -> void:
	_screen_flash(Color(0.25, 1.0, 0.72), 0.20, 0.28)
	_show_popup("+%d  BONUS GEM!" % points, Color(0.28, 1.0, 0.72, 1.0))


func _show_popup(msg: String, col: Color) -> void:
	if combo_popup == null:
		return
	if ready_banner and ready_banner.visible:
		ready_banner.visible = false
	combo_popup.text = msg
	combo_popup.visible = true
	combo_popup.modulate = col
	combo_popup.pivot_offset = combo_popup.size * 0.5
	combo_popup.scale = Vector2(1.32, 1.32)
	if _combo_tween and _combo_tween.is_valid():
		_combo_tween.kill()
	_combo_tween = create_tween()
	_combo_tween.tween_property(combo_popup, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	_combo_tween.tween_interval(0.75)
	_combo_tween.tween_property(combo_popup, "modulate:a", 0.0, 0.3)
	_combo_tween.tween_callback(func(): combo_popup.visible = false)


func _on_streak_changed(streak: int, mult: int) -> void:
	if streak_badge == null:
		return
	if streak < 3:
		streak_badge.visible = false
		return
	streak_badge.visible = true
	streak_badge.text = "STREAK %d   ×%d" % [streak, mult]
	if mult >= 4:
		streak_badge.modulate = Color(0.42, 0.98, 1.0, 1.0)
	elif mult >= 3:
		streak_badge.modulate = Color(1.0, 0.58, 0.22, 1.0)
	elif mult >= 2:
		streak_badge.modulate = Color(1.0, 0.90, 0.30, 1.0)
	else:
		streak_badge.modulate = Color(0.92, 0.94, 1.0, 0.92)


func _on_dash_state_changed(charge: float, active: bool) -> void:
	if dash_bar:
		dash_bar.value = charge
	if dash_label:
		if active:
			dash_label.text = "DASH!"
			dash_label.modulate = Color(1.0, 0.94, 0.35, 1.0)
		elif charge >= 0.99:
			dash_label.text = "DASH"
			dash_label.modulate = Color(0.45, 0.95, 1.0, 1.0)
		else:
			dash_label.text = "CHARGE"
			dash_label.modulate = Color(0.62, 0.72, 0.84, 0.85)


func _game_over() -> void:
	in_game_ui.visible = false
	pause_menu.visible = false
	game_over_screen.visible = true
	var cleared := maxi(Events.pellets_total - Events.pellets_remaining, 0)
	game_over_stats.text = "Stage %d  ·  Score: %d  ·  Best: %d\nPellets: %d / %d  ·  Best Streak: %d" % [Events.stage, Events.total_score, Events.high_score, cleared, Events.pellets_total, Events.best_run_streak]
	game_over_new_best.visible = Events.total_score > _start_high_score and Events.total_score > 0
	set_cursor(true)


func _on_game_clear() -> void:
	in_game_ui.visible = false
	pause_menu.visible = false
	game_clear_screen.visible = true
	game_clear_score_display.text = "Score: %d  ·  Best: %d\nBest Streak: %d" % [Events.total_score, Events.high_score, Events.best_run_streak]
	game_clear_new_best.visible = Events.total_score > _start_high_score and Events.total_score > 0
	set_cursor(true)


func set_cursor(visible: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if visible else Input.MOUSE_MODE_CAPTURED


func _toggle_pause() -> void:
	if game_over_screen.visible or game_clear_screen.visible:
		return
	var now_paused := Engine.time_scale != 0.0
	Engine.time_scale = 0.0 if now_paused else 1.0
	set_cursor(now_paused)
	pause_menu.visible = now_paused
	if now_paused:
		_sync_pause_sliders()
	Events.set_can_interact(not now_paused)


func _sync_pause_sliders() -> void:
	if _pause_vol_slider:
		_pause_vol_slider.set_value_no_signal(Events.master_volume)
		_pause_vol_val.text = "%d%%" % int(round(Events.master_volume * 100.0))
	if _pause_sens_slider:
		_pause_sens_slider.set_value_no_signal(Events.mouse_sensitivity)
		_pause_sens_val.text = "%.2fx" % Events.mouse_sensitivity
	if _pause_fov_slider:
		_pause_fov_slider.set_value_no_signal(Events.fov)
		_pause_fov_val.text = "%d°" % int(Events.fov)


func _on_pause_vol_changed(val: float) -> void:
	Events.master_volume = val
	_pause_vol_val.text = "%d%%" % int(round(val * 100.0))
	Events.apply_setting_change()


func _on_pause_sens_changed(val: float) -> void:
	Events.mouse_sensitivity = val
	_pause_sens_val.text = "%.2fx" % val
	Events.apply_setting_change()


func _on_pause_fov_changed(val: float) -> void:
	Events.fov = val
	_pause_fov_val.text = "%d°" % int(val)
	Events.apply_setting_change()


func _on_continue_pressed() -> void:
	Sound.play_ui_click()
	_toggle_pause()


func _on_next_stage_pressed() -> void:
	Sound.play_ui_click()
	Events.stage += 1
	Events.power_pellet_time_left = 0.0
	Events.danger_level = 0.0
	SceneLoader.load_scene(SceneLoader.MAIN)


func _on_retry_pressed() -> void:
	Sound.play_ui_click()
	Events.stage = 1
	Events.best_run_streak = 0
	Events.set_total_score(0)
	Events.set_lives_left(3)
	Events.power_pellet_time_left = 0.0
	Events.danger_level = 0.0
	SceneLoader.load_scene(SceneLoader.MAIN)


func _on_main_menu_pressed() -> void:
	Sound.play_ui_click()
	Events.stage = 1
	Events.best_run_streak = 0
	Events.set_total_score(0)
	Events.set_lives_left(3)
	Events.power_pellet_time_left = 0.0
	Events.danger_level = 0.0
	set_cursor(true)
	SceneLoader.load_scene(SceneLoader.MAIN_MENU)
