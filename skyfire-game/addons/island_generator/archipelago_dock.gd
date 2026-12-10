@tool
extends PanelContainer

const GROUPS_DIR := "res://addons/island_generator/groups/"
const DEFAULT_GROUP_NAMES := ["village", "ruins", "outpost"]

var editor_interface: EditorInterface
var undo_redo: EditorUndoRedoManager
var selected_island: FloatingIsland = null
var _updating_ui: bool = false
var _loaded_groups: Array[IslandConstructionGroup] = []
var _default_rock_meshes: Array[Mesh] = []

# Top actions
var lbl_status: Label
var btn_create_base: Button
var btn_regenerate: Button
var btn_refresh_decor: Button
var btn_rand_appearance: Button
var btn_rand_seed: Button
var chk_lock_mesh: CheckBox

# Materials
var pkr_grass_mat: EditorResourcePicker
var pkr_rock_mat: EditorResourcePicker

# Dimensions and curves
var spn_radius: SpinBox
var spn_height: SpinBox
var spn_grass_thick: SpinBox
var spn_overhang: SpinBox
var spn_overhang_jitter: SpinBox
var pkr_vertical_profile: EditorResourcePicker
var pkr_shape_curve: EditorResourcePicker
var spn_skew: SpinBox

# Noise and detail
var spn_noise_str: SpinBox
var spn_noise_scale: SpinBox
var spn_noise_seed: SpinBox
var spn_bump: SpinBox
var spn_grass_noise_scale: SpinBox

# Top topology
var opt_topology: OptionButton
var spn_terraces: SpinBox
var spn_plateau_ratio: SpinBox

# Mesh resolution
var spn_radial_seg: SpinBox
var spn_vert_rings: SpinBox
var spn_grass_rings: SpinBox

# Rock decorations
var box_rock_meshes: VBoxContainer
var spn_decor_count: SpinBox
var spn_min_scale: SpinBox
var spn_max_scale: SpinBox

# Grass decorations and masking
var pkr_grass_mesh: EditorResourcePicker
var pkr_grass_mesh_mat: EditorResourcePicker
var spn_grass_per_quad: SpinBox
var chk_detect_overhead: CheckBox
var spn_obstacle_mask: SpinBox
var pkr_grass_mask_tex: EditorResourcePicker
var chk_vertex_color_mask: CheckBox
var spn_mask_threshold: SpinBox

# Preset bounds
var spn_min_r: SpinBox
var spn_max_r: SpinBox
var spn_min_h: SpinBox
var spn_max_h: SpinBox
var spn_min_n: SpinBox
var spn_max_n: SpinBox

# Island construction and folder scenes
var chk_enable_const: CheckBox
var opt_group_label: OptionButton
var lin_new_group_label: LineEdit
var box_group_scenes: VBoxContainer
var btn_open_group_folder: Button
var btn_auto_size_props: Button
var spn_max_props: SpinBox
var chk_mask_under_props: CheckBox
var chk_show_labels: CheckBox
var btn_rand_top_scene: Button

# Archipelago spawner
var spn_arch_count: SpinBox
var spn_arch_spread: SpinBox
var spn_arch_v_spread: SpinBox
var spn_arch_gap: SpinBox
var chk_arch_random_themes: CheckBox
var btn_spawn_archipelago: Button

func _ready() -> void:
	name = "Archipelago"
	custom_minimum_size = Vector2(320, 420)
	_ensure_groups_directory()
	_build_ui()
	_refresh_group_dropdown()
	_sync_ui_from_selection()

func set_selected_island(island: FloatingIsland) -> void:
	selected_island = island
	_sync_ui_from_selection()

# Ensures village, ruins, and outpost folders exist under groups/
func _ensure_groups_directory() -> void:
	if not DirAccess.dir_exists_absolute(GROUPS_DIR):
		DirAccess.make_dir_recursive_absolute(GROUPS_DIR)

	var defaults := [
		{"name": "village", "topo": IslandConstructionGroup.TopTopology.FLAT_PLATEAU, "max": 16},
		{"name": "ruins", "topo": IslandConstructionGroup.TopTopology.SHATTERED_TILT, "max": 18},
		{"name": "outpost", "topo": IslandConstructionGroup.TopTopology.TERRACED, "max": 12}
	]

	var created_any := false
	for d in defaults:
		var folder := GROUPS_DIR + (d["name"] as String) + "/"
		var cfg_path := folder + "group.tres"
		if not DirAccess.dir_exists_absolute(folder):
			DirAccess.make_dir_recursive_absolute(folder)
			created_any = true
		if not FileAccess.file_exists(cfg_path):
			var grp := IslandConstructionGroup.new()
			grp.group_label = d["name"]
			grp.folder_path = folder
			grp.recommended_topology = d["topo"]
			grp.max_total_structures = d["max"]
			ResourceSaver.save(grp, cfg_path)
			created_any = true

	if created_any and editor_interface:
		editor_interface.get_resource_filesystem().scan()

