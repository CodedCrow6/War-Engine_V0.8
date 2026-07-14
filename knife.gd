class_name Knife
extends Node3D

@export_category("Configuration")
@export var attack_anim_time: float = 1.2
@export var animation_tree: AnimationTree
# Animation Flags
var is_slash: bool = false
var is_stab: bool = false
var is_throw: bool = false
var anim_variant_index: int = 0
var stab_slash_switch: int = 0

var anim_timer: float = 0.0

func _ready() -> void:
	if animation_tree:
		animation_tree.advance_expression_base_node = get_path()
	else:
		push_error("[Knife] : Animation Tree not configured")
		
func _physics_process(delta: float) -> void:
	if is_stab == true or is_slash == true or is_throw == true:
		anim_timer += delta
	
	if anim_timer >= attack_anim_time:
		is_stab = false
		is_slash = false
		is_throw = false

func _get_random_index(rang: Vector2i) -> int:
	var random_int: int = randi_range(rang.x,rang.y)
	return random_int
	
func fire() -> void:
	anim_variant_index = _get_random_index(Vector2i(0,3))
	stab_slash_switch = _get_random_index(Vector2i(0,1))
	match stab_slash_switch:
		0: is_stab = true
		1: is_slash = true
		2: is_throw = true
	
