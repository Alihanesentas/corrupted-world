class_name ShakeSlider
extends HSlider
## Screen shake strength (8.3 settings, decided 19 Dec 2026), 0-100 %. Goes
## through the Settings autoload, which saves it; CameraRig reads it every frame.


func _ready() -> void:
	min_value = 0.0
	max_value = 1.0
	step = 0.05
	set_value_no_signal(Settings.get_shake())
	value_changed.connect(Settings.set_shake)
	Settings.changed.connect(_on_settings_changed)


## The other menu (pause vs main) may have changed it.
func _on_settings_changed() -> void:
	set_value_no_signal(Settings.get_shake())
