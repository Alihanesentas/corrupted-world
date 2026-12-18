class_name ComboUnlocks
extends Resource
## Level requirements for switching weapons on the fourth hit.

const BLADE: StringName = &"kill_blade"
const CABLE: StringName = &"data_cable"

@export_range(1, 100, 1, "or_greater") var blade_to_cable: int = 2
@export_range(1, 100, 1, "or_greater") var cable_to_blade: int = 3


func required_level(previous: StringName, finisher: StringName) -> int:
	if previous == BLADE and finisher == CABLE:
		return blade_to_cable
	if previous == CABLE and finisher == BLADE:
		return cable_to_blade
	return 1
