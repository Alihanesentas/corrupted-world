class_name AsciiStyle
extends Resource
## How the ASCII pass draws one asset or material: its glyph set, brightness and
## depth fade. Used by AsciiTag (per asset) and AsciiMaterialMap (per material).

# Code step per glyph set in the mask (31 sets max, 0 = none). The mask is a
# float (HDR) target, so half steps for the outline flag stay exact.
const SET_STEP := 1.0 / 32.0

## Atlas row (same order as SETS in tools/make_glyph_atlas.gd).
@export_enum("default", "floor", "enemy", "player", "hub", "memory", "network", "storage", "core",
		"metal", "trim", "chip", "cable", "glow", "pickup", "blade", "wire")
var glyph_set: int = 0
## Multiplies the brightness before the glyph is picked.
@export_range(0.0, 2.0, 0.05) var brightness: float = 1.0
## How much it dims with distance (0 = never fades).
@export_range(0.0, 1.0, 0.05) var depth_fade: float = 0.6
## Bright outline where it meets another style (characters, enemies). Off for
## surfaces that lie on others, like floor plates, or they draw a grid.
@export var outline: bool = false


## Mask colour: r = set (+1, so 0 means "no style") plus half a step for the
## outline, g = brightness / 2, b = depth fade.
func code() -> Vector3:
	var set_code := glyph_set + 1 + (0.5 if outline else 0.0)
	return Vector3(set_code * SET_STEP, brightness * 0.5, depth_fade)
