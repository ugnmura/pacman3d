class_name OptionsMenu
extends Node
## Port of OptionsMenu.cs + the sensitivity slider. The original used an
## AudioMixer (MasterVolume/MusicVolume/SfxVolume, dB = log10(v)*20); there are
## no audio assets in the project so those sliders are kept for layout parity
## but do nothing. The sensitivity slider (range 0..1, default 1) stores
## Events.mouse_sensitivity, which multiplies raw mouse look exactly like the
## original's `lookInput *= mouseSensitivity`.
##
## The sliders are referenced by node path and resolved in _ready: Godot does
## not reliably resolve a typed node export (e.g. `@export var x: Slider`)
## from a NodePath assigned in the .tscn before _ready runs, which left the
## export Nil and crashed the first line of _ready.

@export var sensitivity_slider: NodePath
@export var master_slider: NodePath
@export var music_slider: NodePath
@export var sfx_slider: NodePath


func _ready() -> void:
	var sensitivity := get_node(sensitivity_slider) as Slider
	sensitivity.min_value = 0.0
	sensitivity.max_value = 1.0
	sensitivity.value = Events.mouse_sensitivity
	sensitivity.value_changed.connect(_on_sensitivity)
	var master := get_node(master_slider) as Slider
	master.min_value = 0.001
	master.max_value = 1.0
	master.value = 1.0
	var music := get_node(music_slider) as Slider
	music.min_value = 0.001
	music.max_value = 1.0
	music.value = 1.0
	var sfx := get_node(sfx_slider) as Slider
	sfx.min_value = 0.001
	sfx.max_value = 1.0
	sfx.value = 1.0
	# Original audioMixer.SetFloat(param, log10(val)*20): no audio in this port.


func _on_sensitivity(val: float) -> void:
	Events.mouse_sensitivity = val
