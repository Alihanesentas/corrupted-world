class_name StatReward
extends Node
## Hidden room reward (7.2): when `source` sends `signal_name`, gives `xp` XP and `bonus`
## free permanent points in `stat` through Progression, once. The room's own puzzle
## script does not know about progression; this node is the only link.
## Dead link: RouterSequence.link_restored -> Clock +1, 60 XP.
## Recycle bin: SignatureReward.signature_acquired -> Integrity +1.

## Sent once, after the reward went to Progression.
signal granted

## The node whose signal pays out (RouterSequence, SignatureReward ...).
@export var source: Node
@export var signal_name: StringName
@export var xp: int = 0
@export var stat: StatBlock.Stat = StatBlock.Stat.INTEGRITY
## Free points in `stat` (0 = XP only).
@export var bonus: int = 1

var _granted: bool = false


func _ready() -> void:
	if source == null or not source.has_signal(signal_name):
		push_warning("StatReward %s: no signal %s on source" % [name, signal_name])
		return
	source.connect(signal_name, grant)


func is_granted() -> bool:
	return _granted


## Pays out the reward; does nothing the second time.
func grant() -> void:
	if _granted:
		return
	_granted = true
	Progression.add_xp(xp)
	for i in bonus:
		Progression.add_bonus(stat)
	granted.emit()
