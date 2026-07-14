## terrain_generator.gd
## Builds a single terrain mesh + matching StaticBody3D/HeightMapShape3D
## collider from a Unity-exported .raw heightmap.
##
## Usage:
##  1. Add this script to a Node3D in your scene.
##  2. Set raw_file_path to your .raw file.
##  3. Set heightmap_resolution to match Unity's "Heightmap Resolution"
##     terrain setting (e.g. 513, 1025, 2049...).
##  4. Set terrain_size to Unity's Terrain Width/Length, and height_scale
##     to Unity's Terrain Height, so world-space scale matches exactly.
##  5. Toggle "Regenerate" in the inspector (editor) or just run the scene
##     (it auto-generates at runtime).
##  6. If the terrain looks mirrored or rotated 90 degrees, try flip_x /
##     flip_z - this is a very common Unity -> Godot axis mismatch.
@tool
class_name TerrainGenerator
extends Node3D

@export_group("Heightmap Source")
@export_file("*.raw") var raw_file_path: String = ""
@export_file("*png") var png_height_map_path: String = ""
@export var heightmap_resolution: Vector2i = Vector2i(513, 513)
## "Windows"/"PC" Unity export = false, "Mac" export = true.
@export var big_endian: bool = false
@export var flip_x: bool = false
@export var flip_z: bool = false

@export_group("Terrain Dimensions")
## World-space footprint (X, Z) in meters. Matches Unity's Terrain Width/Length.
@export var terrain_size: Vector2 = Vector2(1000.0, 1000.0)
## Max height in meters. Matches Unity's Terrain Height setting.
@export var height_scale: float = 600.0

@export_group("Mesh Detail")
## Sample every Nth heightmap point for the RENDER mesh only.
## 1 = full detail (heavy). Collision always uses full resolution.
@export_range(1, 16, 1) var mesh_stride: int = 4
@export var uv_tiling: float = 32.0
@export var terrain_material: Material

@export_group("Collision")
@export var generate_collision: bool = true

@export_group("Generation")
@export var regenerate: bool = false:
	set(value):
		if value:
			_generate()

var _mesh_instance: MeshInstance3D
var _static_body: StaticBody3D
var _height_data: PackedFloat32Array


func _ready() -> void:
	if not Engine.is_editor_hint():
		_generate()


func _generate() -> void:
	if raw_file_path.is_empty():
		push_error("TerrainGenerator: raw_file_path is not set.")
		return
	
	if raw_file_path:
		_height_data = HeightmapRawLoader.load_raw(
			raw_file_path, heightmap_resolution.x, heightmap_resolution.y, big_endian
		)
		if _height_data.is_empty():
			return

		_height_data = HeightmapRawLoader.flip(
			_height_data, heightmap_resolution.x, heightmap_resolution.y, flip_x, flip_z
		)
	elif png_height_map_path:
		_height_data = HeightmapRawLoader.load
	_build_mesh()
	if generate_collision:
		_build_collision()


## Returns sample indices along one axis, spaced by mesh_stride, always
## including the final edge index so the mesh doesn't fall short of the
## heightmap border when stride doesn't divide evenly.
static func _sample_indices(resolution: int, stride: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	var i := 0
	while i < resolution - 1:
		indices.append(i)
		i += stride
	indices.append(resolution - 1)
	return indices


func _build_mesh() -> void:
	if _mesh_instance:
		_mesh_instance.queue_free()

	var res_x := heightmap_resolution.x
	var res_z := heightmap_resolution.y
	var idx_x := _sample_indices(res_x, mesh_stride)
	var idx_z := _sample_indices(res_z, mesh_stride)
	var grid_w := idx_x.size()
	var grid_d := idx_z.size()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for gz in grid_d:
		var z := idx_z[gz]
		for gx in grid_w:
			var x := idx_x[gx]
			var h := _height_data[z * res_x + x] * height_scale

			var world_x := (float(x) / float(res_x - 1) - 0.5) * terrain_size.x
			var world_z := (float(z) / float(res_z - 1) - 0.5) * terrain_size.y

			# V is flipped (1.0 - v) to match standard image row order
			# (row 0 = top of texture) against our Z-increases-forward grid.
			st.set_uv(Vector2(float(x) / float(res_x - 1), 1.0 - float(z) / float(res_z - 1)) * uv_tiling)
			st.add_vertex(Vector3(world_x, h, world_z))

	# Two triangles per quad, wound to give an upward-facing (+Y) normal.
	for gz in grid_d - 1:
		for gx in grid_w - 1:
			var i0 := gz * grid_w + gx
			var i1 := i0 + 1
			var i2 := i0 + grid_w
			var i3 := i2 + 1

			st.add_index(i0)
			st.add_index(i1)
			st.add_index(i2)

			st.add_index(i1)
			st.add_index(i3)
			st.add_index(i2)

	st.generate_normals()
	st.generate_tangents()

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "TerrainMesh"
	_mesh_instance.mesh = st.commit()
	if terrain_material:
		_mesh_instance.material_override = terrain_material
	add_child(_mesh_instance)
	if Engine.is_editor_hint() and get_tree() and get_tree().edited_scene_root:
		_mesh_instance.owner = get_tree().edited_scene_root


func _build_collision() -> void:
	if _static_body:
		_static_body.queue_free()

	var res_x := heightmap_resolution.x
	var res_z := heightmap_resolution.y

	var shape := HeightMapShape3D.new()
	shape.map_width = res_x
	shape.map_depth = res_z

	var map_data := PackedFloat32Array()
	map_data.resize(_height_data.size())
	for i in _height_data.size():
		map_data[i] = _height_data[i] * height_scale
	shape.map_data = map_data

	var collision_shape := CollisionShape3D.new()
	collision_shape.shape = shape
	# HeightMapShape3D assumes 1 unit of spacing between samples at full
	# resolution; scale it so the collider footprint matches terrain_size
	# exactly (Y stays 1.0 since heights are already in world units above).
	collision_shape.scale = Vector3(
		terrain_size.x / float(res_x - 1),
		1.0,
		terrain_size.y / float(res_z - 1)
	)

	_static_body = StaticBody3D.new()
	_static_body.name = "TerrainCollision"
	add_child(_static_body)
	_static_body.add_child(collision_shape)

	if Engine.is_editor_hint() and get_tree() and get_tree().edited_scene_root:
		_static_body.owner = get_tree().edited_scene_root
		collision_shape.owner = get_tree().edited_scene_root
