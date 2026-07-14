class_name TreeCell
extends Node3D

@export var density: int = 200
@export var mesh_lod0: Mesh
@export var mesh_lod1: Mesh
@export var mesh_lod2: Mesh
@export var mesh_lod3: Mesh

var _multimesh_instance: MultiMeshInstance3D

func _ready():
    _multimesh_instance = MultiMeshInstance3D.new()
    var mm = MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    # Default to highest LOD mesh; LOD switching can be handled by manager later
    mm.mesh = mesh_lod0
    mm.instance_count = density
    _multimesh_instance.multimesh = mm
    add_child(_multimesh_instance)
    _populate()

func _populate():
    var rng = RandomNumberGenerator.new()
    rng.randomize()
    for i in range(density):
        var x = rng.randf_range(-10.0, 10.0)
        var z = rng.randf_range(-10.0, 10.0)
        var tr = Transform3D.IDENTITY
        tr.origin = Vector3(x, 0.0, z)
        _multimesh_instance.multimesh.set_instance_transform(i, tr)
