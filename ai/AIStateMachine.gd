extends Node

# Simple finite‑state machine for SoldierAI.
# Uses the shared blackboard for decision data and adds a small random jitter
# to utility scores to avoid perfect deterministic behaviour.

class_name AIStateMachine

enum State { IDLE, PATROL, COMBAT }

var _owner: Node = null
var _blackboard: Dictionary = {}
var _current_state: int = State.IDLE
var _state_instances: Dictionary = {}

func _init(owner: Node, blackboard: Dictionary) -> void:
    _owner = owner
    _blackboard = blackboard
    # Load state scripts (they are simple Nodes with enter/exit/process)
    _state_instances[State.IDLE] = preload("res://ai/state_idle.gd").new()
    _state_instances[State.PATROL] = preload("res://ai/state_patrol.gd").new()
    _state_instances[State.COMBAT] = preload("res://ai/state_combat.gd").new()
    # Initialise each state with owner reference
    for s in _state_instances.values():
        if s.has_method("_init_state"):
            s._init_state(_owner, _blackboard)
    _enter_state(_current_state)

func _process(delta: float) -> void:
    # Let current state run its logic
    var cur = _state_instances[_current_state]
    if cur and cur.has_method("process_state"):
        cur.process_state(delta)
    # Evaluate transitions each tick
    _evaluate_transitions()

func _evaluate_transitions() -> void:
    var utilities = {}
    utilities[State.IDLE] = _utility_idle()
    utilities[State.PATROL] = _utility_patrol()
    utilities[State.COMBAT] = _utility_combat()
    # Add small random jitter (±5%)
    for key in utilities.keys():
        var jitter = randf_range(0.95, 1.05)
        utilities[key] *= jitter
    var best_state = _current_state
    var best_score = utilities[_current_state]
    for key in utilities.keys():
        if utilities[key] > best_score:
            best_score = utilities[key]
            best_state = key
    if best_state != _current_state:
        _change_state(best_state)

func _change_state(new_state: int) -> void:
    _exit_state(_current_state)
    _current_state = new_state
    _enter_state(new_state)

func _enter_state(state_id: int) -> void:
    var s = _state_instances[state_id]
    if s and s.has_method("enter_state"):
        s.enter_state()

func _exit_state(state_id: int) -> void:
    var s = _state_instances[state_id]
    if s and s.has_method("exit_state"):
        s.exit_state()

# Utility functions – simple heuristics using blackboard data
func _utility_idle() -> float:
    var has_enemy = _blackboard.has("enemy_position")
    return has_enemy ? 0.2 : 0.8

func _utility_patrol() -> float:
    var has_patrol = _owner.has_method("patrol_points") and _owner.patrol_points.size() > 0
    var has_enemy = _blackboard.has("enemy_position")
    return (has_patrol and not has_enemy) ? 0.7 : 0.3

func _utility_combat() -> float:
    var confidence = _blackboard.get("confidence", 0.0)
    var has_enemy = _blackboard.has("enemy_position")
    return (has_enemy and confidence > 0.5) ? 0.9 : 0.1
