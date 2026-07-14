class_name TerrainChunk
extends Node3D

# Receives generated mesh, material, and optional collision data from TerrainManager.

var manager: Object = null
var coord: Vector2i
var is_collision: bool = false

var mesh_instance: MeshInstance3D = null
var _static_body: StaticBody3D = null
var _collision_shape: CollisionShape3D = null

func _ready() -> void:
	mesh_instance = MeshInstance3D.new()
	add_child(mesh_instance)

func initialize(_manager: Object, _coord: Vector2i, _is_collision: bool) -> void:
	manager = _manager
	coord = _coord
	is_collision = _is_collision

func apply_job_result(result: Dictionary) -> void:
	# --- Visual mesh ---
	if result.has("mesh") and is_instance_valid(mesh_instance):
		mesh_instance.mesh = result["mesh"]

	# --- Material (shared instance passed down from TerrainManager) ---
	if result.has("material") and is_instance_valid(mesh_instance):
		mesh_instance.material_override = result["material"]

	# --- Collision ---
	if result.has("collision_faces"):
		_apply_collision(result["collision_faces"])
	else:
		_clear_collision()

func _apply_collision(faces: PackedVector3Array) -> void:
	if _static_body == null:
		_static_body = StaticBody3D.new()
		add_child(_static_body)
	if _collision_shape == null:
		_collision_shape = CollisionShape3D.new()
		_static_body.add_child(_collision_shape)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	_collision_shape.shape = shape

func _clear_collision() -> void:
	if is_instance_valid(_static_body):
		_static_body.queue_free()
	_static_body = null
	_collision_shape = null
