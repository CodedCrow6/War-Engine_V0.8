class_name SaveGameData
extends Resource

const SAVE_VERSION: int = 1

var version: int = SAVE_VERSION
var save_name: String = ""
var timestamp_unix: int = 0

# Time & Date
var day: int = 1
var month: int = 1
var year: int = 2000
var hours: int = 0
var minutes: int = 0
var seconds: float = 0.0

# Player (single, always exists — not part of the dynamic entity pool)
var player_data: Dictionary = {}

# Dynamic entities, keyed by persistent_uid -> serialized record
# record = { "scene_path": String, "faction": int, "data": Dictionary }
var entities: Dictionary = {}

# Anything global that isn't per-entity (mission flags, faction reputation, etc.)
var world_state: Dictionary = {}


func to_dict() -> Dictionary:
	return {
		"version": version,
		"save_name": save_name,
		"timestamp_unix": timestamp_unix,
		"day": day, "month": month, "year": year,
		"hours": hours, "minutes": minutes, "seconds": seconds,
		"player_data": player_data,
		"entities": entities,
		"world_state": world_state,
	}


static func from_dict(d: Dictionary) -> SaveGameData:
	var save := SaveGameData.new()
	save.version = d.get("version", 1)
	save.save_name = d.get("save_name", "")
	save.timestamp_unix = d.get("timestamp_unix", 0)
	save.day = d.get("day", 1)
	save.month = d.get("month", 1)
	save.year = d.get("year", 2000)
	save.hours = d.get("hours", 0)
	save.minutes = d.get("minutes", 0)
	save.seconds = d.get("seconds", 0.0)
	save.player_data = d.get("player_data", {})
	save.entities = d.get("entities", {})
	save.world_state = d.get("world_state", {})
	return save