func _build_ui() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 6)
	scroll.add_child(root)

	lbl_status = Label.new()
	lbl_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(lbl_status)

	btn_create_base = Button.new()
	btn_create_base.text = "Create Base Island"
	btn_create_base.custom_minimum_size.y = 32
	btn_create_base.pressed.connect(_on_create_base_island)
	root.add_child(btn_create_base)

	var action_row := HBoxContainer.new()
	btn_regenerate = Button.new()
	btn_regenerate.text = "Regenerate"
	btn_regenerate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_regenerate.pressed.connect(func():
		if is_instance_valid(selected_island):
			selected_island.generate_island()
	)
	action_row.add_child(btn_regenerate)

	btn_refresh_decor = Button.new()
	btn_refresh_decor.text = "Refresh Decor"
	btn_refresh_decor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_refresh_decor.pressed.connect(func():
		if is_instance_valid(selected_island):
			selected_island.generate_decorations()
	)
	action_row.add_child(btn_refresh_decor)
	root.add_child(action_row)

	var rand_row := HBoxContainer.new()
	btn_rand_appearance = Button.new()
	btn_rand_appearance.text = "Randomize Bounds"
	btn_rand_appearance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_rand_appearance.pressed.connect(_on_randomize_appearance)
	rand_row.add_child(btn_rand_appearance)

	btn_rand_seed = Button.new()
	btn_rand_seed.text = "New Seed"
	btn_rand_seed.pressed.connect(_on_randomize_seed_only)
	rand_row.add_child(btn_rand_seed)
	root.add_child(rand_row)

	chk_lock_mesh = CheckBox.new()
	chk_lock_mesh.text = "Lock Mesh"
	chk_lock_mesh.toggled.connect(func(v: bool): _apply_island_prop("lock_mesh", v))
	root.add_child(chk_lock_mesh)

	root.add_child(HSeparator.new())

	# Materials
	pkr_grass_mat = _add_resource_row(root, "Grass Material", "Material",
		func(res: Resource): _apply_island_prop("grass_material", res))
	pkr_rock_mat = _add_resource_row(root, "Rock Material", "Material",
		func(res: Resource): _apply_island_prop("rock_material", res))

	root.add_child(HSeparator.new())

	# Dimensions and curves
	spn_radius = _add_spin_row(root, "Island Radius", 1.0, 200.0, 0.1, 10.0,
		func(v: float): _apply_island_prop("island_radius", v))
	spn_height = _add_spin_row(root, "Island Height", 1.0, 200.0, 0.1, 12.0,
		func(v: float): _apply_island_prop("island_height", v))
	spn_grass_thick = _add_spin_row(root, "Grass Thickness", 0.1, 5.0, 0.1, 1.0,
		func(v: float): _apply_island_prop("grass_thickness", v))
	spn_overhang = _add_spin_row(root, "Overhang Width", 0.0, 5.0, 0.1, 1.5,
		func(v: float): _apply_island_prop("overhang_width", v))
	spn_overhang_jitter = _add_spin_row(root, "Overhang Jitter", 0.1, 3.0, 0.1, 0.5,
		func(v: float): _apply_island_prop("overhang_jitter", v))

	pkr_vertical_profile = _add_curve_row(root, "Vertical Profile", true,
		func(res: Resource): _apply_island_prop("vertical_profile", res))
	pkr_shape_curve = _add_curve_row(root, "Shape Curve", false,
		func(res: Resource): _apply_island_prop("shape_curve", res))

	spn_skew = _add_spin_row(root, "Skew Strength", 0.0, 10.0, 0.1, 4.0,
		func(v: float): _apply_island_prop("skew_strength", v))

	root.add_child(HSeparator.new())

	# Noise and detail
	spn_noise_str = _add_spin_row(root, "Noise Strength", 0.0, 50.0, 0.05, 2.0,
		func(v: float): _apply_island_prop("noise_strength", v))
	spn_noise_scale = _add_spin_row(root, "Noise Scale", 0.01, 1.0, 0.01, 0.15,
		func(v: float): _apply_island_prop("noise_scale", v))
	spn_noise_seed = _add_spin_row(root, "Noise Seed", -999999.0, 999999.0, 1.0, 0.0,
		func(v: float): _apply_island_prop("noise_seed", int(v)))
	spn_bump = _add_spin_row(root, "Grass Bump Strength", 0.0, 20.0, 0.1, 1.5,
		func(v: float): _apply_island_prop("grass_bump_strength", v))
	spn_grass_noise_scale = _add_spin_row(root, "Grass Noise Scale", 0.1, 25.0, 0.1, 20.0,
		func(v: float): _apply_island_prop("grass_noise_scale", v))

	var topo_row := HBoxContainer.new()
	var lbl_topo := Label.new()
	lbl_topo.text = "Top Topology"
	lbl_topo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topo_row.add_child(lbl_topo)
	opt_topology = OptionButton.new()
	for key in IslandConstructionGroup.TopTopology.keys():
		opt_topology.add_item(key.capitalize())
	opt_topology.item_selected.connect(func(idx: int): _apply_island_prop("top_topology", idx))
	topo_row.add_child(opt_topology)
	root.add_child(topo_row)

	spn_terraces = _add_spin_row(root, "Terrace Steps", 2.0, 8.0, 1.0, 3.0,
		func(v: float): _apply_island_prop("terrace_steps", int(v)))
	spn_plateau_ratio = _add_spin_row(root, "Plateau Flat Ratio", 0.1, 0.95, 0.05, 0.65,
		func(v: float): _apply_island_prop("plateau_flat_ratio", v))

	root.add_child(HSeparator.new())

	# Mesh resolution
	spn_radial_seg = _add_spin_row(root, "Radial Segments", 8.0, 128.0, 1.0, 64.0,
		func(v: float): _apply_island_prop("radial_segments", int(v)))
	spn_vert_rings = _add_spin_row(root, "Vertical Rings", 4.0, 64.0, 1.0, 24.0,
		func(v: float): _apply_island_prop("vertical_rings", int(v)))
	spn_grass_rings = _add_spin_row(root, "Grass Rings", 1.0, 32.0, 1.0, 5.0,
		func(v: float): _apply_island_prop("grass_rings", int(v)))

	root.add_child(HSeparator.new())

	# Rock decorations
	var rock_hdr := HBoxContainer.new()
	var lbl_rocks := Label.new()
	lbl_rocks.text = "Rock Meshes"
	lbl_rocks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rock_hdr.add_child(lbl_rocks)
	var btn_add_rock := Button.new()
	btn_add_rock.text = "Add Mesh"
	btn_add_rock.pressed.connect(_on_add_rock_mesh_slot)
	rock_hdr.add_child(btn_add_rock)
	root.add_child(rock_hdr)

	box_rock_meshes = VBoxContainer.new()
	root.add_child(box_rock_meshes)

	spn_decor_count = _add_spin_row(root, "Decoration Count", 0.0, 500.0, 1.0, 50.0,
		func(v: float): _apply_island_prop("decoration_count", int(v)))
	spn_min_scale = _add_spin_row(root, "Rock Min Scale", 0.1, 5.0, 0.1, 0.5,
		func(v: float): _apply_island_prop("min_scale", v))
	spn_max_scale = _add_spin_row(root, "Rock Max Scale", 0.1, 5.0, 0.1, 1.5,
		func(v: float): _apply_island_prop("max_scale", v))

	root.add_child(HSeparator.new())

	# Grass decorations and masking
	pkr_grass_mesh = _add_resource_row(root, "Grass Mesh", "Mesh",
		func(res: Resource): _apply_island_prop("grass_mesh", res))
	pkr_grass_mesh_mat = _add_resource_row(root, "Grass Mesh Material", "Material",
		func(res: Resource): _apply_island_prop("grass_mesh_material", res))
	spn_grass_per_quad = _add_spin_row(root, "Grass Per Quad", 0.0, 20.0, 1.0, 3.0,
		func(v: float): _apply_island_prop("grass_per_quad", int(v)))

	chk_detect_overhead = CheckBox.new()
	chk_detect_overhead.text = "Detect Overhead Models"
	chk_detect_overhead.button_pressed = true
	chk_detect_overhead.toggled.connect(func(v: bool): _apply_island_prop("detect_overhead_models", v))
	root.add_child(chk_detect_overhead)

	spn_obstacle_mask = _add_spin_row(root, "Obstacle Mask Value", 1.0, 1048575.0, 1.0, 1.0,
		func(v: float): _apply_island_prop("obstacle_collision_mask", int(v)))

	pkr_grass_mask_tex = _add_resource_row(root, "Grass Mask Texture", "Texture2D",
		func(res: Resource): _apply_island_prop("grass_mask_texture", res))

	chk_vertex_color_mask = CheckBox.new()
	chk_vertex_color_mask.text = "Use Vertex Color Mask"
	chk_vertex_color_mask.button_pressed = true
	chk_vertex_color_mask.toggled.connect(func(v: bool): _apply_island_prop("use_vertex_color_mask", v))
	root.add_child(chk_vertex_color_mask)

	spn_mask_threshold = _add_spin_row(root, "Mask Threshold", 0.0, 1.0, 0.05, 0.2,
		func(v: float): _apply_island_prop("mask_threshold", v))

	root.add_child(HSeparator.new())

	# Randomization bounds
	var r_bounds := _add_range_row(root, "Radius Bounds", 8.0, 26.0, 1.0, 200.0)
	spn_min_r = r_bounds[0]; spn_max_r = r_bounds[1]
	var h_bounds := _add_range_row(root, "Height Bounds", 10.0, 32.0, 1.0, 200.0)
	spn_min_h = h_bounds[0]; spn_max_h = h_bounds[1]
	var n_bounds := _add_range_row(root, "Noise Bounds", 1.2, 4.0, 0.0, 50.0)
	spn_min_n = n_bounds[0]; spn_max_n = n_bounds[1]

	root.add_child(HSeparator.new())

	# Island construction and folder-based scene options
	chk_enable_const = CheckBox.new()
	chk_enable_const.text = "Enable Island Construction"
	chk_enable_const.toggled.connect(_on_toggle_construction)
	root.add_child(chk_enable_const)

	var grp_row := HBoxContainer.new()
	var lbl_grp := Label.new()
	lbl_grp.text = "Scene Group"
	lbl_grp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grp_row.add_child(lbl_grp)

	opt_group_label = OptionButton.new()
	opt_group_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt_group_label.item_selected.connect(_on_select_construction_group)
	grp_row.add_child(opt_group_label)

	var btn_reload_grps := Button.new()
	btn_reload_grps.text = "Refresh"
	btn_reload_grps.pressed.connect(func():
		_refresh_group_dropdown()
		_rebuild_group_scene_list()
	)
	grp_row.add_child(btn_reload_grps)
	root.add_child(grp_row)

	var new_grp_row := HBoxContainer.new()
	lin_new_group_label = LineEdit.new()
	lin_new_group_label.placeholder_text = "New group folder name..."
	lin_new_group_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new_grp_row.add_child(lin_new_group_label)
	var btn_add_grp := Button.new()
	btn_add_grp.text = "New Group"
	btn_add_grp.pressed.connect(_on_create_new_group)
	new_grp_row.add_child(btn_add_grp)
	root.add_child(new_grp_row)

	var grp_tools := HBoxContainer.new()
	btn_open_group_folder = Button.new()
	btn_open_group_folder.text = "Select Group Folder"
	btn_open_group_folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_open_group_folder.pressed.connect(_on_open_group_folder)
	grp_tools.add_child(btn_open_group_folder)

	btn_auto_size_props = Button.new()
	btn_auto_size_props.text = "Re-Measure Sizes"
	btn_auto_size_props.pressed.connect(_on_auto_measure_group_sizes)
	grp_tools.add_child(btn_auto_size_props)
	root.add_child(grp_tools)

	# Automatically populated scene list from the selected group folder
	box_group_scenes = VBoxContainer.new()
	root.add_child(box_group_scenes)

	spn_max_props = _add_spin_row(root, "Max Structures (0=Auto)", 0.0, 100.0, 1.0, 0.0,
		func(v: float): _apply_island_prop("max_structures_override", int(v)))

	chk_mask_under_props = CheckBox.new()
	chk_mask_under_props.text = "Mask Grass Under Structures"
	chk_mask_under_props.button_pressed = true
	chk_mask_under_props.toggled.connect(func(v: bool): _apply_island_prop("mask_grass_under_structures", v))
	root.add_child(chk_mask_under_props)

	chk_show_labels = CheckBox.new()
	chk_show_labels.text = "Show 3D Prop Labels"
	chk_show_labels.toggled.connect(func(v: bool): _apply_island_prop("show_editor_labels", v))
	root.add_child(chk_show_labels)

	btn_rand_top_scene = Button.new()
	btn_rand_top_scene.text = "Randomize Island Top Scene"
	btn_rand_top_scene.custom_minimum_size.y = 30
	btn_rand_top_scene.pressed.connect(_on_randomize_top_scene)
	root.add_child(btn_rand_top_scene)

	root.add_child(HSeparator.new())

	# Archipelago spawner
	spn_arch_count = _add_spin_row(root, "Archipelago Count", 2.0, 60.0, 1.0, 7.0, func(_v): pass)
	spn_arch_spread = _add_spin_row(root, "Horizontal Spread", 20.0, 1000.0, 5.0, 120.0, func(_v): pass)
	spn_arch_v_spread = _add_spin_row(root, "Vertical Scatter", 0.0, 300.0, 2.0, 28.0, func(_v): pass)
	spn_arch_gap = _add_spin_row(root, "Min Gap Between", 2.0, 100.0, 1.0, 10.0, func(_v): pass)

	chk_arch_random_themes = CheckBox.new()
	chk_arch_random_themes.text = "Randomize Construction Groups"
	chk_arch_random_themes.button_pressed = true
	root.add_child(chk_arch_random_themes)

	btn_spawn_archipelago = Button.new()
	btn_spawn_archipelago.text = "Generate Archipelago"
	btn_spawn_archipelago.custom_minimum_size.y = 34
	btn_spawn_archipelago.pressed.connect(_on_generate_archipelago)
	root.add_child(btn_spawn_archipelago)

