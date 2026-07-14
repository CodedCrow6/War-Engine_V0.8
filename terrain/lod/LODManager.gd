class_name LODManager
extends Object

# Distance thresholds (world units) for each LOD level.
# LOD 0 = highest detail, increasing index = lower detail.
# @export does NOT work on Object-derived classes (only Node), so this is a plain var.
var lod_distances: Array = [64, 128, 256, 512]

func get_lod_for_distance(dist: float) -> int:
	for i in range(lod_distances.size()):
		if dist < lod_distances[i]:
			return i
	return lod_distances.size() - 1
