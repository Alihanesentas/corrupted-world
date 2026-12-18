class_name SystemEvent
extends Resource
## One system event (12.16, docs/learning-design.md §4): what the virus breaks in a region
## the player already repaired, the shell task that fixes it, the Bugs that come back and
## the reward. SystemEvents starts it; an EventConsole on the region's terminal runs it.

## The region it happens in ("memory", "network", "storage").
@export var region_id: StringName = &"memory"
## Shown on the alert above the terminal and in the goal: "MEMORY LEAK".
@export var title: String = "MEMORY LEAK"
## The shell task; `commit` with every goal met ends the event.
@export var scenario: TerminalScenario
## Bugs that come back near the terminal, from the region's BugSpawn markers.
@export_range(0, 4) var bug_count: int = 2
@export var xp_reward: int = 40
