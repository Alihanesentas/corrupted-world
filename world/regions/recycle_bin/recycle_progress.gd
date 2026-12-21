## Keep the two paid milestones beside the game's save, keyed by its snapshot ID.
extends RefCounted

enum Milestone { NONE, KEY, EXIT }

const FILE := "user://save/recycle_bin.cfg"
const SECTION := "snapshots"

var milestone: Milestone = Milestone.NONE
var _last_head: String = ""


func load_selected() -> void:
	_last_head = SaveRepo.head
	if SaveRepo.restore_hash.is_empty() or not FileAccess.file_exists(FILE):
		return
	var data := ConfigFile.new()
	if data.load(FILE) == OK:
		milestone = clampi(int(data.get_value(SECTION, SaveRepo.restore_hash, 0)),
			Milestone.NONE, Milestone.EXIT) as Milestone


func record_snapshot() -> void:
	# Checkouts select an old snapshot. Never change the record it already has.
	if SaveRepo.head.is_empty() or SaveRepo.head == _last_head or not SaveRepo.restore_hash.is_empty():
		return
	_last_head = SaveRepo.head
	if milestone == Milestone.NONE or DisplayServer.get_name() == "headless":
		return
	if SaveRepo.path != SaveRepo.DEFAULT_PATH:
		return
	var data := ConfigFile.new()
	if FileAccess.file_exists(FILE) and data.load(FILE) != OK:
		push_warning("Could not read the Recycle Bin rewards.")
		return
	if data.has_section(SECTION):
		for id in data.get_section_keys(SECTION):
			if SaveRepo.find(id).is_empty():
				data.erase_section_key(SECTION, id)
	data.set_value(SECTION, _last_head, milestone)
	DirAccess.make_dir_recursive_absolute(FILE.get_base_dir())
	if data.save(FILE) != OK:
		push_warning("Could not save the Recycle Bin rewards.")
