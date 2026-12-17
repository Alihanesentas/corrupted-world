class_name Tutorial
extends Resource
## The Guide's tutorial (6.3, x 17 Dec 2026): a greeting, steps that finish when the player
## does the thing, and a closing line that hands over the first goal. Kept as data so the
## dialogue system (6.1) can take the lines over later.

## Shown first, before the steps (keys can be named with {action}).
@export_multiline var greeting: String = ""
@export var steps: Array[TutorialStep] = []
## Shown after the last step.
@export_multiline var outro: String = ""
