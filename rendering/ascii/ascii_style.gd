class_name AsciiStyle
extends Resource
## How the ASCII pass draws one asset or material. Used by AsciiTag (per asset)
## and AsciiMaterialMap (per material). AsciiTwins numbers every style in use and
## writes these values into the shader's style table (one row per style).

## Atlas row (same order as SETS in tools/make_glyph_atlas.gd).
@export_enum("default", "floor", "enemy", "player", "hub", "memory", "network", "storage", "core",
		"metal", "trim", "chip", "cable", "glow", "pickup", "blade", "wire", "armor", "cloth", "hand")
var glyph_set: int = 0
## Multiplies the brightness before the glyph is picked.
@export_range(0.0, 2.0, 0.05) var brightness: float = 1.0
## How much it dims with distance (0 = never fades).
@export_range(0.0, 1.0, 0.05) var depth_fade: float = 0.6

@export_group("Separation")
## Bright outline on its own edge where it meets another style behind it
## (characters, weapons). Off for surfaces lying on others, or they draw a grid.
@export var outline: bool = false
## Darkens the background cells right around it (gap_strength in the shader), so it
## stands apart from what is behind it. Never darkens outlined styles (the hand).
@export var gap: bool = false
## Glyph colour of this style. How much it replaces the scene colour: colour_mix.
@export var colour: Color = Color.WHITE
## 0 = colour from the scene (lights, material), 1 = always `colour`.
@export_range(0.0, 1.0, 0.05) var colour_mix: float = 0.0
## Thicker glyph strokes (0 = regular). Weapons heavy, cloth light.
@export_range(0.0, 1.0, 0.05) var bold: float = 0.0


## Flags packed in one number for the style table: 1 = outline, 2 = gap.
func flags() -> int:
	return (1 if outline else 0) + (2 if gap else 0)
