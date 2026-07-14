extends Node

# MemoryComponent stores perceived enemy data and decays it over time.
# Works with the shared blackboard to provide "last known" enemy position.

class_name MemoryComponent

@export var decay_time: float = 5.0 # seconds before forgetting

var _owner: Node = null
var _blackboard: Dictionary = {}
var _timer: float = 0.0

func _init(owner: Node, blackboard: Dictionary) -> void:
    _owner = owner
    _blackboard = blackboard

func _process(delta: float) -> void:
    if _blackboard.has("enemy_position"):
        _timer += delta
        if _timer >= decay_time:
            _blackboard.erase("enemy_position")
            _timer = 0.0
    else:
        _timer = 0.0
