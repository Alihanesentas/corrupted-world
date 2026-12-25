class_name SaveController
extends Node
## Ties the game scene to the git-like save (x 19 Dec 2026, decisions all a). It commits a
## snapshot at every checkpoint ("checkpoint: <id>") and every merged repair ("merge: repair
## <region>"), commits and pushes when the scene ends (quit, menu, restart), and restores the
## checked-out commit when the scene starts from Continue or the Saves screen.
##
## A snapshot: repaired regions, level, XP, unspent points and stats, the learned chapters,
## the clue cards, the experts' progress, the system events already run, the last
## checkpoint and the lives left. Enemies and the boss are left out, so they start fresh.

## SystemEvents, to keep finished events from coming back. Empty: none.
@export var system_events: Node
## Frames to wait before restoring, so every node of the scene has run _ready.
@export var restore_delay_frames: int = 3

## Set while a snapshot is being put back, so its repairs do not make commits of their own.
var restoring: bool = false


func _ready() -> void:
	Events.checkpoint_reached.connect(_on_checkpoint_reached)
	Events.region_repaired.connect(_on_region_repaired)
	if SaveRepo.restore_hash != "":
		var c := SaveRepo.find(SaveRepo.restore_hash)
		SaveRepo.restore_hash = ""
		if not c.is_empty():
			for i in restore_delay_frames:
				await get_tree().process_frame
			apply(c.state)
			Events.save_committed.emit("git checkout %s: %s" % [c.hash, c.message])


func _exit_tree() -> void:
	# A checkout on its way (Saves screen) keeps HEAD where the player put it.
	if SaveRepo.restore_hash == "":
		SaveRepo.commit("save: leave the game", capture())
	SaveRepo.push()


## Commits the current state with `message` and tells the HUD.
func save(message: String) -> Dictionary:
	var c := SaveRepo.commit(message, capture())
	Events.save_committed.emit(SaveRepo.describe(c))
	return c


func capture() -> Dictionary:
	var experts := {}
	for e in get_tree().get_nodes_in_group(&"expert"):
		experts[String(e.get(&"region_id"))] = {"done": bool(e.get(&"is_done")),
			"phase": int(e.get(&"phase"))}
	var checkpoint := {}
	if GameState.has_respawn_point:
		var t: Transform3D = GameState.respawn_transform
		checkpoint = {"id": String(GameState.checkpoint_id), "origin": [t.origin.x, t.origin.y,
			t.origin.z], "yaw": t.basis.get_euler().y}
	return {
		"regions": Array(RegionState.repaired_regions()).map(func(r: StringName) -> String:
			return String(r)),
		"level": Progression.level, "xp": Progression.xp,
		"unspent": Progression.unspent_points,
		"stats": [Progression.stats.integrity, Progression.stats.power, Progression.stats.clock],
		"learned": LearnedLog.to_dict(),
		"clues": Array(ClueBook.ids()),
		"perks": Array(PerkBook.ids()),
		"experts": experts,
		"events": (Array(system_events.get(&"started")) if system_events else []).map(
			func(r: StringName) -> String: return String(r)),
		"checkpoint": checkpoint,
		"lives": GameState.lives,
	}


## Puts a snapshot back: events first (so repairs do not start them again), then experts,
## cards and chapters, the repairs, the progression (after the repairs, which pay XP) and the
## checkpoint, where the player is moved.
func apply(state: Dictionary) -> void:
	restoring = true
	if system_events:
		var started: Array[StringName] = []
		for r: Variant in state.get("events", []):
			started.append(StringName(str(r)))
		system_events.set(&"started", started)
	ClueBook.restore(state.get("clues", []))
	PerkBook.restore(state.get("perks", []))
	LearnedLog.from_dict(state.get("learned", {}))
	var experts: Dictionary = state.get("experts", {})
	for e in get_tree().get_nodes_in_group(&"expert"):
		var saved: Dictionary = experts.get(String(e.get(&"region_id")), {})
		if not saved.is_empty() and e.has_method(&"restore"):
			e.call(&"restore", bool(saved.get("done", false)), int(saved.get("phase", 0)))
	for r: Variant in state.get("regions", []):
		var terminal := _terminal(StringName(str(r)))
		if terminal:
			terminal.repair()
		elif not RegionState.is_repaired(StringName(str(r))):
			Events.region_repaired.emit(StringName(str(r)))
	_apply_progression(state)
	_apply_checkpoint(state.get("checkpoint", {}))
	# Saves without the key are older; a save made on the game over screen comes back with one.
	GameState.set_lives(maxi(int(state.get("lives", GameState.MAX_LIVES)), 1))
	restoring = false


func _apply_progression(state: Dictionary) -> void:
	Progression.level = int(state.get("level", 1))
	Progression.xp = int(state.get("xp", 0))
	Progression.unspent_points = int(state.get("unspent", 0))
	var stats: Array = state.get("stats", [])
	if stats.size() == 3:
		Progression.stats.integrity = int(stats[0])
		Progression.stats.power = int(stats[1])
		Progression.stats.clock = int(stats[2])
		Progression.stats.emit_changed()
	Events.xp_changed.emit(Progression.xp, Progression.xp_to_next(), Progression.level)


func _apply_checkpoint(cp: Dictionary) -> void:
	if cp.is_empty():
		return
	var o: Array = cp.get("origin", [0, 0, 0])
	var spawn := Transform3D(Basis(Vector3.UP, float(cp.get("yaw", 0.0))),
		Vector3(float(o[0]), float(o[1]), float(o[2])))
	GameState.checkpoint_id = StringName(String(cp.get("id", "")))
	GameState.respawn_transform = spawn
	GameState.has_respawn_point = true
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player:
		player.global_transform = spawn


func _on_checkpoint_reached(id: StringName, _spawn: Transform3D) -> void:
	if not restoring:
		save.call_deferred("checkpoint: %s" % id)


func _on_region_repaired(region_id: StringName) -> void:
	if not restoring:
		save.call_deferred("merge: repair %s" % region_id)


func _terminal(region: StringName) -> RepairTerminal:
	var stack: Array[Node] = [get_tree().current_scene if get_tree().current_scene
		else get_tree().root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is RepairTerminal and (node as RepairTerminal).region_id == region:
			return node
		stack.append_array(node.get_children())
	return null
