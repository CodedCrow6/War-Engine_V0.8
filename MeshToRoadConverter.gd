@tool
extends Node3D

## Converts a static MeshInstance3D into procedural RoadGenerator nodes.
## Attach this to any Node3D in your scene and assign the source mesh.

@export_group("Source & Settings")
@export var source_mesh: MeshInstance3D
@export var convert_button: bool = false:
	set(value):
		if value and Engine.is_editor_hint():
			_start_conversion()
		convert_button = false

@export_range(0.5, 5.0, 0.1) var sampling_distance: float = 2.0 : set = _set_sampling
@export var default_lane_width: float = 4.0
@export var auto_detect_width: bool = true
@export var create_terrain_connector: bool = true

# Internal state for deferred processing
var _pending_segments: Array[PackedVector3Array] = []
var _current_segment_idx: int = 0
var _container: RoadContainer = null
var _progress_label: Label = null

func _ready():
	if Engine.is_editor_hint():
		_setup_progress_ui()

func _setup_progress_ui():
	# Create a temporary overlay so you can see conversion progress
	if not _progress_label:
		_progress_label = Label.new()
		_progress_label.add_theme_color_override("font_color", Color.YELLOW)
		_progress_label.position = Vector2(20, 20)
		_progress_label.size = Vector2(400, 30)
		get_viewport().get_gui_embed_subwindows().add_child(_progress_label)

func _exit_tree():
	if _progress_label:
		_progress_label.queue_free()

func _set_sampling(val):
	sampling_distance = val
	if is_inside_tree():
		call_deferred("_update_preview")

func _start_conversion():
	if not source_mesh or not source_mesh.mesh is ArrayMesh:
		push_error("Invalid source mesh assigned.")
		return
	
	# 1. Extract Geometry
	var array_mesh := source_mesh.mesh as ArrayMesh
	var all_verts := PackedVector3Array()
	for i in range(array_mesh.get_surface_count()):
		var arrays := array_mesh.surface_get_arrays(i)
		all_verts.append_array(arrays[Mesh.ARRAY_VERTEX])
	
	if all_verts.is_empty():
		push_error("Mesh has no vertices.")
		return
	
	_progress_label.text = "Extracting centerlines from %d vertices..." % all_verts.size()
	await get_tree().process_frame
	
	# 2. Build Adjacency Graph (Fast neighbor lookup)
	var graph := {} # Dictionary[Vector3i, Array[Vector3i]]
	var min_pos := Vector3(INF, INF, INF)
	var max_pos := Vector3(-INF, -INF, -INF)
	
	for v in all_verts:
		min_pos = min_pos.min(v)
		max_pos = max_pos.max(v)
		var key := _world_to_grid(v, sampling_distance)
		if not graph.has(key):
			graph[key] = []
		# Store original position for precision later
		graph[key].append(v)
	
	# 3. Trace Centerlines via BFS/DFS
	_pending_segments.clear()
	var visited := {}
	var endpoints := []
	
	# Find endpoints (nodes with only 1 neighbor in grid space)
	for key in graph.keys():
		var neighbors := _get_grid_neighbors(key, graph)
		if neighbors.size() == 1:
			endpoints.append(key)
	
	# If no endpoints found (closed loops), pick arbitrary start
	if endpoints.is_empty() and not graph.is_empty():
		endpoints.append(graph.keys()[0])
	
	_progress_label.text = "Tracing %d road segments..." % endpoints.size()
	await get_tree().process_frame
	
	for start_key in endpoints:
		if visited.has(start_key): continue
		
		var segment := PackedVector3Array()
		var current = start_key
		
		while true:
			visited[current] = true
			# Use average of clustered vertices for smoother centerline
			var cluster = graph[current]
			var avg_pos := Vector3.ZERO
			for cv in cluster: avg_pos += cv
			avg_pos /= float(cluster.size())
			segment.append(avg_pos)
			
			# Find next unvisited neighbor
			var next_found := false
			var nbrs := _get_grid_neighbors(current, graph)
			for n in nbrs:
				if not visited.has(n):
					current = n
					next_found = true
					break
			
			if not next_found: break
		
		if segment.size() >= 2:
			_pending_segments.append(segment)
	
	# 4. Begin Deferred Generation
	_current_segment_idx = 0
	_create_new_container()
	_process_next_segment()

