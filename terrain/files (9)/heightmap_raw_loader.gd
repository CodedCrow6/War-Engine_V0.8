## heightmap_raw_loader.gd
## Loads a Unity Terrain "Export Raw" heightmap into a normalized
## (0.0 - 1.0) height array.
##
## Unity writes a flat array of unsigned 16-bit samples, row-major,
## starting from one corner of the terrain. Byte order depends on the
## platform preset chosen at export time:
##   "Windows"/"PC" -> little-endian (big_endian = false)
##   "Mac"          -> big-endian    (big_endian = true)
##
## The resolution you pass in MUST match Unity's Terrain ->
## "Heightmap Resolution" setting (e.g. 513, 1025, 2049, 4097 - Unity
## always uses 2^n + 1). If it doesn't match, you'll get a warning and
## a garbled/skewed result.
class_name HeightmapRawLoader
extends RefCounted

## Reads the raw file and returns a row-major PackedFloat32Array of
## normalized heights (0.0 - 1.0), sized width * height.
static func load_raw(path: String, width: int, height: int, big_endian: bool = false) -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	heights.resize(width * height)

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("HeightmapRawLoader: could not open '%s' (error %s)" % [path, FileAccess.get_open_error()])
		return heights

	var expected_bytes := width * height * 2
	var file_len := file.get_length()
	if file_len != expected_bytes:
		push_warning(
			"HeightmapRawLoader: expected %d bytes for a %dx%d 16-bit raw, file is %d bytes. Your resolution or bit depth doesn't match the export." \
			% [expected_bytes, width, height, file_len]
		)

	file.big_endian = big_endian

	var count := mini(width * height, int(file_len / 2))
	for i in count:
		var sample := file.get_16() # unsigned 16-bit
		heights[i] = float(sample) / 65535.0

	file.close()
	return heights

## Flips the data along X and/or Z. Useful because Unity -> Godot
## imports commonly come out mirrored or rotated depending on axis
## conventions; cheaper to toggle this than re-export from Unity.
static func flip(data: PackedFloat32Array, width: int, height: int, flip_x: bool, flip_z: bool) -> PackedFloat32Array:
	if not flip_x and not flip_z:
		return data

	var out := PackedFloat32Array()
	out.resize(data.size())
	for z in height:
		var sz := (height - 1 - z) if flip_z else z
		for x in width:
			var sx := (width - 1 - x) if flip_x else x
			out[z * width + x] = data[sz * width + sx]
	return out
