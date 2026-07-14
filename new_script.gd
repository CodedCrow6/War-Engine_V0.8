@tool
class_name IntervalAnalyser
extends Node3D

var results: Array[float]
var input_array: Array[float]
@export var root_road_segment: Node3D


func _run() -> void:
	get_input_array()
	run_array()
	var ave = get_average()
	print(ave)

func get_input_array() -> void:
	if root_road_segment:
		var segments = root_road_segment.get_children()
		for s in segments:
			input_array.append(s.global_position.z)

func run_array() -> void:
	var diff
	for i in range(input_array.size() -1):
		diff = input_array[i] - input_array[i + 1]
		results.append(diff)
		
func get_average() -> float:
	var total: float = 0.0
	for i in range(results.size()):
		total += results[i]
	var num_results = results.size()
	var average = total / num_results
	return average
		
	