func _add_spin_row(parent: Control, label_text: String, min_v: float, max_v: float, step_v: float, def_v: float, cb: Callable) -> SpinBox:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var spn := SpinBox.new()
	spn.min_value = min_v
	spn.max_value = max_v
	spn.step = step_v
	spn.value = def_v
	spn.custom_minimum_size.x = 105
	spn.value_changed.connect(func(v: float):
		if not _updating_ui:
			cb.call(v)
	)
	row.add_child(spn)
	parent.add_child(row)
	return spn

func _add_resource_row(parent: Control, label_text: String, base_type: String, cb: Callable) -> EditorResourcePicker:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var pkr := EditorResourcePicker.new()
	pkr.base_type = base_type
	pkr.custom_minimum_size.x = 135
	pkr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pkr.resource_changed.connect(func(res: Resource):
		if not _updating_ui:
			cb.call(res)
	)
	pkr.resource_selected.connect(func(res: Resource, _inspect: bool):
		if res and editor_interface:
			editor_interface.inspect_object(res)
	)
	row.add_child(pkr)
	parent.add_child(row)
	return pkr

func _add_curve_row(parent: Control, label_text: String, is_vertical_point: bool, cb: Callable) -> EditorResourcePicker:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var pkr := EditorResourcePicker.new()
	pkr.base_type = "Curve"
	pkr.custom_minimum_size.x = 105
	pkr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pkr.resource_changed.connect(func(res: Resource):
		if not _updating_ui:
			cb.call(res)
	)
	pkr.resource_selected.connect(func(res: Resource, _inspect: bool):
		if res and editor_interface:
			editor_interface.inspect_object(res)
	)
	row.add_child(pkr)

	var btn_edit := Button.new()
	btn_edit.text = "Edit"
	btn_edit.pressed.connect(func():
		var c := pkr.edited_resource as Curve
		if c == null:
			c = Curve.new()
			if is_vertical_point:
				c.add_point(Vector2(0.0, 1.0))
				c.add_point(Vector2(1.0, 0.0))
			else:
				c.add_point(Vector2(0.0, 0.5))
				c.add_point(Vector2(1.0, 0.5))
			pkr.edited_resource = c
			cb.call(c)
		if editor_interface:
			editor_interface.inspect_object(c)
	)
	row.add_child(btn_edit)

	parent.add_child(row)
	return pkr

