## res://addons/road_generator/generation/road_network_generator.gd
## RoadNetworkGenerator
##
## Orchestrates a full bake: finds every RoadPath3D under the given root,
## clusters endpoints into junctions, trims each road, builds ribbon meshes
## via RoadMeshBuilder, builds junction fan geometry via RoadJunctionBuilder,
## and writes the results into a "Generated_RoadNetwork" container node
## under root.
class_name RoadNetworkGenerator
extends RefCounted

const RoadPath3D = preload("res://addons/road_generator/nodes/road_path_3d.gd")
const RoadMeshBuilder = preload("res://addons/road_generator/generation/road_mesh_builder.gd")
const RoadJunctionBuilder = preload("res://addons/road_generator/generation/road_junction_builder.gd")

const GENERATED_CONTAINER_NAME := "Generated_RoadNetwork"


class Junction:
	var center: Vector3 = Vector3.ZERO
	var connections: Array = []  # Array of {road: RoadPath3D, is_start: bool}


func generate(root: Node) -> void:
	clear_generated(root)

	var roads := _find_roads(root)
	if roads.is_empty():
		push_warning("[RoadNetworkGenerator] No RoadPath3D nodes found under %s." % root.name)
		return

	var container := Node3D.new()
	container.name = GENERATED_CONTAINER_NAME
	root.add_child(container)
	container.owner = root

	var junctions := _cluster_junctions(roads)

	# Map each road (by instance id) to the trim distance its start/end needs,
	# derived from whichever junction that endpoint belongs to.
	var trim_map := {}
	for road in roads:
		trim_map[road.get_instance_id()] = {"start": 0.0, "end": 0.0}

	for junction in junctions:
		if junction.connections.size() < 2:
			continue  # dead end, no junction geometry needed
		for conn in junction.connections:
			var road: RoadPath3D = conn["road"]
			var trim: float = road.junction_trim_override if road.junction_trim_override > 0.0 \
				else road.width * 1.25
			var key := road.get_instance_id()
			if conn["is_start"]:
				trim_map[key]["start"] = trim
			else:
				trim_map[key]["end"] = trim

	# Build each road's ribbon mesh.
	var edge_lookup := {}
	for road in roads:
		var trims = trim_map[road.get_instance_id()]
		var segment := RoadMeshBuilder.build(
			road.curve, road.width, road.bank_strength, road.max_bank_degrees,
			road.uv_tile_length, road.sample_step, trims["start"], trims["end"]
		)
		edge_lookup[road.get_instance_id()] = {"start": segment.start_edge, "end": segment.end_edge}

		if segment.arrays.is_empty():
			continue

		var mesh_instance := _build_mesh_instance(segment.arrays, road.material, road.global_transform)
		mesh_instance.name = road.name + "_Mesh"
		container.add_child(mesh_instance)
		mesh_instance.owner = root

		if road.generate_collision:
			var body := _build_collision(segment.arrays, road.global_transform)
			body.name = road.name + "_Collision"
			container.add_child(body)
			body.owner = root
			for child in body.get_children():
				child.owner = root

	# Build junction geometry.
	var junction_index := 0
	for junction in junctions:
		if junction.connections.size() < 2:
			continue

		var edges := []
		for conn in junction.connections:
			var road: RoadPath3D = conn["road"]
			var edge_data = edge_lookup[road.get_instance_id()]
			var edge = edge_data["start"] if conn["is_start"] else edge_data["end"]
			if edge:
				edges.append(edge)

		if edges.size() < 2:
			continue

		var junction_arrays := RoadJunctionBuilder.build(junction.center, edges)
		if junction_arrays.is_empty():
			continue

		var junction_material: Material = junction.connections[0]["road"].material
		var mesh_instance := _build_mesh_instance(junction_arrays, junction_material, Transform3D.IDENTITY)
		mesh_instance.name = "Junction_%d" % junction_index
		container.add_child(mesh_instance)
		mesh_instance.owner = root
		junction_index += 1


func clear_generated(root: Node) -> void:
	var existing := root.find_child(GENERATED_CONTAINER_NAME, false, false)
	if existing:
		existing.free()


# ══════════════════════════════════════════════════════════════════════════
# DISCOVERY
# ══════════════════════════════════════════════════════════════════════════

func _find_roads(root: Node) -> Array:
	var found: Array = []
	_find_roads_recursive(root, found)
	return found


func _find_roads_recursive(node: Node, found: Array) -> void:
	if node is RoadPath3D:
		found.append(node)
	for child in node.get_children():
		_find_roads_recursive(child, found)


# ══════════════════════════════════════════════════════════════════════════
# JUNCTION CLUSTERING
# ══════════════════════════════════════════════════════════════════════════

## Endpoint-proximity clustering: every road contributes its start and end
## point (in global space); points within `junction_snap_distance` of an
## existing cluster join it, otherwise a new cluster starts. Note this
## detects roads that MEET at their ends (T/Y/X/star junctions) — it does
## not detect a road crossing over the *middle* of another (true crossing
## intersections need curve-curve intersection tests, deliberately left out
## of this first pass — flag it if you need that too).
func _cluster_junctions(roads: Array) -> Array:
	var junctions: Array = []

	for road in roads:
		var start_pos: Vector3 = road.global_transform * road.curve.get_point_position(0)
		var end_pos: Vector3 = road.global_transform * road.curve.get_point_position(road.curve.point_count - 1)

		_assign_to_cluster(junctions, start_pos, road, true)
		_assign_to_cluster(junctions, end_pos, road, false)

	return junctions


func _assign_to_cluster(junctions: Array, pos: Vector3, road: RoadPath3D, is_start: bool) -> void:
	for junction in junctions:
		if junction.center.distance_to(pos) <= road.junction_snap_distance:
			var n := junction.connections.size()
			junction.center = (junction.center * n + pos) / (n + 1)
			junction.connections.append({"road": road, "is_start": is_start})
			return

	var new_junction := Junction.new()
	new_junction.center = pos
	new_junction.connections.append({"road": road, "is_start": is_start})
	junctions.append(new_junction)


# ══════════════════════════════════════════════════════════════════════════
# NODE BUILDING
# ══════════════════════════════════════════════════════════════════════════

func _build_mesh_instance(arrays: Array, material: Material, transform: Transform3D) -> MeshInstance3D:
	var array_mesh := ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material:
		array_mesh.surface_set_material(0, material)

	var instance := MeshInstance3D.new()
	instance.mesh = array_mesh
	instance.global_transform = transform
	return instance


func _build_collision(arrays: Array, transform: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.global_transform = transform

	var shape := ConcavePolygonShape3D.new()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]

	var faces := PackedVector3Array()
	for idx in indices:
		faces.append(verts[idx])
	shape.set_faces(faces)

	var collision_shape := CollisionShape3D.new()
	collision_shape.shape = shape
	body.add_child(collision_shape)

	return body
