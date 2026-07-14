class_name HeightSampler
extends "res://terrain/generation/TerrainData.gd"

# NOTE: @export only works on Node-derived classes.
# These are plain vars; TerrainManager sets them via the constructor.
var heightmap_path: String = ""
var max_height: float = 100.0

var _image: Image = null

# Accept both path and max_height so TerrainManager can pass its own max_height value.
func _init(path: String = "", _max_height: float = 100.0) -> void:
	if path != "":
		heightmap_path = path
	max_height = _max_height
	if heightmap_path != "":
		_load_image()

func _load_image() -> void:
	# Attempt to load the heightmap. On failure, fall back to a flat 2×2 placeholder
	# so the rest of the system can continue running without crashing.
	var file = FileAccess.open(heightmap_path, FileAccess.READ)
	if file:
		file.close()
		_image = Image.load_from_file(heightmap_path)
		if _image:
			_image.convert(Image.FORMAT_RF)
		else:
			push_error("HeightSampler: Failed to load heightmap image: %s" % heightmap_path)
			_image = Image.create(2, 2, false, Image.FORMAT_RF)
	else:
		push_error("HeightSampler: Heightmap file not found: %s" % heightmap_path)
		_image = Image.create(2, 2, false, Image.FORMAT_RF)

func sample_height(x: float, z: float) -> float:
	if _image == null:
		return 0.0
	var width: int = _image.get_width()
	var height: int = _image.get_height()
	var fx: float = x
	var fz: float = z
	var x0: int = int(floor(fx))
	var z0: int = int(floor(fz))
	var x1: int = x0 + 1
	var z1: int = z0 + 1
	var sx: float = fx - x0
	var sz: float = fz - z0
	x0 = clamp(x0, 0, width - 1)
	z0 = clamp(z0, 0, height - 1)
	x1 = clamp(x1, 0, width - 1)
	z1 = clamp(z1, 0, height - 1)
	var h00: float = _image.get_pixel(x0, z0).r
	var h10: float = _image.get_pixel(x1, z0).r
	var h01: float = _image.get_pixel(x0, z1).r
	var h11: float = _image.get_pixel(x1, z1).r
	var hx0: float = lerp(h00, h10, sx)
	var hx1: float = lerp(h01, h11, sx)
	return lerp(hx0, hx1, sz) * max_height
