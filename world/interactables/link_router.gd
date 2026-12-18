class_name LinkRouter
extends Node3D
## One router of the dead link room (7.1): it carries a symbol ("<", "=", ">") and says
## "[E] Hold to link". It does not decide anything: holding the key for its HoldInteract's
## hold_time only sends `pressed`; a RouterSequence lights it or puts every router dark. Dark it
## shows white, lit the region's amber, on its symbol, its status band and a small floor light
## (readable under the ASCII filter). While the key is held they fill from white toward amber;
## letting go early drains them back and nothing happens. A LinkPanel shows the cable going in
## meanwhile.

## The player held the key long enough (or pressed it, without a HoldInteract).
signal pressed(router: LinkRouter)

## Symbol shown above it and matched against RouterSequence.order.
@export var symbol: StringName = &"<"
@export var interactable: Interactable
## Hold-to-use for the key. Empty: acts on the press.
@export var hold: HoldInteract
## The cable panel shown while the key is held. A finished hold waits its complete_time
## (CONNECTED on screen) before `pressed` goes out. Empty: `pressed` goes out at once.
@export var panel: LinkPanel
## Prompt verb: "[E] Hold to link".
@export var action_text: String = "Hold to link"

@export_group("Look")
## Symbol above the router, a TextMesh (a mesh, so the ASCII filter keeps it; a Label3D
## vanishes under it). Each router gets its own copy of the text. Empty: no symbol shown.
@export var symbol_mesh: MeshInstance3D
## Glow of the symbol.
@export_range(0.0, 16.0, 0.1) var symbol_energy: float = 4.0
## Glowing band on the body. Empty: no band.
@export var status_light: MeshInstance3D
## Light pooling on the floor around it. Empty: no light.
@export var floor_light: OmniLight3D
## Colour while dark (not linked yet). Not the floor's colour, not red.
@export var dark_color: Color = Color(0.92, 0.95, 0.92)
## Colour once linked.
@export var lit_color: Color = Color(1.0, 0.72, 0.3)
## Glow of the status band.
@export_range(0.0, 16.0, 0.1) var status_energy: float = 3.0
## Floor light brightness while dark and while lit. Lit is stronger: the rooms' blue-black
## floor gives little of the amber back.
@export_range(0.0, 16.0, 0.05) var dark_light_energy: float = 6.0
@export_range(0.0, 32.0, 0.05) var lit_light_energy: float = 16.0
## Floor light radius in metres; keep the pool off the walls behind it.
@export_range(0.2, 6.0, 0.05) var light_range: float = 2.2

var _lit: bool = false
var _band: StandardMaterial3D
var _symbol_glow: StandardMaterial3D


func _ready() -> void:
	interactable.action_text = action_text
	if hold:
		hold.completed.connect(_on_hold_completed)
		hold.progress_changed.connect(_on_hold_progress)
	else:
		interactable.interacted.connect(_on_used.unbind(1))
	if symbol_mesh:
		var text := symbol_mesh.mesh.duplicate() as TextMesh
		text.text = String(symbol)
		symbol_mesh.mesh = text
		_symbol_glow = _glow_copy(symbol_mesh)
	if status_light:
		_band = _glow_copy(status_light)
	_show()


func is_lit() -> bool:
	return _lit


## Lit: its prompt goes off at once (pressing a lit router does nothing).
func light_up() -> void:
	_lit = true
	interactable.enabled = false
	_show()


## Dark again (a wrong press elsewhere): its prompt comes back.
func go_dark() -> void:
	_lit = false
	interactable.enabled = true
	_show()


## On or off for the prompt and the key.
func set_usable(on: bool) -> void:
	interactable.enabled = on


func _on_used() -> void:
	pressed.emit(self)


## The plug is in: CONNECTED shows on the panel first, then the sequence hears it. The key is
## off meanwhile, so a second hold cannot start; the sequence's answer (light up or go dark)
## turns it back on as it should be.
func _on_hold_completed() -> void:
	if panel == null or panel.complete_time <= 0.0:
		_on_used()
		return
	hold.enabled = false
	await get_tree().create_timer(panel.complete_time).timeout
	_on_used()
	if not _lit:
		_show()


## The fill while the key is held: white toward amber, drains back on a cancel.
func _on_hold_progress(ratio: float) -> void:
	if not _lit:
		_show_ratio(ratio)


func _show() -> void:
	if hold:
		hold.enabled = not _lit
	_show_ratio(1.0 if _lit else 0.0)


func _show_ratio(ratio: float) -> void:
	var color := dark_color.lerp(lit_color, ratio)
	_tint(_symbol_glow, color, symbol_energy)
	_tint(_band, color, status_energy)
	if floor_light:
		floor_light.light_color = color
		floor_light.light_energy = lerpf(dark_light_energy, lit_light_energy, ratio)
		floor_light.omni_range = light_range


## A glowing copy of the mesh's material, set as its override (the shared one stays as is).
static func _glow_copy(mesh: MeshInstance3D) -> StandardMaterial3D:
	var base := mesh.get_active_material(0) as StandardMaterial3D
	var glow := base.duplicate() as StandardMaterial3D if base else StandardMaterial3D.new()
	glow.emission_enabled = true
	mesh.material_override = glow
	return glow


static func _tint(glow: StandardMaterial3D, color: Color, energy: float) -> void:
	if glow == null:
		return
	glow.albedo_color = color
	glow.emission = color
	glow.emission_energy_multiplier = energy
