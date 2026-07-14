class_name NormalGenerator
extends Object

# Computes per‑vertex normals for a chunk using height sampling from a TerrainData instance.
# Samples neighboring heights (including one texel outside the chunk) to ensure continuity across chunk borders.
static func compute_normals(coord: Vector2i, chunk_size: int, terrain_data) -> PackedVector3Array:
    var normals: PackedVector3Array = PackedVector3Array()
    normals.resize((chunk_size + 1) * (chunk_size + 1))
    for z in range(chunk_size + 1):
        for x in range(chunk_size + 1):
            var world_x = coord.x * chunk_size + x
            var world_z = coord.y * chunk_size + z
            var hL = terrain_data.sample_height(world_x - 1, world_z)
            var hR = terrain_data.sample_height(world_x + 1, world_z)
            var hD = terrain_data.sample_height(world_x, world_z - 1)
            var hU = terrain_data.sample_height(world_x, world_z + 1)
            var normal = Vector3(hL - hR, 2.0, hD - hU).normalized()
            normals[z * (chunk_size + 1) + x] = normal
    return normals
