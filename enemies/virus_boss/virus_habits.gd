class_name VirusHabits
extends Node
## What the Virus learns about the player (9.3, x 16 Dec 2026: 1a). Two counters over the
## player's recent habits:
##   - weapon: which weapon each hit on the boss came from (blade, cable, hook, hammer);
##   - dodge: which way each dodge went, seen from the boss (left, right, back, in).
## When one value fills at least `share` of the recent window, it is "learned": the boss
## resists that weapon (VirusHurtbox), picks its counter move (VirusTactics) and aims its
## swings at the learned dodge side. A new habit replaces an old one as the window rolls.
## forget() is the antivirus signature (3a): the boss loses what it learned, once.

## The learned weapon changed (empty: nothing learned).
signal weapon_learned(weapon_id: StringName)
## The learned dodge side changed (empty: nothing learned).
signal dodge_learned(side: StringName)
## Any count changed (debug view, HUD).
signal counts_changed
## The antivirus signature wiped what was learned.
signal forgotten

const SIDES: Array[StringName] = [&"left", &"right", &"back", &"in"]

## The boss's body: dodge sides are measured from it.
@export var boss: Node3D
@export var hurtbox: Hurtbox

@export_group("Weapon")
## Only the last this many hits count (the boss adapts when the player changes weapon).
@export var weapon_window: int = 12
## Hits needed before anything is learned.
@export var min_weapon_hits: int = 6
## Share of the window one weapon needs to be learned.
@export_range(0.3, 1.0, 0.05) var weapon_share: float = 0.6
## Damage taken from the learned weapon is multiplied by this.
@export_range(0.0, 1.0, 0.05) var resistance: float = 0.5

@export_group("Dodge")
@export var dodge_window: int = 6
@export var min_dodges: int = 3
@export_range(0.3, 1.0, 0.05) var dodge_share: float = 0.5
## Metres the boss leads its aim toward the learned dodge side (x 18 Dec 2026, B3a: half
## of the first 2.5 m, so a good dodge still clears the swing).
@export var lead_distance: float = 1.25
## The boss only aims ahead from this phase on; earlier phases swing where the player is,
## so the first minutes teach the moves before they get tricky.
@export var lead_from_phase: int = 3

## The boss's phase, set by VirusBoss on every phase change.
var phase: int = 1

## Recent weapon ids, oldest first.
var weapon_log: Array[StringName] = []
## Recent dodge sides, oldest first.
var dodge_log: Array[StringName] = []
var learned_weapon: StringName = &""
var learned_dodge: StringName = &""


func _ready() -> void:
	if hurtbox != null:
		hurtbox.hit.connect(_on_hit)


## Starts counting the player's dodges (their StateMachine entering Dodge).
func watch_player(player: Node3D) -> void:
	var machine := player.get("state_machine") as StateMachine
	if machine != null and not machine.state_changed.is_connected(_on_player_state):
		machine.state_changed.connect(_on_player_state.bind(player))


func note_weapon(weapon_id: StringName) -> void:
	if weapon_id.is_empty():
		return
	_push(weapon_log, weapon_id, weapon_window)
	var top := _majority(weapon_log, min_weapon_hits, weapon_share)
	if top != learned_weapon and not top.is_empty():
		learned_weapon = top
		weapon_learned.emit(top)
	counts_changed.emit()


func note_dodge(side: StringName) -> void:
	_push(dodge_log, side, dodge_window)
	var top := _majority(dodge_log, min_dodges, dodge_share)
	if top != learned_dodge and not top.is_empty():
		learned_dodge = top
		dodge_learned.emit(top)
	counts_changed.emit()


## Antivirus signature: everything learned is gone (the logs too, so it starts over).
func forget() -> void:
	weapon_log.clear()
	dodge_log.clear()
	learned_weapon = &""
	learned_dodge = &""
	weapon_learned.emit(&"")
	dodge_learned.emit(&"")
	counts_changed.emit()
	forgotten.emit()  # after counts_changed, so the bar's "forgot" line is the last word


## A fresh fight after the player's death: nothing learned. No forgotten signal.
func reset() -> void:
	weapon_log.clear()
	dodge_log.clear()
	learned_weapon = &""
	learned_dodge = &""
	phase = 1
	counts_changed.emit()


func damage_scale(weapon_id: StringName) -> float:
	return resistance if not weapon_id.is_empty() and weapon_id == learned_weapon else 1.0


func count_of(log: Array[StringName], value: StringName) -> int:
	return log.count(value)


## Where to aim instead of `point`: moved toward the side the player usually dodges to,
## only from lead_from_phase on.
func lead_point(point: Vector3) -> Vector3:
	if learned_dodge.is_empty() or boss == null or phase < lead_from_phase:
		return point
	var to_boss := _flat(boss.global_position - point)
	var right := to_boss.cross(Vector3.UP)
	match learned_dodge:
		&"left": return point - right * lead_distance
		&"right": return point + right * lead_distance
		&"back": return point - to_boss * lead_distance
	return point  # "in": dodging into the boss is already where it swings


## Side of a dodge in direction dir made at from, as the player sees it facing the boss.
func side_of(dir: Vector3, from: Vector3) -> StringName:
	var to_boss := _flat(boss.global_position - from)
	var d := _flat(dir)
	var along := d.dot(to_boss)
	if along > 0.5:
		return &"in"
	if along < -0.5:
		return &"back"
	return &"right" if d.dot(to_boss.cross(Vector3.UP)) > 0.0 else &"left"


## Which of the player's weapons the hit came from: the attack that is playing is looked up
## in the chains of the two weapons in the click slots.
static func weapon_of(hitbox: Hitbox) -> StringName:
	var body := hitbox.owner if hitbox != null else null
	var combat := body.get("combat") as PlayerCombat if body != null else null
	if combat == null or combat.current == null:
		return &""
	for slot in 2:
		var weapon := combat.weapon_in(slot)
		if weapon != null and (weapon.chain.has(combat.current) or weapon.links.has(combat.current)):
			return weapon.id
	return &""


func _on_hit(hitbox: Hitbox) -> void:
	note_weapon(weapon_of(hitbox))


func _on_player_state(_from: StringName, to: StringName, player: Node3D) -> void:
	if to != &"Dodge" or boss == null or not boss.get("fight_active"):
		return
	# Dodge.enter has just turned the body to the dodge direction.
	var forward := Vector3(sin(player.rotation.y), 0.0, cos(player.rotation.y))
	note_dodge(side_of(forward, player.global_position))


## The value that fills at least share of log (with at least min_count entries), or empty.
func _majority(log: Array[StringName], min_count: int, share: float) -> StringName:
	if log.size() < min_count:
		return &""
	var best := &""
	var best_count := 0
	for value in log:
		var n := log.count(value)
		if n > best_count:
			best = value
			best_count = n
	return best if float(best_count) / float(log.size()) >= share else &""


static func _push(log: Array[StringName], value: StringName, limit: int) -> void:
	log.append(value)
	while log.size() > limit:
		log.pop_front()


static func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.FORWARD
