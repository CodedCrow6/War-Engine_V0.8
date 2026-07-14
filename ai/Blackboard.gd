extends Node

# Simple Blackboard implementation shared by AI components.
# Can be instantiated per AI or used as a singleton.

class_name Blackboard

var data: Dictionary = {}

func set(key: String, value) -> void:
    data[key] = value

func get(key: String, default=null):
    return data.get(key, default)

func erase(key: String) -> void:
    data.erase(key)
