class_name TrojanState
extends State
## Shared typed access to the ambusher.

var trojan: Trojan:
	get:
		return actor as Trojan
