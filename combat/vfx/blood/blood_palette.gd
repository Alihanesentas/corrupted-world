class_name BloodPalette
extends Resource
## How one kind of body bleeds (2.5, x 17 Dec 2026: more blood, light red, a palette per
## enemy). HitBurst uses the spray and stain colours, GlyphShatter the chunk colour; amount
## scales how many drops fly. BloodPalette.for_body() picks the palette for a body by its
## EnemyData id from palettes.tres, so no enemy scene needs a field for it.

const SET_PATH := "res://combat/vfx/blood/palettes.tres"

## Drop colour as it leaves the body, mid-flight and at the end of its life.
@export var spray_start := Color(1.0, 0.36, 0.33)
@export var spray_mid := Color(0.96, 0.16, 0.16)
@export var spray_end := Color(0.78, 0.07, 0.09)
## Floor stain and blood pool colour (alpha = how solid it starts).
@export var stain_color := Color(0.92, 0.14, 0.13, 0.9)
## Colour of the blood chunks when the body breaks apart.
@export var chunk_color := Color(0.96, 0.22, 0.2)
## Drop count multiplier (1 = HitBurst's own amount).
@export var amount := 1.0

static var _set: BloodPaletteSet


## The drop colour ramp for a CPUParticles3D (start → mid → end).
func spray_ramp() -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([spray_start, spray_mid, spray_end])
	return ramp


## The palette for a body: its EnemyData id's entry in palettes.tres, else the default.
## Works with the body itself or any node it owns (Hurtbox, TakedownTarget).
static func for_body(node: Node) -> BloodPalette:
	if _set == null:
		_set = load(SET_PATH) as BloodPaletteSet
	if _set == null:
		return BloodPalette.new()
	return _set.pick(_body_id(node))


static func _body_id(node: Node) -> StringName:
	var body := node
	while body != null:
		var data = body.get(&"data")
		if data is EnemyData:
			return (data as EnemyData).id
		if body.owner == null or body.owner == body:
			break
		body = body.owner
	return &""
