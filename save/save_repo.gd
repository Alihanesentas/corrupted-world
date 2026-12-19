class_name SaveRepo
extends RefCounted
## The game's save, kept like a git repository (x 19 Dec 2026, decisions all a): every
## checkpoint and merged repair is a commit with a short hash and a message, `push` writes the
## commits to disk (on quitting or going to the menu), Continue checks out HEAD and the Saves
## screen lists `git log` and can check out an older commit. A commit holds a SaveState
## snapshot; enemies are never in it, so they start fresh.
##
## Static, so it outlives scene changes without an autoload.

const DEFAULT_PATH := "user://save/repo.json"
## Commits kept; the oldest go first.
const MAX_COMMITS := 50

## Tests point this at a scratch file.
static var path: String = DEFAULT_PATH
static var commits: Array[Dictionary] = []
static var head: String = ""
## Commits not written yet ("ahead of origin by n").
static var unpushed: int = 0
## The commit the next game scene should restore (Continue, Saves); "" for a new game.
static var restore_hash: String = ""
static var _loaded: bool = false


## Reads the pushed commits once.
static func load_repo() -> void:
	if _loaded:
		return
	_loaded = true
	commits.clear()
	head = ""
	unpushed = 0
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return
	var data: Variant = JSON.parse_string(text)
	if data is Dictionary:
		for c: Variant in data.get("commits", []):
			if c is Dictionary:
				commits.append(c)
		head = String(data.get("head", ""))


## Adds a commit after HEAD and moves HEAD to it: {"hash", "message", "time", "parent", "state"}.
static func commit(message: String, state: Dictionary) -> Dictionary:
	load_repo()
	var time := int(Time.get_unix_time_from_system())
	var hash := ("%s|%s|%d|%d" % [head, message, time, commits.size()]).sha1_text().substr(0, 7)
	var c := {"hash": hash, "message": message, "time": time, "parent": head, "state": state}
	commits.append(c)
	if commits.size() > MAX_COMMITS:
		commits = commits.slice(commits.size() - MAX_COMMITS)
	head = hash
	unpushed += 1
	return c


## Writes every commit and HEAD to disk. False when the file cannot be written.
static func push() -> bool:
	load_repo()
	# Headless runs (tests, tools) never touch the player's real save; tests set their own path.
	if path == DEFAULT_PATH and DisplayServer.get_name() == "headless":
		unpushed = 0
		return true
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveRepo: cannot write %s" % path)
		return false
	file.store_string(JSON.stringify({"head": head, "commits": commits}, "\t"))
	unpushed = 0
	return true


static func has_saves() -> bool:
	load_repo()
	return head != ""


## Newest first, like `git log`.
static func log_entries() -> Array[Dictionary]:
	load_repo()
	var out: Array[Dictionary] = commits.duplicate()
	out.reverse()
	return out


static func find(hash: String) -> Dictionary:
	load_repo()
	for c in commits:
		if c.hash == hash:
			return c
	return {}


## `git checkout <hash>`: HEAD moves there and the next game scene restores it. False if unknown.
static func checkout(hash: String) -> bool:
	if find(hash).is_empty():
		return false
	head = hash
	restore_hash = hash
	return true


## "[main 3f2a1c] checkpoint: hub" for the HUD.
static func describe(c: Dictionary) -> String:
	return "[main %s] %s" % [c.get("hash", ""), c.get("message", "")]


## Forgets everything in memory (tests; a new path).
static func reset(new_path: String = DEFAULT_PATH) -> void:
	path = new_path
	commits.clear()
	head = ""
	unpushed = 0
	restore_hash = ""
	_loaded = false