func _add_range_row(parent: Control, label_text: String, def_min: float, def_max: float, limit_min: float, limit_max: float) -> Array[SpinBox]:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var s_min := SpinBox.new()
	s_min.min_value = limit_min; s_min.max_value = limit_max; s_min.step = 0.5; s_min.value = def_min
	s_min.custom_minimum_size.x = 72
	row.add_child(s_min)

	var s_max := SpinBox.new()
	s_max.min_value = limit_min; s_max.max_value = limit_max; s_max.step = 0.5; s_max.value = def_max
	s_max.custom_minimum_size.x = 72
	row.add_child(s_max)

	parent.add_child(row)
	return [s_min, s_max]

# Rock decoration array UI
func _get_active_rock_array() -> Array[Mesh]:
	if is_instance_valid(selected_island):
		return selected_island.rock_decorations
	return _default_rock_meshes

func _set_active_rock_array(arr: Array[Mesh]) -> void:
	if is_instance_valid(selected_island):
		_apply_island_prop("rock_decorations", arr)
	else:
		_default_rock_meshes = arr

func _rebuild_rock_mesh_list() -> void:
	if not box_rock_meshes:
		return
	for child in box_rock_meshes.get_children():
		box_rock_meshes.remove_child(child)
		child.queue_free()

	var arr := _get_active_rock_array()
	for i in range(arr.size()):
		var idx := i
		var row := HBoxContainer.new()
		var pkr := EditorResourcePicker.new()
		pkr.base_type = "Mesh"
		pkr.edited_resource = arr[idx]
		pkr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pkr.resource_changed.connect(func(res: Resource):
			var updated := _get_active_rock_array().duplicate()
			updated[idx] = res as Mesh
			_set_active_rock_array(updated)
		)
		row.add_child(pkr)

		var btn_del := Button.new()
		btn_del.text = "X"
		btn_del.pressed.connect(func():
			var updated := _get_active_rock_array().duplicate()
			updated.remove_at(idx)
			_set_active_rock_array(updated)
			_rebuild_rock_mesh_list()
		)
		row.add_child(btn_del)
		box_rock_meshes.add_child(row)

