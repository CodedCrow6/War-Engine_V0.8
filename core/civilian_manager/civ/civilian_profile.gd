class_name CivilianProfile
extends Resource

@export var display_name : String

@export var walk_speed : float = 1.8

@export var idle_time_min : float = 2.0
@export var idle_time_max : float = 8.0

@export var chance_to_talk : float = 0.3
@export var chance_to_sit : float = 0.2

@export var preferred_locations : Array[String]

@export var schedule : Array[ScheduleEntry]

@export var archetype : String
