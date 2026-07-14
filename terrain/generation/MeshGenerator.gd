class_name MeshGenerator
extends Object

# Generates an ArrayMesh for a terrain chunk at a given LOD.
# LOD determines the vertex step (1 = full resolution, 2 = half, etc.).
static func generate_mesh(coord: Vector2i, chunk_size: int, lod: int, terrain_data) -> ArrayMesh:
	var step := int(pow(2, lod))
	var verts_per_side := int(chunk_size / step) + 1
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# Build vertices and UVs
	for z in range(verts_per_side):
		for x in range(verts_per_side):
			var world_x := coord.x * chunk_size + x * step
			var world_z := coord.y * chunk_size + z * step
			var h = terrain_data.sample_height(world_x, world_z)
			vertices.append(Vector3(world_x, h, world_z))
			uvs.append(Vector2(world_x, world_z) * 0.1)

	# Build indices — counter-clockwise winding when viewed from above (Y+),
	# so normals face upward and the mesh is visible from the top.
	#
	# Quad layout (i0=top-left, i1=top-right, i2=bottom-left, i3=bottom-right):
	#   i0 -- i1
	#   |    / |
	#   i2 -- i3
	for z in range(verts_per_side - 1):
		for x in range(verts_per_side - 1):
			var i0 := z * verts_per_side + x
			var i1 := i0 + 1
			var i2 := i0 + verts_per_side
			var i3 := i2 + 1
			# Upper-left triangle
			indices.append_array([i0, i1, i2])
			# Lower-right triangle
			indices.append_array([i1, i3, i2])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