func _on_add_rock_mesh_slot() -> void:
	var updated := _get_active_rock_array().duplicate()
	updated.append(null)
	_set_active_rock_array(updated)
	_rebuild_rock_mesh_list()

# Selection sync
func _sync_ui_from_selection() -> void:
	if not is_node_ready():
		return
	_updating_ui = true
	var has_island := is_instance_valid(selected_island)

	if has_island:
		lbl_status.text = "Selected: %s (%s)" % [selected_island.name, selected_island.construction_label]
		chk_lock_mesh.button_pressed = selected_island.lock_mesh

		pkr_grass_mat.edited_resource = selected_island.grass_material
		pkr_rock_mat.edited_resource = selected_island.rock_material

		spn_radius.value = selected_island.island_radius
		spn_height.value = selected_island.island_height
		spn_grass_thick.value = selected_island.grass_thickness
		spn_overhang.value = selected_island.overhang_width
		spn_overhang_jitter.value = selected_island.overhang_jitter
		pkr_vertical_profile.edited_resource = selected_island.vertical_profile
		pkr_shape_curve.edited_resource = selected_island.shape_curve
		spn_skew.value = selected_island.skew_strength

		spn_noise_str.value = selected_island.noise_strength
		spn_noise_scale.value = selected_island.noise_scale
		spn_noise_seed.value = selected_island.noise_seed
		spn_bump.value = selected_island.grass_bump_strength
		spn_grass_noise_scale.value = selected_island.grass_noise_scale

		opt_topology.selected = selected_island.top_topology
		spn_terraces.value = selected_island.terrace_steps
		spn_plateau_ratio.value = selected_island.plateau_flat_ratio

		spn_radial_seg.value = selected_island.radial_segments
		spn_vert_rings.value = selected_island.vertical_rings
		spn_grass_rings.value = selected_island.grass_rings

		spn_decor_count.value = selected_island.decoration_count
		spn_min_scale.value = selected_island.min_scale
		spn_max_scale.value = selected_island.max_scale

		pkr_grass_mesh.edited_resource = selected_island.grass_mesh
		pkr_grass_mesh_mat.edited_resource = selected_island.grass_mesh_material
		spn_grass_per_quad.value = selected_island.grass_per_quad
		chk_detect_overhead.button_pressed = selected_island.detect_overhead_models
		spn_obstacle_mask.value = selected_island.obstacle_collision_mask
		pkr_grass_mask_tex.edited_resource = selected_island.grass_mask_texture
		chk_vertex_color_mask.button_pressed = selected_island.use_vertex_color_mask
		spn_mask_threshold.value = selected_island.mask_threshold

		chk_enable_const.button_pressed = selected_island.enable_construction
		spn_max_props.value = selected_island.max_structures_override
		chk_mask_under_props.button_pressed = selected_island.mask_grass_under_structures
		chk_show_labels.button_pressed = selected_island.show_editor_labels

		if selected_island.construction_group:
			var idx := _loaded_groups.find(selected_island.construction_group)
			opt_group_label.selected = (idx + 1) if idx >= 0 else 0
		else:
			opt_group_label.selected = 0
	else:
		lbl_status.text = "No FloatingIsland selected."

	_rebuild_rock_mesh_list()
	_rebuild_group_scene_list()

	btn_regenerate.disabled = not has_island
	btn_refresh_decor.disabled = not has_island
	btn_rand_appearance.disabled = not has_island
	btn_rand_seed.disabled = not has_island
	btn_rand_top_scene.disabled = not has_island
	chk_lock_mesh.disabled = not has_island
	_updating_ui = false

