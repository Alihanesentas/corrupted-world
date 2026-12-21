## One document at a time, then a single key and an independently rewarded exit.
extends Node3D

const Document := preload("res://world/regions/recycle_bin/waste_document.gd")
const Bin := preload("res://world/regions/recycle_bin/disposal_bin.gd")
const Keeper := preload("res://world/regions/recycle_bin/archive_keeper.gd")
const Badge := preload("res://world/regions/recycle_bin/document_badge.gd")
const Progress := preload("res://world/regions/recycle_bin/recycle_progress.gd")
const Enemies := preload("res://world/regions/recycle_bin/recycle_enemies.gd")

@export var key_xp: int = 30
@onready var documents: Array[Document] = [$DeletedFile1, $DeletedFile2, $DeletedFile3]
@onready var bin: Bin = $DisposalBin
@onready var keeper: Keeper = $ArchiveKeeper
@onready var badge: Badge = $CarryHud/Badge
@onready var lock: ShardLock = $CorridorExitDoor/Lock
@onready var signature: SignatureReward = $SignatureReward
@onready var reward: StatReward = $StatReward

var progress := Progress.new()
var _enemies := Enemies.new()
var started: bool = false
var carried: Document
var delivered: int = 0
var _carrier: Node3D
var _discarding: bool = false


func _ready() -> void:
	set_physics_process(false)
	for document in documents:
		document.reach.interacted.connect(_pick_up.bind(document))
	keeper.briefed.connect(_begin)
	keeper.key_given.connect(_receive_key)
	bin.reach.interacted.connect(_discard)
	bin.discarded.connect(_delivered)
	Events.player_died.connect(_return_document)
	Events.save_committed.connect(progress.record_snapshot.unbind(1))
	signature.signature_acquired.connect(_exit_opened)
	progress.load_selected()
	# The sibling swarm and its members initialize after Interactions.
	if progress.milestone == Progress.Milestone.NONE:
		var group: Node3D = $"../Enemies"
		group.ready.connect(_enemies.hold.bind(group), CONNECT_ONE_SHOT)
	_restore_rewards()


func _exit_tree() -> void:
	# Game saves on exit before World leaves the tree, without sending save_committed.
	progress.record_snapshot()


func _restore_rewards() -> void:
	if progress.milestone == Progress.Milestone.NONE:
		return
	_enemies.release()
	started = true
	delivered = documents.size()
	for document in documents:
		document.hide()
		document.reach.enabled = false
	bin.show_count(delivered)
	keeper.set_count(delivered, true)
	lock.add_shard()
	if progress.milestone == Progress.Milestone.EXIT:
		# Integrity is already in the saved stats. Replay just the two linked barriers.
		signature.signature_acquired.disconnect(reward.grant)
		lock.interactable.enabled = false
		lock.barrier.open.call_deferred()


func _begin() -> void:
	started = true
	_enemies.reveal()
	_refresh()


func _refresh() -> void:
	for document in documents:
		document.reach.enabled = started and document.visible and carried == null
	bin.reach.enabled = carried != null and not _discarding
	bin.show_count(delivered)
	keeper.set_count(delivered, lock.is_unlocked())


func _pick_up(actor: Node3D, document: Document) -> void:
	if not started or carried or not document.visible:
		return
	carried = document
	_carrier = actor
	document.hide()
	_enemies.release(actor)
	badge.show_document(Document.TITLES[document.kind], document.kind)
	set_physics_process(true)
	_refresh()


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_carrier):
		_return_document()
		return
	var local := to_local(_carrier.global_position)
	if absf(local.x) > 10.0 or absf(local.z) > 10.0:
		_return_document()


func _return_document() -> void:
	if not carried:
		return
	if _discarding:
		bin.cancel()
	carried.show()
	_clear_hands()


func _discard(actor: Node3D) -> void:
	if not carried or _discarding or actor != _carrier:
		return
	_discarding = true
	badge.hide()
	bin.discard(carried.kind)


func _delivered() -> void:
	delivered += 1
	_clear_hands()


func _clear_hands() -> void:
	set_physics_process(false)
	carried = null
	_carrier = null
	_discarding = false
	badge.hide()
	_refresh()


func _receive_key() -> void:
	if delivered != documents.size() or progress.milestone != Progress.Milestone.NONE:
		return
	progress.milestone = Progress.Milestone.KEY
	lock.add_shard()
	Progression.add_xp(key_xp)
	badge.show_key(key_xp)


func _exit_opened() -> void:
	progress.milestone = Progress.Milestone.EXIT
