class_name BuildingPlacer
extends Node3D

@export_category("Configuration")
@export var plot_size: Vector2i = Vector2i(20, 20)
@export var cell_size: float = 50.0

@export_category("Resources")
@export var building_model_library: BuildingModelLibrary

@export_category("Scene")
@export var building_root: Node3D

var grid: Array[Vector2i] = []


func _ready() -> void:
	randomize()

	if building_root == null:
		push_error("BuildingPlacer: Building Root has not been assigned.")
		return

	if building_model_library == null:
		push_error("BuildingPlacer: Building Model Library has not been assigned.")
		return

	if building_model_library.building_array.is_empty():
		push_error("BuildingPlacer: Building Model Library is empty.")
		return

	create_grid()
	place_buildings()


func create_grid() -> void:
	grid.clear()

	for x in range(plot_size.x):
		for y in range(plot_size.y):
			grid.append(Vector2i(x, y))


func place_buildings() -> void:
	for cell in grid:

		var model := random_model()

		if model == null:
			continue

		if model.scene == null:
			continue

		var building := model.scene.instantiate()

		building_root.add_child(building)

		building.position = Vector3(
			cell.x * cell_size,
			0.0,
			cell.y * cell_size
		)


func random_model() -> ModelEntry:
	if building_model_library == null:
		return null

	if building_model_library.building_array.is_empty():
		return null

	return building_model_library.building_array.pick_random()