func _apply_island_prop(prop_name: String, value: Variant) -> void:
	if _updating_ui or not is_instance_valid(selected_island):
		return
	if undo_redo:
		var old_val: Variant = selected_island.get(prop_name)
		undo_redo.create_action("Edit Island %s" % prop_name)
		undo_redo.add_do_property(selected_island, prop_name, value)
		undo_redo.add_undo_property(selected_island, prop_name, old_val)
		undo_redo.commit_action()
	else:
		selected_island.set(prop_name, value)

# Folder-based group discovery and scene list UI
func _get_active_group() -> IslandConstructionGroup:
	var idx := opt_group_label.selected - 1
	if idx >= 0 and idx < _loaded_groups.size():
		return _loaded_groups[idx]
	return null

func _refresh_group_dropdown() -> void:
	var prev_path := ""
	var prev_grp := _get_active_group()
	if prev_grp:
		prev_path = prev_grp.resource_path

	_loaded_groups.clear()
	if not opt_group_label:
		return
	opt_group_label.clear()
	opt_group_label.add_item("None")

	var subdirs: Array[String] = []
	var dir := DirAccess.open(GROUPS_DIR)
	if dir:
		dir.list_dir_begin()
		var dname := dir.get_next()
		while not dname.is_empty():
			if dir.current_is_dir() and not dname.begins_with("."):
				subdirs.append(dname)
			dname = dir.get_next()
		dir.list_dir_end()

	# Keep village, ruins, outpost first, followed by custom group folders
	var ordered_dirs: Array[String] = []
	for def_name in DEFAULT_GROUP_NAMES:
		if subdirs.has(def_name):
			ordered_dirs.append(def_name)
			subdirs.erase(def_name)
	subdirs.sort()
	ordered_dirs.append_array(subdirs)

	var restore_idx := 0
	for i in range(ordered_dirs.size()):
		var folder_name := ordered_dirs[i]
		var folder := GROUPS_DIR + folder_name + "/"
		var cfg_path := folder + "group.tres"
		var grp: IslandConstructionGroup = null

		if FileAccess.file_exists(cfg_path):
			grp = ResourceLoader.load(cfg_path) as IslandConstructionGroup
		if grp == null:
			grp = IslandConstructionGroup.new()
			grp.group_label = folder_name
			grp.folder_path = folder
			ResourceSaver.save(grp, cfg_path)

		grp.folder_path = folder
		grp.group_label = folder_name
		grp.sync_scenes_from_folder()

		_loaded_groups.append(grp)
		opt_group_label.add_item(grp.group_label)
		if grp.resource_path == prev_path:
			restore_idx = i + 1

	opt_group_label.selected = restore_idx

func _rebuild_group_scene_list() -> void:
	if not box_group_scenes:
		return
	for child in box_group_scenes.get_children():
		box_group_scenes.remove_child(child)
		child.queue_free()

	var grp := _get_active_group()
	btn_open_group_folder.disabled = (grp == null)
	btn_auto_size_props.disabled = (grp == null)
	if grp == null:
		return

	grp.sync_scenes_from_folder()

	if grp.props.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No scenes in %s" % grp.folder_path
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box_group_scenes.add_child(empty_lbl)
		return

	for entry in grp.props:
		if not entry or not entry.scene:
			continue
		var scene_path := entry.scene.resource_path
		_connect_prop_entry_live_update(entry, grp)

		var row := HBoxContainer.new()
		var chk := CheckBox.new()
		chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chk.text = "%s (%.1fx%.1fx%.1f)" % [entry.prop_label, entry.size.x, entry.size.y, entry.size.z]

		if is_instance_valid(selected_island):
			chk.button_pressed = entry.enabled and not selected_island.excluded_scenes.has(scene_path)
		else:
			chk.button_pressed = entry.enabled

		chk.toggled.connect(func(on: bool):
			if is_instance_valid(selected_island):
				var excl := selected_island.excluded_scenes.duplicate()
				if on:
					var pos := excl.find(scene_path)
					if pos >= 0:
						excl.remove_at(pos)
				else:
					if not excl.has(scene_path):
						excl.append(scene_path)
				_apply_island_prop("excluded_scenes", excl)
			else:
				entry.enabled = on
				ResourceSaver.save(grp, grp.resource_path)
		)
		row.add_child(chk)

		var btn_edit := Button.new()
		btn_edit.text = "Settings"
		btn_edit.pressed.connect(func():
			if editor_interface:
				editor_interface.inspect_object(entry)
		)
		row.add_child(btn_edit)
		box_group_scenes.add_child(row)

func _connect_prop_entry_live_update(entry: IslandPropEntry, grp: IslandConstructionGroup) -> void:
	if entry.has_meta("dock_connected"):
		return
	entry.set_meta("dock_connected", true)
	entry.changed.connect(func():
		if not grp.resource_path.is_empty():
			ResourceSaver.save(grp, grp.resource_path)
		if is_instance_valid(selected_island) and selected_island.construction_group == grp:
			selected_island.generate_structures_and_decorations()
	)

func _on_create_new_group() -> void:
	var raw_name := lin_new_group_label.text.strip_edges().to_snake_case()
	if raw_name.is_empty():
		return

	var folder := GROUPS_DIR + raw_name + "/"
	var cfg_path := folder + "group.tres"
	if not DirAccess.dir_exists_absolute(folder):
		DirAccess.make_dir_recursive_absolute(folder)

	var grp := IslandConstructionGroup.new()
	grp.group_label = raw_name
	grp.folder_path = folder
	grp.recommended_topology = opt_topology.selected as IslandConstructionGroup.TopTopology
	ResourceSaver.save(grp, cfg_path)

	if editor_interface:
		editor_interface.get_resource_filesystem().scan()
		editor_interface.select_file(folder)

	lin_new_group_label.clear()
	_refresh_group_dropdown()

	for i in range(_loaded_groups.size()):
		if _loaded_groups[i].folder_path == folder:
			opt_group_label.selected = i + 1
			_on_select_construction_group(i + 1)
			break

