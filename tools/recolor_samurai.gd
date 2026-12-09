extends SceneTree
## Recolours the KayKit knight palette texture into the samurai palette from
## docs/art-direction.md. Run from the repo root:
##   "$GODOT" --headless --script tools/recolor_samurai.gd -- <in.png> <out.png>
## Grey metal -> ivory, brown leather -> dark lacquer, red cloth -> gold.
## Skin, black details and existing yellow stay as they are.

const IVORY_DARK := Color("#6E6A60")
const IVORY := Color("#F2EFE6")
const LACQUER_DARK := Color("#140E0C")
const LACQUER := Color("#4A2E26")
const GOLD_DARK := Color("#7A5200")
const GOLD := Color("#FFD166")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var img := Image.load_from_file(args[0])
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, recolor(img.get_pixel(x, y)))
	img.save_png(args[1])
	print("saved ", args[1])
	quit()


func recolor(c: Color) -> Color:
	var h := c.h
	var s := c.s
	var v := c.v
	if s < 0.18 and v > 0.2:
		return IVORY_DARK.lerp(IVORY, v)          # metal and white cloth
	if (h < 0.03 or h > 0.9) and s > 0.4:
		return GOLD_DARK.lerp(GOLD, v)            # red cape and gem
	if h < 0.11 and s > 0.4 and v < 0.8:
		return LACQUER_DARK.lerp(LACQUER, v)      # brown leather
	return c
