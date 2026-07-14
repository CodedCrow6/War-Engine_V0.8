class_name SaveUtil
extends RefCounted

static func vec3_to_arr(v: Vector3) -> Array:
	return [v.x, v.y, v.z]

static func arr_to_vec3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func transform_to_dict(t: Transform3D) -> Dictionary:
	return {
		"pos": vec3_to_arr(t.origin),
		"rot": vec3_to_arr(t.basis.get_euler()),
	}

static func dict_to_transform(d: Dictionary) -> Transform3D:
	var t := Transform3D()
	t.origin = arr_to_vec3(d["pos"])
	t.basis = Basis.from_euler(arr_to_vec3(d["rot"]))
	return t
