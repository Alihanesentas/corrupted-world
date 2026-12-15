class_name VolumeSlider
extends HSlider
## Master volume (8.3 settings), 0-100 %, applied to an audio bus at once.

@export var bus_name: StringName = &"Master"


func _ready() -> void:
	min_value = 0.0
	max_value = 1.0
	step = 0.05
	var bus := AudioServer.get_bus_index(bus_name)
	value = db_to_linear(AudioServer.get_bus_volume_db(bus)) if bus >= 0 else 1.0
	value_changed.connect(_on_value_changed)


func _on_value_changed(v: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, v <= 0.0)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v, 0.0001)))
