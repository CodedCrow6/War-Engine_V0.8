## res://addons/road_generator/nodes/road_path_3d.gd
## RoadPath3D
##
## A Path3D subclass representing one road segment in the editor. Draw the
## curve as you would any Path3D — RoadNetworkGenerator reads the exported
## profile settings below when it bakes this into a mesh.
##
## Two or more RoadPath3D nodes whose endpoints fall within `junction_snap_distance`
## of each other are treated as meeting at a junction; the generator trims each
## road back and fills the gap with junction geometry automatically.
@tool
class_name RoadPath3D
extends Path3D


@export_category("Cross Section")
## Total road width in meters.
@export var width: float = 6.0:
	set(value):
		width = max(0.1, value)

@export_category("Banking")
## How strongly curvature banks the road surface. 0 = flat regardless of curve.
@export_range(0.0, 5.0) var bank_strength: float = 1.0
## Hard clamp on bank angle regardless of curvature.
@export_range(0.0, 45.0) var max_bank_degrees: float = 12.0

@export_category("Mesh")
## World-space length (meters) that one full UV tile spans along the road.
@export var uv_tile_length: float = 4.0
## Distance between sampled cross-sections. Lower = smoother curves, more tris.
@export_range(0.1, 5.0) var sample_step: float = 1.0
@export var material: Material

@export_category("Junctions")
## Endpoints within this distance of each other are merged into one junction.
@export_range(0.1, 10.0) var junction_snap_distance: float = 1.0
## How far back from the junction center this road gets trimmed to make room
## for junction geometry. Leave at 0 to auto-derive from `width`.
@export var junction_trim_override: float = 0.0

@export_category("Collision")
@export var generate_collision: bool = true
