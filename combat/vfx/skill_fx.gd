class_name SkillFx
extends Node
## Makes every skill land big (x, 18 Dec 2026: "skills must look great and feel good in a
## fight"). The skills themselves (progression/skills/, y) are not touched: this node only
## listens. When the player's PlayerSkills fires a skill (skill_used) it plays that skill's
## sound, camera shake and screen effect; when a skill's hitbox lands (Events.hit_landed,
## the hitbox sits under a SkillEffect) it adds that skill's hit effect. What each skill
## gets, by id:
## - cache_dash: speed-line trail behind the body, chunk spray at the start, shake.
## - ping: two sonar rings one after the other; every enemy it finds gets a "!" tag.
## - defrag_sweep: a big gold floor wave, heavier hitstop and shake, chunks off each hit.
## - firewall: a green ring and a green screen flash, a short slow motion.
## - kill_nine: a red screen flash, slow motion, a big red spray and shake on the target.
## Skills with an unknown id get nothing extra (the normal hit effects still play).
## Lives in game.tscn next to CombatChaos.

const SHOCKWAVE := preload("res://combat/vfx/shockwave.tscn")

@export var camera_rig: CameraRig

@export_group("Cache Dash")
@export var dash_color: Color = Color(0.45, 0.95, 1.0)
## Seconds the trail is drawn (the dash itself is 0.3).
@export var dash_trail_time: float = 0.32
@export var dash_shake: float = 0.3
@export var dash_hit_strength: float = 1.2

@export_group("Ping")
@export var ping_color: Color = Color(0.3, 0.85, 1.0, 0.9)
@export var ping_radius: float = 6.0
## Rings sent out, and real seconds between them.
@export var ping_rings: int = 2
@export var ping_ring_gap: float = 0.14
@export var ping_tag: String = "!"
@export var ping_tag_time: float = 0.9

@export_group("Defrag Sweep")
@export var sweep_color: Color = Color(1.0, 0.8, 0.35)
@export var sweep_radius: float = 3.6
@export var sweep_shake: float = 0.45
## Extra hitstop on each sweep hit, real seconds (on top of the hit's own).
@export var sweep_hit_stop: float = 0.1
@export var sweep_hit_strength: float = 1.6

@export_group("Big skills (Firewall, Kill -9)")
@export var firewall_color: Color = Color(0.35, 1.0, 0.55, 0.35)
@export var kill_color: Color = Color(1.0, 0.15, 0.2, 0.4)
@export var flash_time: float = 0.25
## Slow motion when a big skill fires: game speed and real seconds.
@export_range(0.05, 1.0) var slow_scale: float = 0.3
@export var slow_time: float = 0.25
@export var big_shake: float = 0.5
@export var kill_hit_strength: float = 3.0

var _skills: PlayerSkills


func _ready() -> void:
	Events.hit_landed.connect(_on_hit_landed)
	get_tree().node_added.connect(_on_node_added)
	_find_skills.call_deferred()


## Fires the effects of `skill` as if the player had just used it (also for tests).
func play_skill(skill: SkillData) -> void:
	var player := _player()
	if player == null or skill == null:
		return
	var at := player.global_position
	match skill.id:
		&"cache_dash":
			_sound(&"skill_dash")
			var trail := GlyphTrail.new()
			trail.setup(player, dash_trail_time, dash_color)
			_level().add_child(trail)
			_burst(at + Vector3.UP, Vector3.ZERO, 0.8, dash_color)
			_shake(dash_shake)
		&"ping":
			_sound(&"skill_ping")
			for i in ping_rings:
				_ring(at, ping_radius * (1.0 - 0.25 * i), ping_color, i * ping_ring_gap)
		&"defrag_sweep":
			_sound(&"skill_sweep")
			_ring(at, sweep_radius, sweep_color, 0.0)
			_ring(at, sweep_radius * 0.6, Color.WHITE, 0.08)
			_burst(at + Vector3.UP * 0.8, Vector3.ZERO, 1.5, sweep_color)
			_shake(sweep_shake)
		&"firewall":
			_sound(&"skill_wall")
			_ring(at, 2.2, Color(firewall_color, 1.0), 0.0)
			_big(firewall_color)
		&"kill_nine":
			_sound(&"skill_kill")
			_big(kill_color)


func _on_hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	var effect := skill_of(hitbox)
	if effect == null or effect.skill == null:
		return
	var body := hurtbox.owner as Node3D
	if body == null or body.is_in_group(&"player"):
		return
	var point := hurtbox.global_position + Vector3.UP * 0.8
	var away := hurtbox.global_position - hitbox.global_position
	var more := 1.5 if killed else 1.0
	match effect.skill.id:
		&"cache_dash":
			_burst(point, away, dash_hit_strength * more, dash_color)
		&"ping":
			var tag := ScreenTag.new()
			tag.setup(body, ping_tag, Color(ping_color, 1.0), ping_tag_time)
			_level().add_child(tag)
		&"defrag_sweep":
			_burst(point, away, sweep_hit_strength * more, sweep_color)
			GameTime.request(GameTime.hit_stop_scale, sweep_hit_stop)
		&"firewall":
			_burst(point, away, 0.7, Color(firewall_color, 1.0))
		&"kill_nine":
			_burst(point, away, kill_hit_strength, Color(kill_color, 1.0))
			_shake(big_shake)


## The SkillEffect a hitbox belongs to, or null for any other hit.
static func skill_of(hitbox: Node) -> SkillEffect:
	var node := hitbox
	while node != null:
		if node is SkillEffect:
			return node
		node = node.get_parent()
	return null


func _find_skills() -> void:
	var player := _player()
	if player:
		_hook(player.get_node_or_null(^"PlayerSkills") as PlayerSkills)


## Progression adds PlayerSkills to the player a frame late; catch it when it comes.
func _on_node_added(node: Node) -> void:
	if node is PlayerSkills:
		_hook(node)


func _hook(skills: PlayerSkills) -> void:
	if skills == null or skills == _skills:
		return
	_skills = skills
	skills.skill_used.connect(play_skill)


func _big(color: Color) -> void:
	SkillFlash.play(self, color, flash_time)
	GameTime.request(slow_scale, slow_time)
	_shake(big_shake)


func _ring(at: Vector3, radius: float, color: Color, delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay, true, false, true).timeout
	var ring := SHOCKWAVE.instantiate() as Shockwave
	ring.radius = radius
	ring.color = color
	ring.position = at + Vector3.UP * 0.1
	_level().add_child(ring)


func _burst(point: Vector3, toward: Vector3, strength: float, color: Color) -> void:
	var burst := GlyphBurst.new()
	burst.setup(point, toward, strength, color)
	_level().add_child(burst)


func _shake(amount: float) -> void:
	if camera_rig:
		camera_rig.add_trauma(amount)


## The player's own sound: 2D, full volume wherever the camera is.
func _sound(sound: StringName) -> void:
	Sfx.play(sound)


func _player() -> Node3D:
	if _skills and is_instance_valid(_skills) and _skills.player:
		return _skills.player
	return get_tree().get_first_node_in_group(&"player") as Node3D


func _level() -> Node:
	var scene := get_tree().current_scene
	return scene if scene else get_tree().root
