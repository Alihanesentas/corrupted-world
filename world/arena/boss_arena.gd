class_name BossArena
extends Node3D
## The Virus fight in the Core arena, start to finish (9.4, decisions 6-8). The player walking in
## past the entry starts the fight: the gate rises and the antivirus terminal arms. If the player
## dies, the gate sinks, the boss goes home with full HP and waits again (no scene reload, the
## player respawns at the checkpoint outside). When the boss dies: about 3 real seconds of slow
## motion while it breaks into glyph chunks and the Core heart calms, then Events.boss_defeated
## (GameState → Victory). Holds references only; every reaction is a signal.

## The fight started (gate shut).
signal fight_started
## The fight reset after the player died.
signal fight_reset
## The finale began (boss dead, slow motion on).
signal finale_started
## The finale ended; Events.boss_defeated went out.
signal finale_finished

enum Phase { WAITING, FIGHT, FINALE, DONE }

@export var boss: VirusBoss
@export var gate: ArenaGate
## Area inside the arena, past the entry: the player's body entering it starts the fight.
@export var trigger: Area3D
@export var terminal: AntivirusTerminal
## The Core landmark that calms when the boss dies. Empty: no change.
@export var heart: CoreHeart

@export_group("Finale")
## Game speed during the finale (GameTime). 1 = no slow motion.
@export_range(0.05, 1.0, 0.05) var finale_time_scale: float = 0.25
## Real seconds from the killing blow to Events.boss_defeated.
@export_range(0.5, 10.0, 0.1) var finale_seconds: float = 3.0
@export var shatter_pieces: int = 70
@export var shatter_colour: Color = Color(1.0, 0.25, 0.75)
## Size of the body that breaks apart, in metres (the 4.5 m quadshell).
@export var shatter_size: Vector3 = Vector3(2.4, 4.4, 2.4)

var phase: Phase = Phase.WAITING


func _ready() -> void:
	trigger.body_entered.connect(_on_trigger_body_entered)
	Events.player_died.connect(_on_player_died)
	if not boss.is_node_ready():
		await boss.ready
	boss.defeated.connect(_on_boss_defeated)


## Starts the fight from code (the trigger calls it too). false = not now.
func start_fight() -> bool:
	if phase != Phase.WAITING or boss.health.is_dead():
		return false
	phase = Phase.FIGHT
	gate.close()
	terminal.arm()
	boss.start_fight()
	fight_started.emit()
	return true


## The player died mid-fight: everything goes back to how it was before they walked in.
func reset_fight() -> void:
	if phase != Phase.FIGHT:
		return
	phase = Phase.WAITING
	boss.reset_fight()
	terminal.disarm()
	gate.open()
	fight_reset.emit()


func _on_trigger_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"player"):
		start_fight()


func _on_player_died() -> void:
	reset_fight()


func _on_boss_defeated() -> void:
	if phase == Phase.FINALE or phase == Phase.DONE:
		return
	phase = Phase.FINALE
	terminal.disarm()
	GameTime.request(finale_time_scale, finale_seconds)
	_shatter_boss()
	if heart:
		heart.restore()
	finale_started.emit()
	# Real seconds: the slow motion must not stretch the wait.
	await get_tree().create_timer(finale_seconds, false, false, true).timeout
	phase = Phase.DONE
	gate.open()
	finale_finished.emit()
	Events.boss_defeated.emit()


func _shatter_boss() -> void:
	var shatter := GlyphShatter.new()
	shatter.blood_share = 0.0
	shatter.piece_size = Vector2(0.18, 0.55)
	shatter.speed = 5.0
	shatter.lift = 6.0
	shatter.pool_radius = 0.0  # no blood pool: the Virus is data, not flesh
	shatter.pool_grow = 0.1
	shatter.pool_time = 0.0
	var centre := boss.global_position + Vector3.UP * shatter_size.y * 0.5
	var away := boss.global_position - boss.target().global_position if boss.target() else Vector3.FORWARD
	shatter.setup(centre, shatter_size, away, shatter_pieces, shatter_colour)
	# setup() takes world space: the level root, like a takedown shatter.
	var level := get_tree().current_scene
	(level if level else get_tree().root).add_child(shatter)
	boss.model.visible = false
	boss.collision_layer = 0
