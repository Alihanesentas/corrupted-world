class_name MusicMix
extends Resource
## The music's rules (10.2): from the game's situation to how loud each layer should be
## (0-1). No nodes, no time: MusicDirector feeds it the situation and fades toward the
## answer. Heat is the fight's intensity (0 calm, 1 all-out), built by hits.

## Layer names, in the order of the stems in the synchronized stream. swell = the
## crescendo riser, puzzle = calm bells for puzzles and talks (x, 17 Dec 2026).
const LAYERS: Array[StringName] = [&"pad", &"perc", &"kick", &"bass", &"lead", &"danger", &"swell", &"puzzle"]
## The fight layers a puzzle or a talk pushes down.
const FIGHT_LAYERS: Array[StringName] = [&"pad", &"perc", &"kick", &"bass", &"lead", &"swell"]

## Hats keep ticking quietly while exploring.
@export_range(0.0, 1.0) var explore_perc: float = 0.3
## Heat range over which each layer fades in (x = silent below, y = full above).
@export var perc_heat: Vector2 = Vector2(0.02, 0.15)
@export var kick_heat: Vector2 = Vector2(0.1, 0.3)
@export var bass_heat: Vector2 = Vector2(0.3, 0.55)
@export var lead_heat: Vector2 = Vector2(0.6, 0.85)
## How far the pad steps back at full heat, so the beat takes over.
@export_range(0.0, 1.0) var pad_duck: float = 0.4
## Pad share left while the danger layer plays.
@export_range(0.0, 1.0) var danger_pad: float = 0.5
## Crescendo: the game layers play this loud when calm and swell to full at heat 1.
@export_range(0.0, 1.0) var calm_gain: float = 0.7
## Share of the fight layers left under the puzzle / talk music.
@export_range(0.0, 1.0) var puzzle_duck: float = 0.12
## Everything is scaled by this while the player lies dead.
@export_range(0.0, 1.0) var dead_volume: float = 0.15
## Everything is scaled by this while paused (the low-pass muffles it too).
@export_range(0.0, 1.0) var pause_volume: float = 0.4


## Layer -> volume (0-1) for the game loop, plus &"menu" for the menu loop. `swell` (0-1)
## is how hard the riser builds (heat climbing fast); `puzzle` = a puzzle or a talk with
## nobody fighting the player.
func targets(phase: int, heat: float, low_health: bool, dead: bool, swell: float = 0.0,
		puzzle: bool = false) -> Dictionary:
	var v := {&"menu": 0.0}
	for layer in LAYERS:
		v[layer] = 0.0
	match phase:
		GameState.Phase.MENU, GameState.Phase.INTRO:
			v[&"menu"] = 1.0
			return v
		GameState.Phase.GAME_OVER:
			v[&"pad"] = 0.4
			return v
		GameState.Phase.VICTORY:
			v[&"pad"] = 1.0
			v[&"lead"] = 0.7
			v[&"perc"] = 0.4
			return v
	v[&"pad"] = 1.0 - pad_duck * heat
	v[&"perc"] = maxf(explore_perc, _ramp(heat, perc_heat))
	v[&"kick"] = _ramp(heat, kick_heat)
	v[&"bass"] = _ramp(heat, bass_heat)
	v[&"lead"] = _ramp(heat, lead_heat)
	v[&"swell"] = clampf(swell, 0.0, 1.0)
	var gain := lerpf(calm_gain, 1.0, heat)
	for layer in FIGHT_LAYERS:
		v[layer] *= gain
	if puzzle:
		v[&"puzzle"] = 1.0
		for layer in FIGHT_LAYERS:
			v[layer] *= puzzle_duck
	if low_health and not dead:
		v[&"danger"] = 1.0
		v[&"pad"] *= danger_pad
	var scale := dead_volume if dead else 1.0
	if phase == GameState.Phase.PAUSED:
		scale *= pause_volume
	for layer in LAYERS:
		v[layer] *= scale
	return v


## 0 below band.x, 1 above band.y, smooth in between.
static func _ramp(heat: float, band: Vector2) -> float:
	return smoothstep(band.x, band.y, heat)
