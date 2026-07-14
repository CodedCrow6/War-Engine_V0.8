@tool
extends Control

# ─────────────────────────────────────────────
#  NODE REFERENCES  –  Assets
# ─────────────────────────────────────────────
@onready var btn_model        : Button   = %WeaponModelBrowseButton
@onready var line_model       : LineEdit = %ModelLineEdit

@onready var btn_icon         : Button   = %WeaponIconBrowseButton
@onready var line_icon        : LineEdit = %IconLineEdit

@onready var btn_fire         : Button   = %WeaponFireSoundButton
@onready var line_fire        : LineEdit = %FireLineEdit

@onready var btn_reload       : Button   = %WeaponReloadSoundButton
@onready var line_reload      : LineEdit = %ReloadLineEdit

@onready var btn_detach       : Button   = %WeaponDetachMagazineSoundButton
@onready var line_detach      : LineEdit = %DetachLineEdit

@onready var btn_check        : Button   = %WeaponCheckMagazineSoundButton
@onready var line_check       : LineEdit = %CheckLineEdit

@onready var btn_charge       : Button   = %WeaponChargeSoundButton
@onready var line_charge      : LineEdit = %ChargeLineEdit

# ─────────────────────────────────────────────
#  NODE REFERENCES  –  Properties
# ─────────────────────────────────────────────
@onready var line_name        : LineEdit = %NameLineEdit
@onready var line_weight      : LineEdit = %WeightLineEdit
@onready var text_description : TextEdit = %DescriptionLineEdit

# ─────────────────────────────────────────────
#  NODE REFERENCES  –  Scenes
# ─────────────────────────────────────────────
@onready var btn_muzzle       : Button   = %MuzzleFlashSceneButton
@onready var line_muzzle      : LineEdit = %MuzzleFlashLineEdit

@onready var btn_projectile   : Button   = %ProjectileSceneBrowseButton
@onready var line_projectile  : LineEdit = %ProjectileLineEdit

# ─────────────────────────────────────────────
#  NODE REFERENCES  –  Output / Actions
# ─────────────────────────────────────────────
@onready var line_output      : LineEdit = %OutputPathLineEdit
@onready var btn_confirm      : Button   = %ConfirmBtn
@onready var btn_cancel       : Button   = %CancelBtn

# ─────────────────────────────────────────────
#  SHARED FILE DIALOG
# ─────────────────────────────────────────────
var _file_dialog : FileDialog
var _active_line : LineEdit  # which LineEdit receives the chosen path


func _ready() -> void:
	_build_file_dialog()
	_connect_browse_buttons()
	_connect_actions()


# ── Build one shared FileDialog and add it as a child ──────────────────────
func _build_file_dialog() -> void:
	_file_dialog = FileDialog.new()
	_file_dialog.access        = FileDialog.ACCESS_RESOURCES
	_file_dialog.file_mode     = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.title         = "Select Asset"
	_file_dialog.size          = Vector2i(900, 600)
	add_child(_file_dialog)
	_file_dialog.file_selected.connect(_on_file_selected)


# ── Wire every Browse button ────────────────────────────────────────────────
func _connect_browse_buttons() -> void:
	# Asset filters
	var mesh_filter   := ["*.glb,*.gltf,*.obj,*.fbx ; 3D Mesh Files"]
	var image_filter  := ["*.png,*.jpg,*.jpeg,*.webp,*.svg ; Image Files"]
	var audio_filter  := ["*.ogg,*.wav,*.mp3 ; Audio Files"]
	var scene_filter  := ["*.tscn ; Godot Scene Files"]

	_bind_browse(btn_model,      line_model,      mesh_filter,  "Select Weapon Model")
	_bind_browse(btn_icon,       line_icon,       image_filter, "Select Weapon Icon")
	_bind_browse(btn_fire,       line_fire,       audio_filter, "Select Fire Sound")
	_bind_browse(btn_reload,     line_reload,     audio_filter, "Select Reload Sound")
	_bind_browse(btn_detach,     line_detach,     audio_filter, "Select Detach Magazine Sound")
	_bind_browse(btn_check,      line_check,      audio_filter, "Select Check Magazine Sound")
	_bind_browse(btn_charge,     line_charge,     audio_filter, "Select Charge Sound")
	_bind_browse(btn_muzzle,     line_muzzle,     scene_filter, "Select Muzzle Flash Scene")
	_bind_browse(btn_projectile, line_projectile, scene_filter, "Select Projectile Scene")


