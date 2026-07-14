# Helper script to wire up the demo scene components.
extends Node

@onready var manager = get_node("../TerrainManager")
@onready var camera = get_node("../FreeCamera")

func _ready():
    # Assign the free camera as the player for the terrain manager
    manager.player = camera
    manager.chunk_scene = preload("res://terrain/chunk_scene.tscn")
    manager.heightmap_path = "res://terrain/terrain.raw"
    manager.max_height = 100.0
    # After all required properties are set, initialize the manager.
    if manager.has_method("setup"):
        manager.setup()
