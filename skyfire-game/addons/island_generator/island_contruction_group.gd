@tool
class_name IslandConstructionGroup
extends Resource

enum TopTopology {
	NATURAL_HILLS,
	FLAT_PLATEAU,
	TERRACED,
	CRATER_BASIN,
	CROWN_PEAK,
	SHATTERED_TILT
}

@export var group_label: String = "village"
@export var folder_path: String = ""
@export var recommended_topology: TopTopology = TopTopology.FLAT_PLATEAU
@export_range(1, 100, 1) var max_total_structures: int = 14
@export_range(0.0, 10.0, 0.1) var rim_safety_margin: float = 1.2
@export var props: Array[IslandPropEntry] = []

# Scans the group folder and keeps props synced with all scene files inside it
func sync_scenes_from_folder() -> bool:
	if folder_path.is_empty() or not DirAccess.dir_exists_absolute(folder_path):
		return false

	var base_dir := folder_path if folder_path.ends_with("/") else folder_path + "/"
	var found_paths: PackedStringArray = []

	var dir := DirAccess.open(base_dir)
	if not dir:
		return false

	dir.list_dir_begin()
	var fname := dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir():
			var clean_name := fname.trim_suffix(".remap")
			if clean_name.ends_with(".tscn") or clean_name.ends_with(".scn"):
				var full_path := base_dir + clean_name
				if not found_paths.has(full_path):
					found_paths.append(full_path)
		fname = dir.get_next()
	dir.list_dir_end()

	found_paths.sort()

	var existing_by_path: Dictionary = {}
	for entry in props:
		if entry and entry.scene and not entry.scene.resource_path.is_empty():
			existing_by_path[entry.scene.resource_path] = entry

	var updated_props: Array[IslandPropEntry] = []
	var changed := false

	for scene_path in found_paths:
		if existing_by_path.has(scene_path):
			updated_props.append(existing_by_path[scene_path])
		else:
			var packed := ResourceLoader.load(scene_path) as PackedScene
			if packed:
				var entry := IslandPropEntry.new()
				entry.prop_label = scene_path.get_file().get_basename()
				entry.scene = packed
				entry.estimate_size_from_scene()
				updated_props.append(entry)
				changed = true

	if updated_props.size() != props.size():
		changed = true
	else:
		for i in range(props.size()):
			if props[i] != updated_props[i]:
				changed = true
				break

	if changed:
		props = updated_props
		if Engine.is_editor_hint() and not resource_path.is_empty():
			ResourceSaver.save(self, resource_path)

	return changed
