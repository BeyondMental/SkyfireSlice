@tool
class_name IslandPropEntry
extends Resource

enum PlacementZone {
	ANYWHERE,
	CENTER_FOCAL,
	MID_RING,
	PERIMETER_EDGE
}

enum OrientationMode {
	RANDOM_YAW,
	FACE_FRONT_VIEW,
	FACE_ISLAND_CENTER,
	FACE_OUTWARD
}

@export var enabled: bool = true:
	set(v): enabled = v; emit_changed()

@export var prop_label: String = "Structure":
	set(v): prop_label = v; emit_changed()

@export var scene: PackedScene:
	set(v): scene = v; emit_changed()

@export var size: Vector3 = Vector3(3.0, 3.0, 3.0):
	set(v): size = v; emit_changed()

@export_range(0.0, 10.0, 0.1) var clearance_padding: float = 0.5:
	set(v): clearance_padding = v; emit_changed()

@export_group("Spawn Rules")
@export var placement_zone: PlacementZone = PlacementZone.ANYWHERE:
	set(v): placement_zone = v; emit_changed()
@export var orientation_mode: OrientationMode = OrientationMode.RANDOM_YAW:
	set(v): orientation_mode = v; emit_changed()
@export_range(0, 50, 1) var min_count: int = 0:
	set(v): min_count = v; emit_changed()
@export_range(1, 100, 1) var max_count: int = 3:
	set(v): max_count = v; emit_changed()
@export_range(0.05, 10.0, 0.05) var spawn_weight: float = 1.0:
	set(v): spawn_weight = v; emit_changed()

@export_group("Surface Alignment")
@export_range(0.0, 60.0, 1.0) var max_slope_degrees: float = 25.0:
	set(v): max_slope_degrees = v; emit_changed()
@export var align_to_slope: bool = false:
	set(v): align_to_slope = v; emit_changed()
@export_range(-5.0, 5.0, 0.05) var y_offset: float = -0.05:
	set(v): y_offset = v; emit_changed()
@export_range(0.5, 2.0, 0.05) var min_scale: float = 0.95:
	set(v): min_scale = v; emit_changed()
@export_range(0.5, 2.0, 0.05) var max_scale: float = 1.05:
	set(v): max_scale = v; emit_changed()

# Measures visual AABB of the scene to populate size automatically
func estimate_size_from_scene() -> Vector3:
	if not scene:
		return size
	var inst := scene.instantiate()
	var combined_aabb := AABB()
	var found := false
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is VisualInstance3D:
			var vi := n as VisualInstance3D
			var local_aabb := vi.get_aabb()
			var xform := Transform3D.IDENTITY
			var curr: Node = vi
			while curr and curr != inst:
				if curr is Node3D:
					xform = (curr as Node3D).transform * xform
				curr = curr.get_parent()
			var world_aabb := xform * local_aabb
			if not found:
				combined_aabb = world_aabb
				found = true
			else:
				combined_aabb = combined_aabb.merge(world_aabb)
		for child in n.get_children():
			stack.append(child)
	inst.free()
	if found and combined_aabb.size.length_squared() > 0.001:
		size = Vector3(
			snappedf(maxf(combined_aabb.size.x, 0.2), 0.1),
			snappedf(maxf(combined_aabb.size.y, 0.2), 0.1),
			snappedf(maxf(combined_aabb.size.z, 0.2), 0.1)
		)
	return size
