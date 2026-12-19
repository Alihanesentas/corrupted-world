class_name QuestShard
extends Area3D
## One data shard of an expert's task (x 19 Dec 2026, decisions 1a, 2a): a glowing glyph that
## floats over a BugSpawn marker while a Bug guards it. Walking into it picks it up: the
## ShardQuest counts it and the HUD shows its log line, a piece of what the expert knows.

signal collected(shard: QuestShard)

## The log fragment shown when it is picked up.
@export var line: String = ""
@export var glyph: String = "<#>"
@export var color: Color = Color(0.45, 1.0, 0.6)
@export var radius: float = 1.3

var _label: Label3D
var _time: float = 0.0


func _ready() -> void:
	collision_layer = 128
	collision_mask = 2
	monitorable = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	add_child(shape)
	_label = Label3D.new()
	_label.text = glyph
	_label.modulate = color
	_label.font_size = 64
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = false
	_label.position.y = 1.0
	add_child(_label)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	_label.position.y = 1.0 + sin(_time * 2.5) * 0.15


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	collect()


## Picks it up (also from tests): the quest counts it and it disappears.
func collect() -> void:
	if is_queued_for_deletion():
		return
	collected.emit(self)
	queue_free()
