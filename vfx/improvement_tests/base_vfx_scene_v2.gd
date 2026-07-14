@tool
class_name VFXScene_V2
extends Node3D

# =========================================================
# Editor / Debug
# =========================================================
@export var editor_preview: bool:
	set(value):
		if Engine.is_editor_hint() and value:
			editor_preview = false
			emit()

# =========================================================
# Core Behavior
# =========================================================
@export var delay: float = 0.0
@export var auto_destroy: bool = false
@export var destroy_after_seconds: float = 0.0

@export var play_on_ready: bool = false

# =========================================================
# Runtime State
# =========================================================
var _modules: Array[Node] = []
var _emitted: bool = false

# =========================================================
# Lifecycle
# =========================================================
func _ready() -> void:
	_cache_modules()
	
	if play_on_ready and not Engine.is_editor_hint():
		emit()

func _cache_modules() -> void:
	_modules.clear()
	
	for child in get_children():
		# Anything that participates in VFX must implement this method
		if child.has_method("vfx_emit"):
			_modules.append(child)

# =========================================================
# Public API
# =========================================================
func emit() -> void:
	if _emitted and auto_destroy:
		return
		
	_emitted = true

	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		
	_dispatch_emit()

	if destroy_after_seconds > 0.0 and not Engine.is_editor_hint():
		_auto_destroy()

# =========================================================
# Core Dispatch
# =========================================================
func _dispatch_emit() -> void:
	# Re-cache in case runtime children were added
	_cache_modules()
	
	for module in _modules:
		if is_instance_valid(module) and module.has_method("vfx_emit"):
			module.vfx_emit()

# =========================================================
# Cleanup
# =========================================================
func _auto_destroy() -> void:
	await get_tree().create_timer(destroy_after_seconds).timeout
	if is_instance_valid(self):
		queue_free()
