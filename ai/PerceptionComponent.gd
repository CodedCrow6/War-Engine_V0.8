extends Node

# PerceptionComponent handles vision, hearing and maintains a confidence value.
# It updates a shared blackboard dictionary provided by the owner.

class_name PerceptionComponent

@export var fov_degrees: float = 120.0
@export var sight_range: float = 30.0
@export var hearing_range: float = 20.0
@export var confidence_decay_rate: float = 0.1 # per second when target not seen

var _owner: Node = null
var _blackboard: Dictionary = {}
var confidence: float = 0.0

func _init(owner: Node, blackboard: Dictionary) -> void:
    _owner = owner
    _blackboard = blackboard

func _process(delta: float) -> void:
    _update_vision(delta)
    _update_hearing(delta)
    _decay_confidence(delta)

func _update_vision(delta: float) -> void:
    var player = get_tree().get_root().find_node("PlayerController", true, false)
    if not player:
        return
    var to_target = player.global_transform.origin - _owner.global_transform.origin
    var distance = to_target.length()
    if distance > sight_range:
        return
    var forward = -_owner.global_transform.basis.z
    var angle = rad2deg(acos(forward.normalized().dot(to_target.normalized())))
    if angle > fov_degrees * 0.5:
        return
    # Line‑of‑sight check
    var space_state = get_world_3d().direct_space_state
    var result = space_state.intersect_ray(_owner.global_transform.origin, player.global_transform.origin, [_owner], 0xFFFFFFFF, true, true)
    if result.empty() or result.get("collider") == player:
        # Target visible
        _blackboard["enemy_position"] = player.global_transform.origin
        confidence = 1.0
    else:
        # Obstructed
        pass

func _update_hearing(delta: float) -> void:
    # Placeholder for hearing – could listen to a global signal "audio_event".
    pass

func _decay_confidence(delta: float) -> void:
    if confidence > 0.0:
        confidence = max(0.0, confidence - confidence_decay_rate * delta)
        if confidence == 0.0:
            _blackboard.erase("enemy_position")