func _on_toggle_construction(enabled: bool) -> void:
	_apply_island_prop("enable_construction", enabled)
	if enabled and is_instance_valid(selected_island) and selected_island.construction_group == null and opt_group_label.selected > 0:
		_on_select_construction_group(opt_group_label.selected)

func _on_select_construction_group(idx: int) -> void:
	if _updating_ui:
		return
	if is_instance_valid(selected_island):
		if idx <= 0 or idx - 1 >= _loaded_groups.size():
			selected_island.construction_group = null
			selected_island.construction_label = "Uninhabited"
			selected_island.generate_structures_and_decorations()
		else:
			var grp := _loaded_groups[idx - 1]
			grp.sync_scenes_from_folder()
			selected_island.enable_construction = true
			selected_island.construction_group = grp
			selected_island.construction_label = grp.group_label
			selected_island.top_topology = grp.recommended_topology
			selected_island.generate_island()
		_sync_ui_from_selection()
	else:
		_rebuild_group_scene_list()

func _on_open_group_folder() -> void:
	var grp := _get_active_group()
	if grp and editor_interface:
		editor_interface.select_file(grp.folder_path)

func _on_auto_measure_group_sizes() -> void:
	var grp := _get_active_group()
	if not grp:
		return
	grp.sync_scenes_from_folder()
	for p in grp.props:
		if p and p.scene:
			p.estimate_size_from_scene()
	ResourceSaver.save(grp, grp.resource_path)
	_rebuild_group_scene_list()
	if is_instance_valid(selected_island):
		selected_island.generate_structures_and_decorations()

func _on_randomize_top_scene() -> void:
	if not is_instance_valid(selected_island):
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	selected_island.enable_construction = true
	selected_island.structure_seed = rng.randi()
	selected_island.generate_structures_and_decorations()
	_sync_ui_from_selection()

# Island and archipelago creation
func _get_spawn_parent() -> Node:
	if not editor_interface:
		return null
	var root := editor_interface.get_edited_scene_root()
	if not root:
		push_warning("Open a 3D scene before creating islands.")
		return null
	var sel := editor_interface.get_selection().get_selected_nodes()
	if not sel.is_empty() and sel[0] is Node3D and not (sel[0] is FloatingIsland):
		return sel[0]
	return root

func _apply_ui_settings_to_island(island: FloatingIsland) -> void:
	island.grass_material = pkr_grass_mat.edited_resource as Material
	island.rock_material = pkr_rock_mat.edited_resource as Material
	island.island_radius = spn_radius.value
	island.island_height = spn_height.value
	island.grass_thickness = spn_grass_thick.value
	island.overhang_width = spn_overhang.value
	island.overhang_jitter = spn_overhang_jitter.value
	island.vertical_profile = pkr_vertical_profile.edited_resource as Curve
	island.shape_curve = pkr_shape_curve.edited_resource as Curve
	island.skew_strength = spn_skew.value
	island.noise_strength = spn_noise_str.value
	island.noise_scale = spn_noise_scale.value
	island.grass_bump_strength = spn_bump.value
	island.grass_noise_scale = spn_grass_noise_scale.value
	island.top_topology = opt_topology.selected as IslandConstructionGroup.TopTopology
	island.terrace_steps = int(spn_terraces.value)
	island.plateau_flat_ratio = spn_plateau_ratio.value
	island.radial_segments = int(spn_radial_seg.value)
	island.vertical_rings = int(spn_vert_rings.value)
	island.grass_rings = int(spn_grass_rings.value)
	island.rock_decorations = _get_active_rock_array().duplicate()
	island.decoration_count = int(spn_decor_count.value)
	island.min_scale = spn_min_scale.value
	island.max_scale = spn_max_scale.value
	island.grass_mesh = pkr_grass_mesh.edited_resource as Mesh
	island.grass_mesh_material = pkr_grass_mesh_mat.edited_resource as Material
	island.grass_per_quad = int(spn_grass_per_quad.value)
	island.detect_overhead_models = chk_detect_overhead.button_pressed
	island.obstacle_collision_mask = int(spn_obstacle_mask.value)
	island.grass_mask_texture = pkr_grass_mask_tex.edited_resource as Texture2D
	island.use_vertex_color_mask = chk_vertex_color_mask.button_pressed
	island.mask_threshold = spn_mask_threshold.value
	island.enable_construction = chk_enable_const.button_pressed
	island.max_structures_override = int(spn_max_props.value)
	island.mask_grass_under_structures = chk_mask_under_props.button_pressed
	island.show_editor_labels = chk_show_labels.button_pressed

func _on_create_base_island() -> void:
	var parent := _get_spawn_parent()
	if not parent:
		return
	var root := editor_interface.get_edited_scene_root()
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var island := FloatingIsland.new()
	island.name = "FloatingIsland"
	_apply_ui_settings_to_island(island)
	island.noise_seed = rng.randi() % 100000
	island.structure_seed = rng.randi()

	var grp := _get_active_group()
	if grp:
		grp.sync_scenes_from_folder()
		island.construction_group = grp
		island.construction_label = grp.group_label

	if undo_redo:
		undo_redo.create_action("Create Base Floating Island")
		undo_redo.add_do_method(parent, "add_child", island, true)
		undo_redo.add_do_property(island, "owner", root)
		undo_redo.add_do_method(island, "generate_island")
		undo_redo.add_do_reference(island)
		undo_redo.add_undo_method(parent, "remove_child", island)
		undo_redo.commit_action()
	else:
		parent.add_child(island, true)
		island.owner = root
		island.generate_island()

	editor_interface.get_selection().clear()
	editor_interface.get_selection().add_node(island)
	set_selected_island(island)

