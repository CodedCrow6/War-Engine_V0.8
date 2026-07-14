
extends Node
# Autoload name: SaveManager

signal save_started
signal save_completed(success: bool)
signal load_started
signal load_completed(success: bool)

const SAVE_DIR: String = "user://saves/"

## Player node must have a SaveableEntity child with is_dynamic = false.
@export var player_path: NodePath
var _player: Node

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	if player_path != NodePath():
		_player = get_node(player_path)

func save_game(slot_name: String) -> bool:
	save_started.emit()

	var save := SaveGameData.new()
	save.save_name = slot_name
	save.timestamp_unix = Time.get_unix_time_from_system()

	# Time & date — pull from your TemporalEngine autoload
	if Engine.has_singleton("TemporalEngine") or has_node("/root/TemporalEngine"):
		var temporal = get_node("/root/TemporalEngine")
		var t: Dictionary = temporal.get_save_data()
		save.day = t.get("day", 1)
		save.month = t.get("month", 1)
		save.year = t.get("year", 2000)
		save.hours = t.get("hours", 0)
		save.minutes = t.get("minutes", 0)
		save.seconds = t.get("seconds", 0.0)

	# Player
	if _player and _player.has_method("get_save_data"):
		save.player_data = _player.get_save_data()

	# Dynamic entities
	for saveable: SaveableEntity in EntityManager.get_all_saveable_dynamic():
		save.entities[saveable.persistent_uid] = {
			"scene_path": saveable.scene_path,
			"data": saveable.get_save_data(),
		}

	var ok := _write_to_disk(slot_name, save.to_dict())
	save_completed.emit(ok)
	return ok

func load_game(slot_name: String) -> bool:
	load_started.emit()

	var raw := _read_from_disk(slot_name)
	if raw.is_empty():
		load_completed.emit(false)
		return false

	var save := SaveGameData.from_dict(raw)
	if save.version != SaveGameData.SAVE_VERSION:
		_migrate(save) # stub — see note below

	# Time & date
	if has_node("/root/TemporalEngine"):
		get_node("/root/TemporalEngine").load_save_data({
			"day": save.day, "month": save.month, "year": save.year,
			"hours": save.hours, "minutes": save.minutes, "seconds": save.seconds,
		})

	# Wipe and respawn dynamic entities before touching the player,
	# so nothing dynamic is mid-collision with the player's new transform.
	EntityManager.despawn_all_dynamic()
	for uid in save.entities.keys():
		EntityManager.spawn_from_record(uid, save.entities[uid])

	# Player last
	if _player and _player.has_method("apply_save_data"):
		_player.apply_save_data(save.player_data)

	load_completed.emit(true)
	return true

func list_saves() -> Array[String]:
	var result: Array[String] = []
	var dir := DirAccess.open(SAVE_DIR)
	if dir:
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			if f.ends_with(".json"):
				result.append(f.get_basename())
			f = dir.get_next()
		dir.list_dir_end()
	return result

func _write_to_disk(slot_name: String, data: Dictionary) -> bool:
	var final_path := SAVE_DIR + slot_name + ".json"
	var tmp_path := final_path + ".tmp"

	var file := FileAccess.open(tmp_path, FileAccess.WRITE)
	if not file:
		push_error("SaveManager: failed to open %s for write" % tmp_path)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()

	# Atomic-ish swap so a crash mid-write can't corrupt the real save file.
	var dir := DirAccess.open(SAVE_DIR)
	if dir.file_exists(final_path):
		dir.remove(final_path)
	dir.rename(tmp_path, final_path)
	return true

func _read_from_disk(slot_name: String) -> Dictionary:
	var path := SAVE_DIR + slot_name + ".json"
	if not FileAccess.file_exists(path):
		push_error("SaveManager: no save found at %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	var text := file.get_as_text()
	file.close()

	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_error("SaveManager: save file corrupt: %s" % path)
		return {}
	return parsed

func _migrate(save: SaveGameData) -> void:
	# Bump SaveGameData.SAVE_VERSION and add migration steps here as your
	# data shape evolves, e.g.:
	# if save.version < 2: save.world_state["new_field"] = default_value
	save.version = SaveGameData.SAVE_VERSION
