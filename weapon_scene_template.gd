## weapon_scene_template.gd
## Canonical description of the weapon scene hierarchy.
## Consumed by WeaponFactory to build and save a .tscn from a WeaponData resource.
##
## LEGEND
##   "type"       – Godot node class name
##   "parent"     – dot-separated path from root (null = root itself)
##   "asset_key"  – maps to a WeaponData property; factory loads/assigns this at build time
##   "properties" – static properties written verbatim onto the node
##   "children"   – inline child nodes (used for logical grouping, not a Godot feature)

extends RefCounted
const WEAPON_SCENE_TEMPLATE : Array[Dictionary] = [

	# ── ROOT ──────────────────────────────────────────────────────────────────
	{
		"name":       "Weapon",           # renamed at build time to e.g. "wp_ak74"
		"type":       "Node3D",
		"parent":     null,               # this IS the root
		"script":     true,               # factory attaches the weapon .gd script here
		"properties": {
			# Populated by factory from WeaponData at build time:
			#   base_position, fire_time, animation_tree, fire_sound_fx_player,
			#   muzzle, projectile_scene, muzzle_flash_scene, fire_sound_array
		}
	},

	# ── ARMATURE  (holds the skinned mesh + skeleton) ─────────────────────────
	{
		"name":       "Armature",
		"type":       "Node3D",
		"parent":     ".",
		"properties": {}
	},

	# ── SKELETON ──────────────────────────────────────────────────────────────
	# Loaded from the weapon GLB; factory imports and re-parents automatically.
	{
		"name":       "Skeleton3D",
		"type":       "Skeleton3D",
		"parent":     "Armature",
		"asset_key":  "model_path",       # GLB is loaded; its Skeleton3D is extracted here
		"properties": {}
	},

	# ── MESH INSTANCES (children of Skeleton3D) ───────────────────────────────
	# All meshes come from the imported GLB. The factory finds them by scanning
	# the imported scene and re-parenting them under Armature/Skeleton3D.
	{
		"name":       "MS_Arms",
		"type":       "MeshInstance3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {
			# surface_material_override/0 → PlayerArmsMaterial  (shared, set by factory)
			# surface_material_override/1 → PlayerGloveMaterial (shared, set by factory)
		}
	},
	{
		"name":       "MS_Weapon_Body",   # renamed at build time to match weapon name
		"type":       "MeshInstance3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {
			# Albedo + Normal textures assigned by factory from WeaponData.texture_paths
		}
	},
	{
		"name":       "MS_Weapon_Ejector",
		"type":       "MeshInstance3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {}
	},
	{
		"name":       "MS_Weapon_Magazine",
		"type":       "MeshInstance3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {}
	},
	{
		"name":       "MS_Weapon_Selector",
		"type":       "MeshInstance3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {}
	},
	{
		"name":       "MS_Weapon_Sights",
		"type":       "MeshInstance3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {}
	},
	{
		"name":       "MS_Weapon_Slide",
		"type":       "MeshInstance3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {}
	},

	# ── BONE ATTACHMENTS (children of Skeleton3D) ─────────────────────────────
	{
		"name":       "MuzzleAttachment",
		"type":       "BoneAttachment3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {
			"bone_name": "Weapon_Body",   # overridden at build time to match GLB bone name
			"bone_idx":  0
		}
	},
	{
		"name":       "Muzzle",           # NodePath referenced by root script
		"type":       "Node3D",
		"parent":     "Armature/Skeleton3D/MuzzleAttachment",
		"properties": {}
	},
	{
		"name":       "ScopeAttachment",
		"type":       "BoneAttachment3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {
			"bone_name": "Weapon_Body",
			"bone_idx":  0
		}
	},
	{
		"name":       "SideRailAttachment",
		"type":       "BoneAttachment3D",
		"parent":     "Armature/Skeleton3D",
		"properties": {
			"bone_name": "Weapon_Body",
			"bone_idx":  0
		}
	},

	# ── ANIMATION ─────────────────────────────────────────────────────────────
	{
		"name":       "AnimationPlayer",
		"type":       "AnimationPlayer",
		"parent":     ".",
		"properties": {}                  # AnimationLibrary populated from GLB import
	},
	{
		"name":       "AnimationTree",
		"type":       "AnimationTree",
		"parent":     ".",
		"properties": {
			"deterministic":              false,
			"advance_expression_base_node": "..",
			"anim_player":               "../AnimationPlayer"
			# tree_root StateMachine is built separately by factory
		}
	},

	# ── AUDIO ─────────────────────────────────────────────────────────────────
	# FireSoundPlayer uses an AudioStreamRandomizer fed from WeaponData.fire_sound_paths[]
	{
		"name":       "FireSoundPlayer",
		"type":       "AudioStreamPlayer3D",
		"parent":     ".",
		"asset_key":  "fire_sound_paths", # array → wrapped in AudioStreamRandomizer by factory
		"properties": {
			"max_db":         4.848,
			"max_distance":   621.19,
			"max_polyphony":  5,
			"bus":            "PlayerFireSounds"
		}
	},
	{
		"name":       "ReloadSoundPlayer",
		"type":       "AudioStreamPlayer3D",
		"parent":     ".",
		"asset_key":  "reload_sound_path",
		"properties": {
			"bus": "PlayerWeaponSounds"
		}
	},
	{
		"name":       "ChargeSoundPlayer",
		"type":       "AudioStreamPlayer3D",
		"parent":     ".",
		"asset_key":  "charge_sound_path",
		"properties": {
			"bus": "PlayerWeaponSounds"
		}
	},
	{
		"name":       "DetachMagSoundPlayer",
		"type":       "AudioStreamPlayer3D",
		"parent":     ".",
		"asset_key":  "detach_mag_sound_path",
		"properties": {
			"bus": "PlayerWeaponSounds"
		}
	},
	{
		"name":       "CheckMagSoundPlayer",
		"type":       "AudioStreamPlayer3D",
		"parent":     ".",
		"asset_key":  "check_mag_sound_path",
		"properties": {
			"bus": "PlayerWeaponSounds"
		}
	},
]


## ─────────────────────────────────────────────────────────────────────────────
## NODE PATH REFERENCES
## These are the NodePaths the root weapon script expects to find.
## The factory assigns them as exported variables after building the tree.
## ─────────────────────────────────────────────────────────────────────────────
const WEAPON_NODE_PATHS : Dictionary = {
	"animation_tree":       "AnimationTree",
	"fire_sound_fx_player": "FireSoundPlayer",
	"muzzle":               "Armature/Skeleton3D/MuzzleAttachment/Muzzle",
}


## ─────────────────────────────────────────────────────────────────────────────
## ASSET KEY → WeaponData PROPERTY MAPPING
## Tells the factory which WeaponData field satisfies each asset_key above.
## ─────────────────────────────────────────────────────────────────────────────
const ASSET_KEY_MAP : Dictionary = {
	"model_path":           "model_path",
	"fire_sound_paths":     "fire_sound_path",    # factory wraps in AudioStreamRandomizer
	"reload_sound_path":    "reload_sound_path",
	"charge_sound_path":    "charge_sound_path",
	"detach_mag_sound_path":"detach_mag_sound_path",
	"check_mag_sound_path": "check_mag_sound_path",
	"muzzle_flash_scene":   "muzzle_flash_scene",
	"projectile_scene":     "projectile_scene",
}
