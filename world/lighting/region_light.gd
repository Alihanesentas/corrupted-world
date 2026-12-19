class_name RegionLight
extends OmniLight3D
## One region's fill light (1.8, x 17 Dec 2026). While the region is broken it is a dim
## rust red that flickers like a bad signal; when the region is repaired it fades in
## fade_seconds to the region's own calm accent colour (docs/art-direction.md) and stops
## flickering. region_id is &"memory", &"network" or &"storage" (RegionState), or &"core",
## which calms when the Virus dies. WorldLighting places it over the region.
## In GROUP, so other code can ask which region a point is in (RepairStrike's ring colour).

const GROUP := &"region_light"

@export var region_id: StringName
## Path from the world root to the region scene this light hangs over.
@export var region_path: NodePath
@export var height := 12.0
@export_group("Colours")
@export var broken_color := Color(0.62, 0.16, 0.12)
@export var broken_energy := 0.7
@export var calm_color := Color(0.55, 0.6, 0.45)
@export var calm_energy := 0.9
@export var fade_seconds := 2.0
@export_group("Flicker")
## How much of the energy a flicker can take away (0 = steady, 1 = can go dark).
@export_range(0.0, 1.0) var flicker_amount := 0.45
## Shortest and longest time one flicker level holds, in seconds.
@export var flicker_min_hold := 0.04
@export var flicker_max_hold := 0.35

var repaired := false
## Energy before the flicker is taken off; the tween moves this, not light_energy.
var base_energy := 0.0
var _hold_left := 0.0
var _dip := 0.0
var _fade: Tween


func _ready() -> void:
	add_to_group(GROUP)
	shadow_enabled = false # decision 4: only the sun casts shadows
	light_color = broken_color
	base_energy = broken_energy
	light_energy = base_energy
	if region_id == &"core":
		Events.boss_defeated.connect(_calm)
	else:
		Events.region_repaired.connect(_on_region_repaired)
		if RegionState.is_repaired(region_id):
			_calm(true)


func _process(delta: float) -> void:
	if repaired:
		light_energy = base_energy
		return
	# Stepped, uneven flicker: hold one level for a random short time, then jump.
	_hold_left -= delta
	if _hold_left <= 0.0:
		_hold_left = randf_range(flicker_min_hold, flicker_max_hold)
		_dip = randf() * flicker_amount
	light_energy = base_energy * (1.0 - _dip)


func _on_region_repaired(id: StringName) -> void:
	if id == region_id:
		_calm()


## Fades to the calm colour; instant skips the fade (region already repaired on load).
func _calm(instant := false) -> void:
	if repaired:
		return
	repaired = true
	if _fade:
		_fade.kill()
	if instant or fade_seconds <= 0.0:
		light_color = calm_color
		base_energy = calm_energy
		light_energy = calm_energy
		return
	_fade = create_tween().set_parallel()
	_fade.tween_property(self, ^"light_color", calm_color, fade_seconds)
	_fade.tween_property(self, ^"base_energy", calm_energy, fade_seconds)