func _on_randomize_appearance() -> void:
	if not is_instance_valid(selected_island):
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	var min_r := minf(spn_min_r.value, spn_max_r.value)
	var max_r := maxf(spn_min_r.value, spn_max_r.value)
	var min_h := minf(spn_min_h.value, spn_max_h.value)
	var max_h := maxf(spn_min_h.value, spn_max_h.value)
	var min_n := minf(spn_min_n.value, spn_max_n.value)
	var max_n := maxf(spn_min_n.value, spn_max_n.value)

	selected_island.lock_mesh = false
	selected_island.noise_seed = rng.randi() % 100000
	selected_island.island_radius = snappedf(rng.randf_range(min_r, max_r), 0.1)
	selected_island.island_height = snappedf(rng.randf_range(min_h, max_h), 0.1)
	selected_island.noise_strength = snappedf(rng.randf_range(min_n, max_n), 0.05)
	selected_island.skew_strength = snappedf(rng.randf_range(1.0, 7.0), 0.1)
	selected_island.generate_island()
	_sync_ui_from_selection()

func _on_randomize_seed_only() -> void:
	if not is_instance_valid(selected_island):
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	selected_island.lock_mesh = false
	selected_island.noise_seed = rng.randi() % 100000
	selected_island.generate_island()
	_sync_ui_from_selection()

func _on_generate_archipelago() -> void:
	var parent := _get_spawn_parent()
	if not parent:
		return
	var root := editor_interface.get_edited_scene_root()
	var rng := RandomNumberGenerator.new()
	rng.randomize()

	for g in _loaded_groups:
		g.sync_scenes_from_folder()

	var container := Node3D.new()
	container.name = "Archipelago"

	var count := int(spn_arch_count.value)
	var spread := spn_arch_spread.value
	var v_spread := spn_arch_v_spread.value
	var min_gap := spn_arch_gap.value
	var min_r := minf(spn_min_r.value, spn_max_r.value)
	var max_r := maxf(spn_min_r.value, spn_max_r.value)
	var min_h := minf(spn_min_h.value, spn_max_h.value)
	var max_h := maxf(spn_min_h.value, spn_max_h.value)
	var min_n := minf(spn_min_n.value, spn_max_n.value)
	var max_n := maxf(spn_min_n.value, spn_max_n.value)

	var placed_circles: Array[Dictionary] = []
	var spawned_islands: Array[FloatingIsland] = []

	for i in range(count):
		var radius := snappedf(rng.randf_range(min_r, max_r), 0.2)
		var chosen_xz := Vector2.ZERO
		var placed := false

		for _attempt in range(80):
			var ang := rng.randf() * TAU
			var dist := sqrt(rng.randf()) * spread
			var candidate := Vector2(cos(ang) * dist, sin(ang) * dist) if i > 0 else Vector2.ZERO
			var overlaps := false
			for c in placed_circles:
				var min_dist: float = radius + float(c["r"]) + min_gap
				if candidate.distance_to(c["xz"]) < min_dist:
					overlaps = true
					break
			if not overlaps:
				chosen_xz = candidate
				placed = true
				break

		if not placed:
			var fallback_ang := float(i) * 2.39996
			var fallback_dist := spread + float(i) * (max_r + min_gap) * 0.5
			chosen_xz = Vector2(cos(fallback_ang), sin(fallback_ang)) * fallback_dist

		placed_circles.append({"xz": chosen_xz, "r": radius})

		var island := FloatingIsland.new()
		island.name = "Island_%02d" % i
		_apply_ui_settings_to_island(island)
		island.position = Vector3(chosen_xz.x, rng.randf_range(-v_spread * 0.5, v_spread * 0.5), chosen_xz.y)
		island.noise_seed = rng.randi() % 100000
		island.structure_seed = rng.randi()
		island.island_radius = radius
		island.island_height = snappedf(rng.randf_range(min_h, max_h), 0.2)
		island.noise_strength = snappedf(rng.randf_range(min_n, max_n), 0.05)
		island.skew_strength = snappedf(rng.randf_range(1.0, 6.5), 0.1)

		var active_grp := _get_active_group()
		if chk_arch_random_themes.button_pressed and not _loaded_groups.is_empty():
			var grp := _loaded_groups[rng.randi() % _loaded_groups.size()]
			island.enable_construction = true
			island.construction_group = grp
			island.construction_label = grp.group_label
			island.top_topology = grp.recommended_topology
		elif active_grp:
			island.enable_construction = chk_enable_const.button_pressed
			island.construction_group = active_grp
			island.construction_label = active_grp.group_label
			island.top_topology = active_grp.recommended_topology
		else:
			island.top_topology = rng.randi() % IslandConstructionGroup.TopTopology.size() as IslandConstructionGroup.TopTopology

		spawned_islands.append(island)

	parent.add_child(container, true)
	container.owner = root
	for isl in spawned_islands:
		container.add_child(isl, true)
		isl.owner = root
		isl.generate_island()

	editor_interface.get_selection().clear()
	editor_interface.get_selection().add_node(container)
