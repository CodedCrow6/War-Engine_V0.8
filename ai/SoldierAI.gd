extends CharacterBody3D

# SoldierAI aggregates Navigation, Perception, Memory, a Blackboard and a simple FSM.
# This file implements Phase 1 (Navigation + Perception) plus Phase 2 (Memory) and
# introduces Phase 3 (Finite State Machine) scaffolding.

class_name SoldierAI

@export var patrol_points: Array[Vector3]
@export var patrol_speed: float = 3.0

var _nav: NavigationComponent = null
var _perception: PerceptionComponent = null
var _memory: MemoryComponent = null
var _blackboard: Blackboard = null
var _fsm: AIStateMachine = null
var _current_patrol_index: int = 0

func _ready() -> void:
    # Initialise shared blackboard
    _blackboard = Blackboard.new()
    # Initialise core components
    _nav = NavigationComponent.new(self)
    _perception = PerceptionComponent.new(self, _blackboard.data)
    _memory = MemoryComponent.new(self, _blackboard.data)
    # Initialise FSM with reference to the same blackboard
    _fsm = AIStateMachine.new(self, _blackboard.data)
    # Start patrol if points are defined
    if patrol_points.size() > 0:
        _nav.set_target(patrol_points[0])

func _physics_process(delta: float) -> void:
    # Update perception and memory – they may modify the blackboard.
    if _perception:
        _perception._process(delta)
    if _memory:
        _memory._process(delta)
    # Let the FSM run its logic (state transitions, etc.)
    if _fsm:
        _fsm._process(delta)
    # Simple patrol movement handled here; FSM can override in other states.
    if _nav and not _nav.is_navigation_finished():
        var next_pos = _nav.get_next_point()
        var direction = (next_pos - global_transform.origin).normalized()
        velocity.x = direction.x * patrol_speed
        velocity.z = direction.z * patrol_speed
        move_and_slide()
    else:
        if patrol_points.size() > 0:
            _current_patrol_index = (_current_patrol_index + 1) % patrol_points.size()
            _nav.set_target(patrol_points[_current_patrol_index])
