extends Node

# NavigationComponent wraps Godot's NavigationAgent3D for path‑finding.
# It does NOT own any confidence value (confidence is handled by PerceptionComponent).

class_name NavigationComponent

@export var navigation_layer: int = 1
@export var navigation_mask: int = 1

var _owner: Node = null
var _agent: NavigationAgent3D = null

func _init(owner: Node) -> void:
    _owner = owner
    # Create a NavigationAgent3D as a child of the owner.
    _agent = NavigationAgent3D.new()
    _agent.name = "NavAgent"
    _agent.navigation_layer = navigation_layer
    _agent.navigation_mask = navigation_mask
    _owner.add_child(_agent)
    _agent.owner = _owner

func set_target(target_position: Vector3) -> void:
    if _agent:
        _agent.target_position = target_position

func is_path_blocked() -> bool:
    if _agent:
        return _agent.is_path_blocked()
    return true

func get_next_point() -> Vector3:
    if _agent:
        return _agent.get_next_path_position()
    return _owner.global_transform.origin

func is_navigation_finished() -> bool:
    if _agent:
        return _agent.is_navigation_finished()
    return true
