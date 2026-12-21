## Store only paid milestones alongside each game snapshot, including a bonus earned first.
extends RefCounted

const FILE := "user://save/quarantine.cfg"
const SECTION := "snapshots"
const RESTORED := 1
const PURGED := 2

var flags: int = 0
var _last_head: String = ""


func claim(flag: int) -> bool:
	if flags & flag:
		return false
	flags |= flag
	return true


func load_selected() -> void:
	_last_head = SaveRepo.head
	if SaveRepo.restore_hash.is_empty() or not _can_access() or not FileAccess.file_exists(FILE):
		return
	var data := ConfigFile.new()
	if data.load(FILE) == OK:
		flags = int(data.get_value(SECTION, SaveRepo.restore_hash, 0)) & (RESTORED | PURGED)


func record_snapshot() -> void:
	if not _can_access() or not SaveRepo.restore_hash.is_empty():
		return
	if SaveRepo.head.is_empty() or SaveRepo.head == _last_head:
		return
	_last_head = SaveRepo.head
	var data := ConfigFile.new()
	if FileAccess.file_exists(FILE) and data.load(FILE) != OK:
		push_warning("Could not read Quarantine milestones.")
		return
	if data.has_section(SECTION):
		for id: String in data.get_section_keys(SECTION):
			if SaveRepo.find(id).is_empty():
				data.erase_section_key(SECTION, id)
	if flags == 0:
		return
	data.set_value(SECTION, _last_head, flags)
	DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
	if data.save(FILE) != OK:
		push_warning("Could not save Quarantine milestones.")


func _can_access() -> bool:
	return DisplayServer.get_name() != "headless" and SaveRepo.path == SaveRepo.DEFAULT_PATH