func _bind_browse(btn: Button, line: LineEdit, filters: Array, title: String) -> void:
	btn.pressed.connect(func():
		_active_line = line
		_file_dialog.clear_filters()
		for f in filters:
			_file_dialog.add_filter(f)
		_file_dialog.title = title
		_file_dialog.popup_centered()
	)


func _on_file_selected(path: String) -> void:
	if _active_line:
		_active_line.text = path
		_active_line = null


# ── Confirm / Cancel ────────────────────────────────────────────────────────
func _connect_actions() -> void:
	btn_confirm.pressed.connect(_on_confirm_pressed)
	btn_cancel.pressed.connect(_on_cancel_pressed)


# ─────────────────────────────────────────────
#  VALIDATION
# ─────────────────────────────────────────────
const _REQUIRED : Array[Dictionary] = [
	# { label, getter }  – label shown in the error popup
	{ "label": "Weapon Model Path",      "line": "line_model"       },
	{ "label": "Weapon Icon",            "line": "line_icon"        },
	{ "label": "Weapon Fire Sound",      "line": "line_fire"        },
	{ "label": "Weapon Reload Sound",    "line": "line_reload"      },
	{ "label": "Detach Magazine Sound",  "line": "line_detach"      },
	{ "label": "Check Magazine Sound",   "line": "line_check"       },
	{ "label": "Weapon Charge Sound",    "line": "line_charge"      },
	{ "label": "Weapon Name",            "line": "line_name"        },
	{ "label": "Muzzle Flash Scene",     "line": "line_muzzle"      },
	{ "label": "Projectile Scene",       "line": "line_projectile"  },
	{ "label": "Output File Name",       "line": "line_output"      },
]


func _validate() -> String:
	# Returns "" if valid, or an error message listing missing fields.
	var missing : PackedStringArray = []

	for entry in _REQUIRED:
		var node : LineEdit = get(entry["line"])
		if node == null or node.text.strip_edges() == "":
			missing.append(entry["label"])

	# Weight is optional (can be 0), but must be a valid number if filled.
	var w := line_weight.text.strip_edges()
	if w != "" and not w.is_valid_float():
		return "Weapon Weight must be a number (e.g. 3.5)."

	if missing.size() > 0:
		return "Please fill in the following fields before confirming:\n• " \
			   + "\n• ".join(missing)

	return ""


# ─────────────────────────────────────────────
#  CONFIRM  –  validate then generate
# ─────────────────────────────────────────────
func _on_confirm_pressed() -> void:
	var err := _validate()
	if err != "":
		_show_error(err)
		return

	var result := _generate_weapon_resource()
	if result == OK:
		_show_info("Weapon resource saved successfully!")
		_reset()
	else:
		_show_error("Failed to save weapon resource.\nError code: %d" % result)


