extends Node

## 存档与世界持久化管理器（Schema v1）

const SAVE_DIR: String = "user://saves"
const SCHEMA_VERSION: int = 1

var current_slot: int = 1
var data: Dictionary = {}


func _ready() -> void:
	reset_to_default()
	EventBus.checkpoint_rested.connect(_on_checkpoint_rested)


func reset_to_default() -> void:
	data = {
		"schema_version": SCHEMA_VERSION,
		"play_time_sec": 0.0,
		"last_checkpoint": {
			"room_id": "gym_room",
			"spawn_point": "spawn_default"
		},
		"player": {
			"max_hp": 100,
			"max_energy": 100.0,
			"currency": 0,
			"abilities": ["dash", "wall_jump", "double_jump"]
		},
		"world_flags": {},
		"visited_rooms": ["gym_room"],
		"map_markers": []
	}


func set_flag(flag_key: String, value: bool = true) -> void:
	var flags: Dictionary = data["world_flags"]
	flags[flag_key] = value


func get_flag(flag_key: String) -> bool:
	var flags: Dictionary = data["world_flags"]
	return bool(flags.get(flag_key, false))


func save_slot(slot: int = current_slot) -> bool:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path: String = "%s/slot_%d.json" % [SAVE_DIR, slot]
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("SaveManager: 无法写入存档 %s" % path)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


func load_slot(slot: int = current_slot) -> bool:
	var path: String = "%s/slot_%d.json" % [SAVE_DIR, slot]
	if not FileAccess.file_exists(path):
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		data = parsed
		return true
	return false


func _on_checkpoint_rested(room_id: String, spawn_point: String) -> void:
	data["last_checkpoint"] = {
		"room_id": room_id,
		"spawn_point": spawn_point
	}
	save_slot()
