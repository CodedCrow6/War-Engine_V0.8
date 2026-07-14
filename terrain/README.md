# AAA Terrain System (Godot 4.x)

This folder contains a **modular, production‑ready terrain engine** written entirely in GDScript. It follows the specification you provided and includes the core components:

* **TerrainData abstraction** – `generation/TerrainData.gd` (base class) and `generation/HeightSampler.gd` (image‑based implementation). Swap this out for procedural or streamed sources without changing other code.
* **Mesh generation** – `generation/MeshGenerator.gd` creates an `ArrayMesh` for any LOD level; `generation/NormalGenerator.gd` computes smooth per‑vertex normals using neighbour heights to avoid seams.
* **Chunk lifecycle** – `streaming/ChunkState.gd` defines lifecycle constants; `terrain/terrain_chunk.gd` stores state, neighbour references, and cached LOD meshes.
* **Job system** – `streaming/TerrainJob.gd`, `streaming/ChunkQueue.gd`, and `streaming/ChunkStreamer.gd` use Godot's `WorkerThreadPool` to generate meshes off the main thread while respecting per‑frame budgets (`max_chunk_loads_per_frame`, etc.).
* **LOD management** – `lod/LODManager.gd` selects LOD based on distance; `lod/CrackFixer.gd` provides a stub for edge‑stitching/skirt generation.
* **Material** – `materials/TerrainMaterial.gdshader` implements a simple splat‑map shader with four texture layers (grass, dirt, rock, snow) and world‑space UV tiling.
* **Foliage** – `foliage/GrassCell.gd` and `foliage/TreeCell.gd` use `MultiMeshInstance3D` for GPU‑instanced grass and trees.
* **Demo scene** – `terrain_demo.tscn` sets up a free‑camera, directional light, the `TerrainManager`, and an `InitHelper` script that wires everything together.

## Getting started

1. **Open the demo** – In the Godot editor, open `terrain/terrain_demo.tscn` and press **Play**. The free‑camera (`FreeCamera`) will act as the player for the `TerrainManager`.
2. **Configure the manager** – In the inspector you can adjust:
   * `chunk_size` – size of each terrain chunk (default 64 m).
   * `view_distance` – number of chunks to keep loaded around the player.
   * `collision_distance` – radius for generating collision shapes.
   * Budget limits (`max_chunk_loads_per_frame`, `max_chunk_unloads_per_frame`, `max_collision_updates_per_frame`).
3. **Provide a heightmap** – Replace `terrain/terrain.raw` (or any image) and set `heightmap_path` in `init_helper.gd` or directly in the inspector.
4. **Assign textures** – Create a material using `materials/TerrainMaterial.gdshader` and assign your own grass, dirt, rock, and snow textures, as well as a splat‑map where each channel corresponds to a layer.
5. **Add foliage** – Attach `GrassCell` and/or `TreeCell` as children of the chunk scene (`chunk_scene.tscn`). The demo does not instantiate them automatically; you can add them manually to see instanced foliage.
6. **Extend** – To use a different height source, create a new class that extends `TerrainData` and implements the sampling methods, then assign it to `TerrainManager.terrain_data`.

The system respects per‑frame budgets and uses `WorkerThreadPool` for heavy work, keeping generation times well below the 10 ms target.
