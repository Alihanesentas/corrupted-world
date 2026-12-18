class_name DialogueLine
extends Resource
## One line of a conversation (6.1): who says it and what they say.

## Shown in the panel header as NAME.exe. Empty = the Dialogue's speaker.
@export var speaker: String = ""
@export_multiline var text: String = ""
