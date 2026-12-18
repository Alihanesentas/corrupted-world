class_name VolumeSlider
extends HSlider
## Volume of one audio bus (8.3 settings), 0-100 %. Goes through the Settings
## autoload, which applies it at once and saves it for the next start.

@export var bus_name: StringName = &"Master"


func _ready() -> void:
	min_value = 0.0
	max_value = 1.0
	step = 0.05
	set_value_no_signal(Settings.get_volume(bus_name))
	value_changed.connect(_on_value_changed)


func _on_value_changed(v: float) -> void:
	Settings.set_volume(bus_name, v)
