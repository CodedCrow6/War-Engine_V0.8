class_name TerrainData
extends Object

# Abstract base class for terrain data sources.
# Subclasses must implement the sampling methods.

func sample_height(_x: float, _z: float) -> float:
    push_error("sample_height not implemented in TerrainData subclass")
    return 0.0

func sample_splat(_x: float, _z: float) -> Color:
    push_error("sample_splat not implemented in TerrainData subclass")
    return Color(0, 0, 0, 0)

func sample_grass(_x: float, _z: float) -> float:
    push_error("sample_grass not implemented in TerrainData subclass")
    return 0.0

func sample_object(_x: float, _z: float) -> int:
    push_error("sample_object not implemented in TerrainData subclass")
    return 0
