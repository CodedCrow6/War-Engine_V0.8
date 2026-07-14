# res://utils/runtime_logger.gd

class_name RuntimeLogger
extends Node

enum LogLevel {MESSAGE, WARNING, ERROR}


@export var enabled: bool = false
@export var output_directory: String = "user://logging_data/"
@export var log_file_prefix: String = "runtime_log"

@export var logging_scenes: Array[Node]

@export var max_log_file_size: float = 1000000.0
@export var echo_to_console: bool = true


var log_file: FileAccess
var output_file_path: String

var line_count: int = 0

var cached_lines: Array[String] = []
var cached_levels: Array[LogLevel] = []

var mutex := Mutex.new()

var active_timers := {}


func _ready() -> void:
	if enabled == false:
		return

	_create_log_directory()

	output_file_path = _generate_log_name()

	log_file = FileAccess.open(output_file_path, FileAccess.WRITE)

	if log_file == null:
		push_error("Runtime Logger failed to open log file.")
		enabled = false
		return

	log_message(self, "========== LOG START ==========")

func _exit_tree() -> void:
	if enabled == false:
		return

	log_message(self, "========== LOG END ==========")

	if log_file:
		log_file.close()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			log_warning(self,"Application close requested.")

		NOTIFICATION_CRASH:
			log_error(self, "Application crash detected.")

func _create_log_directory() -> void:
	DirAccess.make_dir_recursive_absolute(output_directory)

func _generate_log_name() -> String:
	var dt = Time.get_datetime_dict_from_system()

	var timestamp = "%04d_%02d_%02d_%02d_%02d_%02d" % [
		dt.year,
		dt.month,
		dt.day,
		dt.hour,
		dt.minute,
		dt.second
	]

	return output_directory + \
		log_file_prefix + "_" + \
		timestamp + ".txt"

func _get_source_name(source: Object) -> String:
	if source == null:
		return "Unknown"

	if source is Node:
		return source.name

	return source.get_class()

func _stamp_date_time(source: Object, message: String, level: LogLevel) -> String:
	var dt = Time.get_datetime_dict_from_system()

	var timestamp = "%04d-%02d-%02d %02d:%02d:%02d" % [
		dt.year,
		dt.month,
		dt.day,
		dt.hour,
		dt.minute,
		dt.second
	]

	var level_text := ""

	match level:
		LogLevel.MESSAGE:
			level_text = "MESSAGE"

		LogLevel.WARNING:
			level_text = "WARNING"

		LogLevel.ERROR:
			level_text = "ERROR"

	return "[%06d] [%s] [%s] [%s] %s" % [
		line_count,
		timestamp,
		level_text,
		_get_source_name(source),
		message
	]

func log_message(source: Object,message: String) -> void:
	_write_log(source,message,LogLevel.MESSAGE)

func log_warning(source: Object,message: String) -> void:
	_write_log(source,message,LogLevel.WARNING)

func log_error(source: Object,message: String) -> void:
	_write_log(source,message,LogLevel.ERROR)

func _write_log(source: Object, message: String, level: LogLevel) -> void:
	if enabled == false:
		return

	if log_file == null:
		return

	mutex.lock()

	var stamped_message := _stamp_date_time(source, message, level)

	if log_file.get_length() >= max_log_file_size:
		_clear_oldest_logs()

	log_file.seek_end()
	log_file.store_line(stamped_message)

	cached_lines.append(stamped_message)
	cached_levels.append(level)

	line_count += 1

	mutex.unlock()

	if echo_to_console:
		match level:
			LogLevel.MESSAGE:
				print(stamped_message)

			LogLevel.WARNING:
				push_warning(stamped_message)

			LogLevel.ERROR:
				push_error(stamped_message)

func get_line(index: int) -> String:
	if index < 0:
		return ""

	if index >= cached_lines.size():
		return ""

	return cached_lines[index]

func print_all_messages() -> void:
	_print_level(LogLevel.MESSAGE)

func print_all_warnings() -> void:
	_print_level(LogLevel.WARNING)

func print_all_errors() -> void:
	_print_level(LogLevel.ERROR)

func _print_level(level: LogLevel) -> void:
	for i in cached_levels.size():
		if cached_levels[i] == level:
			print(cached_lines[i])

func _clear_oldest_logs() -> void:
	if cached_lines.is_empty():
		return

	cached_lines.pop_front()
	cached_levels.pop_front()

	log_file.close()
	
	log_file = FileAccess.open(output_file_path, FileAccess.WRITE)

	for line in cached_lines:
		log_file.store_line(line)

# --------------------------------------------------
# PERFORMANCE TIMERS
# --------------------------------------------------
func begin_timer(_name: String) -> void:
	active_timers[_name] = Time.get_ticks_usec()

func end_timer(_name: String, source: Object = null) -> void:
	if active_timers.has(_name) == false:
		return

	var elapsed = (Time.get_ticks_usec() - active_timers[name])

	active_timers.erase(name)
	
	log_message(source, "%s took %d us" % [name,elapsed])

# --------------------------------------------------
# FILTERED LOG ACCESS
# --------------------------------------------------
func get_errors() -> Array[String]:
	return _get_level_logs(
		LogLevel.ERROR
	)

func get_warnings() -> Array[String]:
	return _get_level_logs(
		LogLevel.WARNING
	)

func get_messages() -> Array[String]:
	return _get_level_logs(LogLevel.MESSAGE)

func _get_level_logs(level: LogLevel) -> Array[String]:
	var results: Array[String] = []

	for i in cached_levels.size():
		if cached_levels[i] == level:
			results.append(cached_lines[i])

	return results
