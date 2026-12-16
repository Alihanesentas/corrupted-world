extends Node
## Which regions are repaired (7.1). Listens to Events.region_repaired (sent by the repair
## terminals) and keeps one flag per region; when every region in REGIONS is repaired it
## sends all_regions_repaired once (the Core gate opens on it). Readers: the Core gate,
## skill unlocks (SkillData.is_unlocked takes repaired_regions()).
## Flags live for one run: dying and coming back at a checkpoint keeps them (the level is
## not reloaded); a new game (GameState loads GAME_SCENE) clears them.

## A region got its flag (the first time only).
signal region_flag_set(region_id: StringName)
## Every region in REGIONS is repaired. Sent once per run.
signal all_regions_repaired

## Regions the Core gate waits for.
const REGIONS: Array[StringName] = [&"memory", &"network", &"storage"]

var _repaired: Array[StringName] = []


func _ready() -> void:
	Events.region_repaired.connect(_on_region_repaired)
	GameState.scene_change_started.connect(_on_scene_change_started)


func is_repaired(region_id: StringName) -> bool:
	return _repaired.has(region_id)


## Repaired regions in the order they were repaired (a copy).
func repaired_regions() -> Array[StringName]:
	return _repaired.duplicate()


func all_repaired() -> bool:
	return REGIONS.all(func(r: StringName) -> bool: return _repaired.has(r))


## Clears every flag (new game; tests).
func reset() -> void:
	_repaired.clear()


func _on_region_repaired(region_id: StringName) -> void:
	if not REGIONS.has(region_id):
		push_warning("RegionState: unknown region %s" % region_id)
		return
	if _repaired.has(region_id):
		return
	_repaired.append(region_id)
	region_flag_set.emit(region_id)
	if all_repaired():
		all_regions_repaired.emit()


func _on_scene_change_started(path: String) -> void:
	if path == GameState.GAME_SCENE:
		reset()
