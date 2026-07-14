## res://addons/road_generator/generation/road_mesh_builder.gd
## RoadMeshBuilder
##
## Pure geometry utility: samples a Curve3D at regular arc-length steps and
## builds a flat, optionally-banked ribbon mesh between an optional trim-in
## and trim-out distance (used to leave room for junction geometry).
## Stateless — call build() and use the returned SegmentMesh.
class_name RoadMeshBuilder
extends RefCounted


## Result of building one road segment. `start_edge` / `end_edge` are handed
## to RoadJunctionBuilder so junction geometry can weld flush against them.
class SegmentMesh:
	var arrays: Array = []          # Mesh.ARRAY_* formatted, ready for ArrayMesh
	var start_edge: EdgeInfo
	var end_edge: EdgeInfo


## One trimmed end of a road ribbon, in the curve owner's local space.
class EdgeInfo:
	var center: Vector3
	var left: Vector3
	var right: Vector3
	var forward: Vector3   # points outward, away from the road body


static func build(curve: Curve3D, width: float, bank_strength: float,
		max_bank_degrees: float, uv_tile_length: float, sample_step: float,
		trim_start: float, trim_end: float) -> SegmentMesh:

	var result := SegmentMesh.new()
	var total_length := curve.get_baked_length()

	var usable_start := clampf(trim_start, 0.0, total_length)
	var usable_end := clampf(total_length - trim_end, 0.0, total_length)

	if usable_end - usable_start < sample_step:
		# Road too short after trimming (tiny stub between two junctions) —
		# return an empty mesh; the junction geometry covers this gap instead.
		return result

	var offsets: Array[float] = []
	var offset := usable_start
	while offset < usable_end:
		offsets.append(offset)
		offset += sample_step
	offsets.append(usable_end)

	var lefts: Array[Vector3] = []
	var rights: Array[Vector3] = []
	var uvs_y: Array[float] = []

	var prev_forward := Vector3.FORWARD
	var accumulated_length := 0.0
	var max_bank_rad := deg_to_rad(max_bank_degrees)

	for i in offsets.size():
		var t := curve.sample_baked_with_rotation(offsets[i], false, false)
		var pos := t.origin
		var forward := -t.basis.z.normalized()
		var up := t.basis.y.normalized()

		if i > 0:
			accumulated_length += offsets[i] - offsets[i - 1]

		# Bank angle derived from heading change between consecutive samples.
		var bank_rad := 0.0
		if i > 0:
			var heading_delta := prev_forward.signed_angle_to(forward, up)
			var step_len := max(offsets[i] - offsets[i - 1], 0.001)
			bank_rad = clampf(-heading_delta / step_len * bank_strength, -max_bank_rad, max_bank_rad)

		var right := up.cross(forward).normalized()
		var banked_right := right.rotated(forward, bank_rad)
		var banked_up := up.rotated(forward, bank_rad)

		var half_width := width * 0.5
		lefts.append(pos - banked_right * half_width)
		rights.append(pos + banked_right * half_width)
		uvs_y.append(accumulated_length / max(uv_tile_length, 0.01))

		if i == 0:
			var start_forward := -forward
			result.start_edge = _make_edge(pos, lefts[0], rights[0], start_forward)
		if i == offsets.size() - 1:
			result.end_edge = _make_edge(pos, lefts[i], rights[i], forward)

		prev_forward = forward

	result.arrays = _build_ribbon_arrays(lefts, rights, uvs_y)
	return result


static func _make_edge(center: Vector3, left: Vector3, right: Vector3, forward: Vector3) -> EdgeInfo:
	var edge := EdgeInfo.new()
	edge.center = center
	edge.left = left
	edge.right = right
	edge.forward = forward
	return edge


static func _build_ribbon_arrays(lefts: Array[Vector3], rights: Array[Vector3],
		uvs_y: Array[float]) -> Array:

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	for i in lefts.size():
		verts.append(lefts[i])
		verts.append(rights[i])
		uvs.append(Vector2(0.0, uvs_y[i]))
		uvs.append(Vector2(1.0, uvs_y[i]))

	for i in lefts.size() - 1:
		var base := i * 2
		# Two triangles per quad, wound for an upward-facing normal.
		indices.append(base + 0)
		indices.append(base + 1)
		indices.append(base + 2)

		indices.append(base + 2)
		indices.append(base + 1)
		indices.append(base + 3)

	normals.resize(verts.size())
	for i in range(0, verts.size() - 2, 2):
		var a := verts[i]
		var b := verts[i + 1]
		var c := verts[min(i + 2, verts.size() - 1)]
		var n := (b - a).cross(c - a).normalized()
		if n == Vector3.ZERO:
			n = Vector3.UP
		normals[i] = n
		normals[i + 1] = n

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
