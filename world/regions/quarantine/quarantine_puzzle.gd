## One file at a time. Only completed, correctly routed deliveries affect the existing lock.
extends Node3D

const File := preload("res://world/regions/quarantine/suspicious_file.gd")
const Station := preload("res://world/regions/quarantine/quarantine_station.gd")
const Scanner := preload("res://world/regions/quarantine/scan_platform.gd")
const Cells := preload("res://world/regions/quarantine/quarantine_worms.gd")
const Display := preload("res://world/regions/quarantine/quarantine_hud.gd")
const Progress := preload("res://world/regions/quarantine/quarantine_progress.gd")
const Art := preload("res://world/regions/quarantine/quarantine_art.gd")

@export var restore_xp: int = 30
@export var purge_xp: int = 10
@onready var files: Array[File] = [
	$Interactions/File1, $Interactions/File2, $Interactions/File3, $Interactions/File4, $Interactions/File5
]
@onready var scanner: Scanner = $Interactions/Scanner
@onready var rack: Station = $Interactions/RestoreRack
@onready var bin: Station = $Interactions/DeleteBin
@onready var lock: ShardLock = $Interactions/ShortcutDoor/Lock
@onready var cells: Cells = $Enemies
@onready var hud: Display = $CarryHud
var progress := Progress.new()
var carried: File
var deleted: int = 0
var _carrier: Node3D
var _pending: Station


func _ready() -> void:
	set_physics_process(false)
	var order: Array[int] = [0, 1, 2, 3, 4]
	order.shuffle()
	for i in 2:
		files[order[i]].infected = true
	for file in files:
		file.reach.interacted.connect(_take.bind(file))
	for station: Station in [rack, bin]:
		station.reach.interacted.connect(_submit.bind(station))
		station.finished.connect(_delivered)
	scanner.progress.connect(hud.scanning)
	lock.unlocked.connect(_open)
	Events.player_died.connect(_return_file)
	Events.save_committed.connect(progress.record_snapshot.unbind(1))
	progress.load_selected()
	if progress.flags & Progress.RESTORED:
		_restore_completed()
	_refresh()


func _exit_tree() -> void:
	# SaveController commits before World exits and emits no notification on quit.
	progress.record_snapshot()


func _restore_completed() -> void:
	if progress.flags & Progress.PURGED:
		deleted = 2
	for file in files:
		if not file.infected or deleted == 2:
			file.delivered = true
			file.hide()
	for i in lock.required_shards:
		lock.add_shard()
	rack.show_count(lock.collected)
	cells.restore_empty(lock.collected + deleted)


func _open() -> void:
	lock.interactable.enabled = false
	lock.barrier.open()


func _refresh() -> void:
	for file in files:
		file.reach.enabled = not file.delivered and carried == null
	rack.reach.enabled = carried != null and _pending == null
	bin.reach.enabled = rack.reach.enabled


func _take(actor: Node3D, file: File) -> void:
	if carried or file.delivered or (actor is Player and actor.health.is_dead()):
		return
	carried = file
	_carrier = actor
	file.hide()
	if not file.picked_once:
		file.picked_once = true
		if cells.breach(actor):
			hud.alert()
	hud.carry(File.TITLES[file.kind], file.scanned, file.infected)
	set_physics_process(true)
	_refresh()


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_carrier):
		_return_file()
		return
	var local := to_local(_carrier.global_position)
	if absf(local.x) > 8.0 or absf(local.z) > 8.0 or local.y < -1.0:
		_return_file()
		return
	if not carried.scanned and scanner.advance(_carrier.global_position, delta):
		carried.scanned = true
		hud.carry(File.TITLES[carried.kind], true, carried.infected)
		if carried.infected:
			hud.say("INFECTED", Art.RED)
			Sfx.play(&"ui/gen/error")
		else:
			hud.say("CLEAN", Art.MINT)
			Sfx.play(&"ui/gen/ok")


func _return_file() -> void:
	hud.clear()
	if not carried:
		return
	if _pending:
		_pending.cancel()
	carried.show()
	_clear()


func _clear() -> void:
	set_physics_process(false)
	scanner.cancel()
	carried = null
	_carrier = null
	_pending = null
	hud.badge.hide()
	_refresh()


func _submit(actor: Node3D, station: Station) -> void:
	if not carried or _pending or actor != _carrier:
		return
	if not carried.scanned:
		hud.say("SCAN REQUIRED", Art.GOLD)
	elif station.deletes != carried.infected:
		hud.say("INFECTED — DELETE REQUIRED" if carried.infected else "CLEAN — RESTORE REQUIRED", Art.GOLD)
	else:
		_pending = station
		_refresh()
		station.accept(carried.kind, lock.collected)
		return
	Sfx.play(&"ui/gen/error")


func _delivered() -> void:
	if not _pending or not carried:
		return
	carried.delivered = true
	if _pending.deletes:
		deleted += 1
		Sfx.play(&"ui/gen/close")
		if deleted == 2 and progress.claim(Progress.PURGED):
			Progression.add_xp(purge_xp)
			hud.say("PURGED   +%d XP" % purge_xp, Art.MINT)
		else:
			hud.say("DELETED   %d/2" % deleted, Art.GOLD)
	else:
		lock.add_shard()
		rack.show_count(lock.collected)
		Sfx.play(&"ui/gen/ok")
		if lock.is_unlocked() and progress.claim(Progress.RESTORED):
			Progression.add_xp(restore_xp)
			hud.say("RESTORED   3/3   +%d XP" % restore_xp, Art.MINT)
		else:
			hud.say("RESTORED   %d/3" % lock.collected, Art.MINT)
	_clear()