# ─────────────────────────────────────────────
#  GENERATE WEAPON RESOURCE
# ─────────────────────────────────────────────
func _generate_weapon_resource() -> int:
	# ── Collect all values ──────────────────────────────────────────────────
	var weapon_name   : String = line_name.text.strip_edges()
	var weight_str    : String = line_weight.text.strip_edges()
	var weight        : float  = float(weight_str) if weight_str != "" else 0.0
	var description   : String = text_description.text.strip_edges()
	var output_name   : String = line_output.text.strip_edges()

	# Normalise output filename: strip extension if the user typed .tres already
	if output_name.ends_with(".tres"):
		output_name = output_name.trim_suffix(".tres")

	var save_path : String = "res://weapons/%s.tres" % output_name

	# ── Build the resource ──────────────────────────────────────────────────
	# We use WeaponData if it exists in the project, otherwise a plain Resource.
	var weapon : Resource

	if ResourceLoader.exists("res://resources/weapon_data.gd") \
	or ClassDB.class_exists("WeaponData"):
		# Project has a WeaponData class – instantiate it directly.
		weapon = WeaponData.new()
	else:
		# Fallback: plain Resource. All fields become metadata.
		weapon = Resource.new()

	# ── Assign properties ──────────────────────────────────────────────────
	# The helper below sets the property when it exists on the resource class,
	# otherwise stores it as metadata so nothing is lost.
	_set_prop(weapon, "weapon_name",           weapon_name)
	_set_prop(weapon, "weight",                weight)
	_set_prop(weapon, "description",           description)
	_set_prop(weapon, "model_path",            line_model.text.strip_edges())
	_set_prop(weapon, "icon_path",             line_icon.text.strip_edges())
	_set_prop(weapon, "fire_sound_path",       line_fire.text.strip_edges())
	_set_prop(weapon, "reload_sound_path",     line_reload.text.strip_edges())
	_set_prop(weapon, "detach_mag_sound_path", line_detach.text.strip_edges())
	_set_prop(weapon, "check_mag_sound_path",  line_check.text.strip_edges())
	_set_prop(weapon, "charge_sound_path",     line_charge.text.strip_edges())
	_set_prop(weapon, "muzzle_flash_scene",    line_muzzle.text.strip_edges())
	_set_prop(weapon, "projectile_scene",      line_projectile.text.strip_edges())

	# ── Ensure output directory exists ─────────────────────────────────────
	var dir := DirAccess.open("res://")
	if not dir.dir_exists("res://weapons"):
		dir.make_dir("res://weapons")

	# ── Save ───────────────────────────────────────────────────────────────
	var err := ResourceSaver.save(weapon, save_path)

	if err == OK:
		print("[WeaponCreator] Saved weapon resource → ", save_path)
		# Refresh the FileSystem dock so the new file appears immediately.
		if Engine.is_editor_hint():
			EditorInterface.get_resource_filesystem().scan()

	return err


# Safe property setter: uses the class property when available, metadata otherwise.
func _set_prop(res: Resource, prop: String, value: Variant) -> void:
	if prop in res:
		res.set(prop, value)
	else:
		res.set_meta(prop, value)


# ─────────────────────────────────────────────
#  CANCEL  –  reset everything
# ─────────────────────────────────────────────
func _on_cancel_pressed() -> void:
	_reset()


func _reset() -> void:
	# Clear all LineEdits
	for le in [
		line_model, line_icon, line_fire, line_reload,
		line_detach, line_check, line_charge,
		line_name, line_weight,
		line_muzzle, line_projectile,
		line_output,
	]:
		if le:
			le.text = ""

	# Clear description TextEdit
	if text_description:
		text_description.text = ""

	_active_line = null


# ─────────────────────────────────────────────
#  POPUP HELPERS
# ─────────────────────────────────────────────
func _show_error(msg: String) -> void:
	var dlg := AcceptDialog.new()
	dlg.title              = "Validation Error"
	dlg.dialog_text        = msg
	dlg.dialog_autowrap    = true
	dlg.min_size           = Vector2i(420, 160)
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(dlg.queue_free)


func _show_info(msg: String) -> void:
	var dlg := AcceptDialog.new()
	dlg.title           = "Success"
	dlg.dialog_text     = msg
	dlg.dialog_autowrap = true
	dlg.min_size        = Vector2i(360, 120)
	add_child(dlg)
	dlg.popup_centered()
	dlg.confirmed.connect(dlg.queue_free)
