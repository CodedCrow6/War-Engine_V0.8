## res://addons/road_generator/generation/road_junction_builder.gd
## RoadJunctionBuilder
##
## Builds a flat fan-triangulated patch that fills the gap between the
## trimmed ends of every road meeting at a junction. This is a deliberately
## simple MVP approach — it works well for typical T/Y/X junctions of
## similar-width roads, but doesn't yet handle very uneven elevations
## between connecting roads or highly acute merge angles gracefully.
class_name RoadJunctionBuilder
extends RefCounted


static func build(center: Vector3, edges: Array) -> Array:
	if edges.size() < 2:
		return []

	# Collect the two outer corner points from every connecting road edge,
	# then sort all of them by angle around the junction center so the fan
	# triangulates into a non-self-intersecting polygon.
	var corners: Array = []
	for edge in edges:
		corners.append(edge.left)
		corners.append(edge.right)

	corners.sort_custom(func(a, b):
		var angle_a := Vector2(a.x - center.x, a.z - center.z).angle()
		var angle_b := Vector2(b.x - center.x, b.z - center.z).angle()
		return angle_a < angle_b
	)

	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	verts.append(center)
	normals.append(Vector3.UP)
	uvs.append(Vector2(0.5, 0.5))

	for corner in corners:
		verts.append(corner)
		normals.append(Vector3.UP)
		var uv := Vector2(corner.x - center.x, corner.z - center.z) * 0.1 + Vector2(0.5, 0.5)
		uvs.append(uv)

	for i in range(1, corners.size()):
		indices.append(0)
		indices.append(i)
		indices.append(i + 1)
	# Close the fan back to the first corner.
	indices.append(0)
	indices.append(corners.size())
	indices.append(1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
