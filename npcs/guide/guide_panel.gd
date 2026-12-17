class_name GuidePanel
extends CanvasLayer
## The Guide's own terminal box at the bottom of the screen (6.3, x's decision 5): shows
## what a TutorialRunner sends. Hidden when no tutorial runs. When the dialogue system (6.1)
## comes, its panel can take this one's place; the runner and the data stay.

@export var runner: TutorialRunner
## Header text; the step counter follows it.
@export var title: String = "GUIDE.exe"
## Added after a step's text once the player did it.
@export var done_mark: String = "  [ OK ]"

@onready var _box: Control = %Box
@onready var _header: Label = %Header
@onready var _body: Label = %Body

var _step_text: String = ""


func _ready() -> void:
	_box.visible = false
	if runner:
		runner.started.connect(_on_started)
		runner.step_shown.connect(_on_step_shown)
		runner.step_done.connect(_on_step_done)
		runner.outro_shown.connect(_on_outro_shown)
		runner.finished.connect(_on_finished)


## The text on screen now (header + body), for tests.
func shown_text() -> String:
	return _header.text + "\n" + _body.text if _box.visible else ""


func _on_started(greeting: String) -> void:
	_box.visible = true
	_header.text = title
	_body.text = "> " + greeting


func _on_step_shown(index: int, count: int, text: String) -> void:
	_box.visible = true
	_header.text = "%s  [%d/%d]" % [title, index + 1, count]
	_step_text = "> " + text
	_body.text = _step_text


func _on_step_done(_index: int) -> void:
	_body.text = _step_text + done_mark


func _on_outro_shown(text: String) -> void:
	_header.text = title
	_body.text = "> " + text


func _on_finished(_completed: bool) -> void:
	_box.visible = false
