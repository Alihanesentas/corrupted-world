class_name TutorialRunner
extends Node
## Plays a Tutorial (6.3): the greeting for a moment, then one step at a time; a step
## finishes when the player presses one of its done_actions (the press is only watched,
## never eaten, so the player really jumps, dodges, swings). A short "OK" pause, the next
## step, and after the last one the outro. stop() ends it early (the player walked away).
## The Guide's panel shows what this sends; it knows nothing about the panel.

## Started; the greeting is up.
signal started(greeting: String)
## A step is showing. index counts from 0.
signal step_shown(index: int, count: int, text: String)
## The player did the step.
signal step_done(index: int)
## The closing line is up.
signal outro_shown(text: String)
## Over. completed = every step was done (false: stopped early).
signal finished(completed: bool)

enum Phase { OFF, GREETING, STEP, STEP_DONE, OUTRO }

## Seconds the greeting stays before the first step.
@export var greeting_seconds: float = 2.5
## Seconds the "OK" stays after a step is done.
@export var done_seconds: float = 0.8
## Seconds the outro stays.
@export var outro_seconds: float = 4.0

var tutorial: Tutorial
var phase: Phase = Phase.OFF
var step_index: int = -1

var _timer: float = 0.0


func _ready() -> void:
	set_process(false)
	set_process_input(false)


func is_running() -> bool:
	return phase != Phase.OFF


## Starts from the first step (again, if it ran before).
func start(with: Tutorial) -> void:
	tutorial = with
	step_index = -1
	set_process(true)
	set_process_input(true)
	if tutorial.greeting != "":
		_enter(Phase.GREETING, greeting_seconds)
		started.emit(TutorialStep.fill_keys(tutorial.greeting))
	else:
		started.emit("")
		_next_step()


## Ends early; finished(false). Does nothing when not running.
func stop() -> void:
	if phase == Phase.OFF:
		return
	_end(false)


func _input(event: InputEvent) -> void:
	if phase != Phase.STEP or event.is_echo():
		return
	for action in tutorial.steps[step_index].done_actions:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			_enter(Phase.STEP_DONE, done_seconds)
			step_done.emit(step_index)
			return


func _process(delta: float) -> void:
	if phase == Phase.STEP or phase == Phase.OFF:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	match phase:
		Phase.GREETING, Phase.STEP_DONE:
			_next_step()
		Phase.OUTRO:
			_end(true)


func _next_step() -> void:
	step_index += 1
	if step_index >= tutorial.steps.size():
		if tutorial.outro == "":
			_end(true)
			return
		_enter(Phase.OUTRO, outro_seconds)
		outro_shown.emit(TutorialStep.fill_keys(tutorial.outro))
		return
	_enter(Phase.STEP, 0.0)
	step_shown.emit(step_index, tutorial.steps.size(), tutorial.steps[step_index].display_text())


func _enter(next: Phase, seconds: float) -> void:
	phase = next
	_timer = seconds


func _end(completed: bool) -> void:
	phase = Phase.OFF
	set_process(false)
	set_process_input(false)
	finished.emit(completed)
