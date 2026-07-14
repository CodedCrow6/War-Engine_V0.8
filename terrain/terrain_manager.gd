class_name TerrainManager
extends Node3D

@export_category("Configuration")
@export var player: Node3D
@export var chunk_scene: PackedScene
@export var heightmap_path: String
@export var max_height: float = 100.0
@export var chunk_size: int = 64
@export var view_distance: int = 4
@export var collision_distance: int = 2
@export var player_spawn_height_offset: float = 1.8
@export var player_spawn_override: Vector3 = Vector3.ZERO

@export_category("Terrain Material")
@export var splatmap: Texture2D
@export var tex_grass: Texture2D
@export var tex_dirt: Texture2D
@export var tex_rock: Texture2D
@export var tex_snow: Texture2D
@export var uv_scale: float = 10.0

@export_category("Budget")
@export var max_chunk_loads_per_frame: int = 2
@export var max_chunk_unloads_per_frame: int = 4
@export var max_collision_updates_per_frame: int = 1

var _chunks: Dictionary = {}
var _chunk_states: Dictionary = {}
var _lod_manager: LODManager
var _streamer: ChunkStreamer
var _queue: ChunkQueue
var terrain_data: HeightSampler
var _initialized: bool = false
# One shared ShaderMaterial used by every chunk — assigned once, mutated never.
var _terrain_material: ShaderMaterial = null

func _ready() -> void:
	if player != null and chunk_scene != null and heightmap_path != "":
		setup()

func setup() -> void:
	if _initialized:
		return
	if player == null:
		push_error("TerrainManager.setup(): player is not assigned.")
		return
	if chunk_scene == null:
		push_error("TerrainManager.setup(): chunk_scene is not assigned.")
		return
	if heightmap_path == "":
		push_error("TerrainManager.setup(): heightmap_path is empty.")
		return

	terrain_data = HeightSampler.new(heightmap_path, max_height)
	_lod_manager = LODManager.new()
	_queue = ChunkQueue.new()
	_streamer = ChunkStreamer.new()
	_streamer.setup(self, player, chunk_size, view_distance, collision_distance)
	_build_material()
	_initialized = true
	_snap_player_to_terrain()

func _build_material() -> void:
	var shader := load("res://terrain/materials/TerrainMaterial.gdshader") as Shader
	if shader == null:
		push_error("TerrainManager: Could not load TerrainMaterial.gdshader. Check the path.")
		return
	var mat := ShaderMaterial.new()
	mat.shader = shader
	# Push every texture export into the shader. Unassigned slots stay null,
	# which is fine — hint_default_white in the shader gives a safe fallback.
	mat.set_shader_parameter("splatmap",  splatmap)
	mat.set_shader_parameter("tex_grass", tex_grass)
	mat.set_shader_parameter("tex_dirt",  tex_dirt)
	mat.set_shader_parameter("tex_rock",  tex_rock)
	mat.set_shader_parameter("tex_snow",  tex_snow)
	mat.set_shader_parameter("uv_scale",  uv_scale)
	_terrain_material = mat

func get_height_at(world_x: float, world_z: float) -> float:
	if terrain_data == null:
		return 0.0
	return terrain_data.sample_height(world_x, world_z)

func _snap_player_to_terrain() -> void:
	if player == null:
		return
	if player_spawn_override != Vector3.ZERO:
		player.global_transform.origin = player_spawn_override
		return
	var pos: Vector3 = player.global_transform.origin
	var ground_y: float = get_height_at(pos.x, pos.z)
	player.global_transform.origin = Vector3(pos.x, ground_y + player_spawn_height_offset, pos.z)

func _process(_delta: float) -> void:
	if not _initialized:
		return
	_streamer.update_needed_chunks()
	var loads: int = 0
	while loads < max_chunk_loads_per_frame and not _queue.is_empty():
		var job: TerrainJob = _queue.dequeue()
		if job == null:
			break
		_start_job(job)
		loads += 1
	_streamer.process_unloads(max_chunk_unloads_per_frame)

func _start_job(job: TerrainJob) -> void:
	_chunk_states[job.coord] = ChunkState.GENERATING
	var task := Callable(self, "_run_job").bind(job)
	WorkerThreadPool.add_task(task)

func _run_job(job: TerrainJob) -> void:
	var mesh := MeshGenerator.generate_mesh(job.coord, chunk_size, job.lod, terrain_data)
	job.result = {
		"mesh": mesh,
		"lod": job.lod,
		"coord": job.coord,
		# Pass the shared material reference — safe across threads since we never mutate it
		# after _build_material() completes before the first job is ever dispatched.
		"material": _terrain_material,
	}
	if job.need_collision:
		job.result["collision_faces"] = _build_collision_faces(mesh)
	Callable(self, "_on_job_finished").call_deferred(job)

static func _build_collision_faces(mesh: ArrayMesh) -> PackedVector3Array:
	var faces := PackedVector3Array()
	if mesh == null or mesh.get_surface_count() == 0:
		return faces
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var i := 0
	while i + 2 < indices.size():
		faces.append(verts[indices[i]])
		faces.append(verts[indices[i + 1]])
		faces.append(verts[indices[i + 2]])
		i += 3
	return faces

func _on_job_finished(job: TerrainJob) -> void:
	var coord: Vector2i = job.coord
	if not _chunk_states.has(coord):
		return
	var chunk = _chunks.get(coord, null)
	if chunk == null:
		chunk = chunk_scene.instantiate()
		add_child(chunk)
		_chunks[coord] = chunk
		chunk.initialize(self, coord, job.need_collision)
	chunk.apply_job_result(job.result)
	_chunk_states[coord] = ChunkState.ACTIVE
	_streamer.update_neighbors(coord)
