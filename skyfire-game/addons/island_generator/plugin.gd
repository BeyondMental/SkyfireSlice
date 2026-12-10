@tool
extends EditorPlugin

const DockScript := preload("res://addons/island_generator/archipelago_dock.gd")
const IslandScript := preload("res://addons/island_generator/floating_island.gd")

var dock: Control

func _enter_tree() -> void:
	var icon := get_editor_interface().get_editor_theme().get_icon("StaticBody3D", "EditorIcons")
	add_custom_type("FloatingIsland", "StaticBody3D", IslandScript, icon)

	dock = DockScript.new()
	dock.name = "Island Generator"
	dock.editor_interface = get_editor_interface()
	dock.undo_redo = get_undo_redo()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, dock)

	get_editor_interface().get_selection().selection_changed.connect(_on_selection_changed)
	_on_selection_changed()

func _exit_tree() -> void:
	if get_editor_interface().get_selection().selection_changed.is_connected(_on_selection_changed):
		get_editor_interface().get_selection().selection_changed.disconnect(_on_selection_changed)

	remove_custom_type("FloatingIsland")
	if dock:
		remove_control_from_docks(dock)
		dock.queue_free()
		dock = null

func _on_selection_changed() -> void:
	if not dock:
		return
	var selected := get_editor_interface().get_selection().get_selected_nodes()
	for node in selected:
		if node is FloatingIsland:
			dock.set_selected_island(node as FloatingIsland)
			return
		# Also resolve if user clicked the child MeshInstance3D or a placed Structure inside an island
		var parent := node.get_parent()
		while parent:
			if parent is FloatingIsland:
				dock.set_selected_island(parent as FloatingIsland)
				return
			parent = parent.get_parent()
	dock.set_selected_island(null)