func _create_new_container():
	_container = RoadContainer.new()
	_container.name = "Converted_Suburb_Roads"
	_container.create_geo = true
	_container.flatten_terrain = create_terrain_connector
	add_child(_container)
	_container.owner = get_tree().edited_scene_root
	
	# Optional: Auto-add Terrain3D connector if available
	if create_terrain_connector:
		var connector := preload("res://addons/road-generator/connectors/terrain3d_road_connector.gd").new()
		connector.name = "TerrainConnector"
		add_child(connector)
		connector.owner = get_tree().edited_scene_root
		# Attempt to auto-find terrain and manager
		var mgr := get_parent().get_node_or_null("RoadManager") as RoadManager
		if mgr: 
			connector.road_manager = mgr
			connector.auto_refresh = true

func _process_next_segment():
	if _current_segment_idx >= _pending_segments.size():
		_progress_label.text = "Conversion Complete! %d segments generated." % _pending_segments.size()
		await get_tree().create_timer(2.0).timeout
		_progress_label.queue_free()
		_container.rebuild_segments(true)
		return
	
	_progress_label.text = "Generating segment %d/%d..." % [_current_segment_idx + 1, _pending_segments.size()]
	
	var raw_points := _pending_segments[_current_segment_idx]
	var prev_rp: RoadPoint = null
	
	for i in range(raw_points.size()):
		var pos := raw_points[i]
		
		# Determine orientation
		var forward := Vector3.FORWARD
		if i < raw_points.size() - 1:
			forward = (raw_points[i+1] - pos).normalized()
		elif prev_rp:
			forward = (pos - prev_rp.global_position).normalized()
		
		var rp := RoadPoint.new()
		rp.name = "RP_%d_%d" % [_current_segment_idx, i]
		rp.global_position = pos
		rp.look_at(pos + forward, Vector3.UP)
		
		# Measure width against original mesh
		if auto_detect_width:
			var measured := _measure_width_at(pos, forward)
			rp.lane_width = clamp(measured / 2.0, 3.0, 8.0)
		else:
			rp.lane_width = default_lane_width
		
		_container.add_child(rp)
		rp.owner = _container.owner
		
		# Connect to previous
		if prev_rp:
			prev_rp.next_pt_init = prev_rp.get_path_to(rp)
			rp.prior_pt_init = rp.get_path_to(prev_rp)
		
		prev_rp = rp
	
	_current_segment_idx += 1
	# Yield to editor to prevent freeze
	await get_tree().process_frame
	_process_next_segment()

func _measure_width_at(center: Vector3, forward: Vector3) -> float:
	if not source_mesh: return default_lane_width * 2.0
	
	var right := forward.cross(Vector3.UP).normalized()
	var space_state := get_world_3d().direct_space_state
	
	# Cast ray perpendicular to road direction
	var query := PhysicsRayQueryParameters3D.create(
		center - right * 20.0, 
		center + right * 20.0
	)
	query.collide_with_bodies = true
	query.exclude = [source_mesh] # Don't hit self if collider exists
	
	var result := space_state.intersect_ray(query)
	if result.is_empty():
		return default_lane_width * 2.0
	
	# Distance from center to edge * 2 = full width
	return center.distance_to(result["position"]) * 2.0

func _world_to_grid(pos: Vector3, cell_size: float) -> Vector3i:
	return Vector3i(
		int(pos.x / cell_size),
		int(pos.y / cell_size),
		int(pos.z / cell_size)
	)

func _get_grid_neighbors(key: Vector3i, graph: Dictionary) -> Array[Vector3i]:
	var nbrs := []
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if dx == 0 and dy == 0 and dz == 0: continue
				var n := key + Vector3i(dx, dy, dz)
				if graph.has(n):
					nbrs.append(n)
	return nbrs
