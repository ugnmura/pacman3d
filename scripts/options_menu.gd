class_name OptionsMenu
extends Node
## Drives the interactive Options screen (Sensitivity, FOV, Neon Edge Outlines,
## Power Mode Camera Shake, and Reset Defaults) with live persistence via Events.

@export var sensitivity_slider: NodePath
@export var sensitivity_label: NodePath
@export var fov_slider: NodePath
@export var fov_label: NodePath
@export var edge_toggle: NodePath
@export var shake_toggle: NodePath

var _sens_slider: Slider
var _sens_label: Label
var _fov_slider: Slider
var _fov_label: Label
var _edge_btn: CheckButton
var _shake_btn: CheckButton


func _ready() -> void:
	_sens_slider = get_node_or_null(sensitivity_slider) as Slider
	_sens_label = get_node_or_null(sensitivity_label) as Label
	_fov_slider = get_node_or_null(fov_slider) as Slider
	_fov_label = get_node_or_null(fov_label) as Label
	_edge_btn = get_node_or_null(edge_toggle) as CheckButton
	_shake_btn = get_node_or_null(shake_toggle) as CheckButton

	_sync_from_events()

	if _sens_slider:
		_sens_slider.value_changed.connect(_on_sensitivity)
	if _fov_slider:
		_fov_slider.value_changed.connect(_on_fov)
	if _edge_btn:
		_edge_btn.toggled.connect(_on_edge_toggled)
	if _shake_btn:
		_shake_btn.toggled.connect(_on_shake_toggled)


func _sync_from_events() -> void:
	if _sens_slider:
		_sens_slider.set_value_no_signal(Events.mouse_sensitivity)
	if _sens_label:
		_sens_label.text = "%.2fx" % Events.mouse_sensitivity
	if _fov_slider:
		_fov_slider.set_value_no_signal(Events.fov)
	if _fov_label:
		_fov_label.text = "%d°" % int(Events.fov)
	if _edge_btn:
		_edge_btn.set_pressed_no_signal(Events.edge_outlines_enabled)
		_edge_btn.text = "ON" if Events.edge_outlines_enabled else "OFF"
	if _shake_btn:
		_shake_btn.set_pressed_no_signal(Events.screen_shake_enabled)
		_shake_btn.text = "ON" if Events.screen_shake_enabled else "OFF"


func _on_sensitivity(val: float) -> void:
	Events.mouse_sensitivity = val
	if _sens_label:
		_sens_label.text = "%.2fx" % val
	Events.apply_setting_change()


func _on_fov(val: float) -> void:
	Events.fov = val
	if _fov_label:
		_fov_label.text = "%d°" % int(val)
	Events.apply_setting_change()


func _on_edge_toggled(enabled: bool) -> void:
	Events.edge_outlines_enabled = enabled
	if _edge_btn:
		_edge_btn.text = "ON" if enabled else "OFF"
	Events.apply_setting_change()


func _on_shake_toggled(enabled: bool) -> void:
	Events.screen_shake_enabled = enabled
	if _shake_btn:
		_shake_btn.text = "ON" if enabled else "OFF"
	Events.apply_setting_change()


func _on_reset() -> void:
	Events.reset_default_settings()
	_sync_from_events()
