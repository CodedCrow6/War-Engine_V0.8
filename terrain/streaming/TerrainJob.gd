class_name TerrainJob
extends Object

var coord: Vector2i
var lod: int
var need_collision: bool = false
var result: Dictionary = {}

func _init(_coord: Vector2i, _lod: int, _need_collision: bool = false) -> void:
    coord = _coord
    lod = _lod
    need_collision = _need_collision
