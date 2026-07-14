# simulation_manager.gd
class_name SimulationManager
extends Node

var sim_data: Dictionary
const SAVE_PATH = "user://simulation_state.json"

func _ready():
	load_simulation()

func load_simulation():
	if FileAccess.file_exists(SAVE_PATH):
		var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
		sim_data = JSON.parse_string(file.get_as_text())
		file.close()
	else:
		initialize_new_simulation()

func save_simulation():
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(sim_data, "\t"))
	file.close()

func initialize_new_simulation():
	sim_data = {
		"time_system": {
			"start_date": "2000-01-01T00:00:00Z",
			"current_simulation_time": "2000-01-01T00:00:00Z",
			"time_scale_ratio": 1800.0,
			"is_paused": false
		},
		"factions": {},
		"campaign_progress": {"narrative_flags": {}}
	}
	save_simulation()

func advance_time(delta: float):
	if sim_data["time_system"]["is_paused"]:
		return
	
	var ratio = sim_data["time_system"]["time_scale_ratio"]
	var game_seconds_passed = delta * ratio
	
	# Update total elapsed
	sim_data["time_system"]["total_elapsed_real_seconds"] += delta
	
	# Note: For robust date handling, consider using a custom Date class 
	# or converting to Unix timestamps for easier addition.
	print("Simulation advanced by ", game_seconds_passed, " game seconds.")
