class_name PlayerState
extends State
## Base for the player's states: gives them `player` typed as Player.

var player: Player:
	get:
		return actor as Player
