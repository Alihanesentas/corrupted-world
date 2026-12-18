class_name UiSfx
## Interface sounds of the teaching chapters (12.18): terminal and circuit panel. Two sets
## with the same role names sit side by side so they can be compared in the game:
##   gen    - our own, made by tools/make_ui_sfx.gd (audio/sfx/ui/gen/)
##   kenney - Kenney's CC0 packs (audio/sfx/ui/kenney/, see assets/CREDITS.md)
## Pick the set by changing DEFAULT_SET, or at runtime with UiSfx.use_set(&"kenney").
## A role missing from the chosen set falls back to gen, so a half-filled set still plays.
## Plays through the Sfx autoload, so the voice cap and pitch jitter apply here too.

## key, ok, error, open, close, toggle, ping, glitch.
const ROLES: Array[StringName] = [&"key", &"ok", &"error", &"open", &"close", &"toggle", &"ping", &"glitch"]
const DEFAULT_SET: StringName = &"gen"
const FALLBACK_SET: StringName = &"gen"

## Engine meta key holding the runtime choice.
const META_KEY: StringName = &"ui_sfx_set"


## The set in use: DEFAULT_SET unless use_set() changed it.
static func current_set() -> StringName:
	return Engine.get_meta(META_KEY, DEFAULT_SET)


## Switches every later play() to `set_name` (gen or kenney).
static func use_set(set_name: StringName) -> void:
	Engine.set_meta(META_KEY, set_name)


## Plays `role` from the chosen set (or gen if that set lacks it). False if nothing played.
static func play(role: StringName, volume_db: float = 0.0) -> bool:
	var sfx := _sfx()
	return sfx != null and sfx.call("play", sound_name(role), null, volume_db)


## The Sfx sound name for `role`, e.g. &"ui/gen/key".
static func sound_name(role: StringName) -> StringName:
	var chosen := StringName("ui/%s/%s" % [current_set(), role])
	var sfx := _sfx()
	if sfx != null and not (sfx.call("variants", chosen) as Array).is_empty():
		return chosen
	return StringName("ui/%s/%s" % [FALLBACK_SET, role])


## The Sfx autoload found at runtime: naming it directly would break the compile of any script
## that uses UiSfx before the autoloads exist (headless tests, tools).
static func _sfx() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(^"Sfx") if tree else null
