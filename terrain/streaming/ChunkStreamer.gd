class_name ChunkStreamer
extends Object

# Handles determining which chunks need to be loaded/unloaded based on player position.

const TerrainJob = preload("res://terrain/streaming/TerrainJob.gd")

var manager: Object = null
var player: Node3D = null
var chunk_size: int = 64
var view_distance: int = 4
var collision_distance: int = 2

# Called by TerrainManager during setup.
func setup(
	_manager: Object,
	_player: Node3D,
	_chunk_size: int,
	_view_distance: int,
	_collision_distance: int
) -> void:
	manager = _manager
	player = _player
	chunk_size = _chunk_size
	view_distance = _view_distance
	collision_distance = _collision_distance

# Determine which chunks are needed around the player and enqueue jobs for any that
# are not already loaded or in flight.
func update_needed_chunks() -> void:
	if player == null or manager == null:
		return

	var origin: Vector3 = player.global_transform.origin
	# Convert world position to chunk coordinates of the chunk the player is in.
	var center_cx: int = int(floor(origin.x / chunk_size))
	var center_cz: int = int(floor(origin.z / chunk_size))

	for dz in range(-view_distance, view_distance + 1):
		for dx in range(-view_distance, view_distance + 1):
			var cx: int = center_cx + dx
			var cz: int = center_cz + dz
			var coord := Vector2i(cx, cz)

			# Skip if this chunk already exists or is already being worked on.
			if manager._chunks.has(coord):
				continue
			if manager._chunk_states.has(coord):
				var state = manager._chunk_states[coord]
				if state == ChunkState.QUEUED or state == ChunkState.GENERATING:
					continue

			# Determine LOD from distance (in chunk units).
			var dist_chunks: float = Vector2(dx, dz).length()
			var world_dist: float = dist_chunks * chunk_size
			var lod: int = manager._lod_manager.get_lod_for_distance(world_dist)
			var need_col: bool = dist_chunks <= collision_distance

			var job := TerrainJob.new(coord, lod, need_col)
			manager._queue.enqueue(job)
			manager._chunk_states[coord] = ChunkState.QUEUED

# Process chunk unloads: remove chunks that are beyond view_distance.
func process_unloads(max_unloads: int) -> void:
	if player == null or manager == null:
		return

	var origin: Vector3 = player.global_transform.origin
	var center_cx: int = int(floor(origin.x / chunk_size))
	var center_cz: int = int(floor(origin.z / chunk_size))

	var unloads: int = 0
	# Collect coords to remove so we don't modify the dict while iterating.
	var to_remove: Array[Vector2i] = []

	for coord in manager._chunks.keys():
		var dx: int = coord.x - center_cx
		var dz: int = coord.y - center_cz
		var dist_chunks: float = Vector2(dx, dz).length()
		# Add a small hysteresis (+1) so chunks on the boundary don't thrash.
		if dist_chunks > view_distance + 1:
			to_remove.append(coord)
			unloads += 1
			if unloads >= max_unloads:
				break

	for coord in to_remove:
		var chunk = manager._chunks[coord]
		if is_instance_valid(chunk):
			chunk.queue_free()
		manager._chunks.erase(coord)
		manager._chunk_states.erase(coord)

# Called after a chunk finishes generating; can be used to re-evaluate neighbors.
func update_neighbors(_coord: Vector2i) -> void:
	# No neighbor stitching yet — CrackFixer is the future home for this.
	pass
