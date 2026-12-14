@tool
extends StaticBody3D

# --- Actions ---
@export var regenerate_island: bool = false:
	set(value):
		if value: 
			generate_island()
		regenerate_island = false

@export var refresh_decorations: bool = false:
	set(value):
		if value: 
			_dirty_decorations = true
		refresh_decorations = false

@export var lock_mesh: bool = false:
	set(value):
		lock_mesh = value
		notify_property_list_changed()
		if not lock_mesh:
			_request_generate()

# Hidden data storage so the island remembers its shape when locked or saved
@export var _cached_rock_points: Array = []
@export var _cached_grass_grid: Array = []

# --- Materials ---
@export_group("Materials")
@export var grass_material: Material:
	set(value): grass_material = value; _request_generate()
@export var rock_material: Material:
	set(value): rock_material = value; _request_generate()

# --- Dimensions ---
@export_group("Island Dimensions")
@export_range(1.0, 200.0, 0.1) var island_radius: float = 10.0:
	set(value): island_radius = value; _request_generate()
@export_range(1.0, 200.0, 0.1) var island_height: float = 12.0:
	set(value): island_height = value; _request_generate()
@export_range(0.1, 5.0, 0.1) var grass_thickness: float = 1.0:
	set(value): grass_thickness = value; _request_generate()
@export_range(0.0, 5.0, 0.1) var overhang_width: float = 1.5:
	set(value): overhang_width = value; _request_generate()
@export_range(0.1, 3.0, 0.1) var overhang_jitter: float = 0.5:
	set(value): overhang_jitter = value; _request_generate()

@export var vertical_profile: Curve:
	set(value): 
		vertical_profile = value
		if vertical_profile:
			if not vertical_profile.changed.is_connected(_request_generate):
				vertical_profile.changed.connect(_request_generate)
		_request_generate()

@export var shape_curve: Curve:
	set(value):
		shape_curve = value
		if shape_curve:
			if not shape_curve.changed.is_connected(_request_generate):
				shape_curve.changed.connect(_request_generate)
		_request_generate()

@export_range(0.0, 10.0, 0.1) var skew_strength: float = 4.0:
	set(value): skew_strength = value; _request_generate()

# --- Noise & Detail ---
@export_group("Noise & Detail")
@export_range(0.0, 50.0, 0.05) var noise_strength: float = 2.0:
	set(value): noise_strength = value; _request_generate()
@export_range(0.01, 1.0, 0.01) var noise_scale: float = 0.15:
	set(value): noise_scale = value; _request_generate()
@export var noise_seed: int = 0:
	set(value): noise_seed = value; _request_generate()
@export_range(0.0, 20.0, 0.1) var grass_bump_strength: float = 1.5:
	set(value): grass_bump_strength = value; _request_generate()
@export_range(0.1, 5.0, 0.1) var grass_noise_scale: float = 20.0: 
	set(value): grass_noise_scale = value; _request_generate()

# --- Mesh Resolution ---
@export_group("Mesh Resolution")
@export_range(8, 128, 1) var radial_segments: int = 64:
	set(value): radial_segments = value; _request_generate()
@export_range(4, 64, 1) var vertical_rings: int = 24:
	set(value): vertical_rings = value; _request_generate()
@export_range(1, 32, 1) var grass_rings: int = 5:
	set(value): grass_rings = value; _request_generate()

# --- Rock Decorations ---
@export_group("Rock Decorations")
@export var rock_decorations: Array[Mesh] = []:
	set(value): rock_decorations = value; _dirty_decorations = true
@export_range(0, 500, 1) var decoration_count: int = 50:
	set(value): decoration_count = value; _dirty_decorations = true
@export_range(0.1, 5.0, 0.1) var min_scale: float = 0.5:
	set(value): min_scale = value; _dirty_decorations = true
@export_range(0.1, 5.0, 0.1) var max_scale: float = 1.5:
	set(value): max_scale = value; _dirty_decorations = true

# --- Grass Decorations ---
@export_group("Grass Decorations")
@export var grass_mesh: Mesh:
	set(value): grass_mesh = value; _dirty_decorations = true
@export var grass_mesh_material: Material:
	set(value): grass_mesh_material = value; _dirty_decorations = true
@export_range(0, 100, 1) var grass_per_quad: int = 3:
	set(value): grass_per_quad = value; _dirty_decorations = true
@export var detect_overhead_models: bool = true:
	set(value): detect_overhead_models = value; _dirty_decorations = true
@export_flags_3d_physics var obstacle_collision_mask: int = 1:
	set(value): obstacle_collision_mask = value; _dirty_decorations = true

# --- Grass Masking ---
@export_group("Grass Masking")
@export var grass_mask_texture: Texture2D:
	set(value): grass_mask_texture = value; _dirty_decorations = true
@export_subgroup("Vertex Painting Mask")
@export var use_vertex_color_mask: bool = true:
	set(value): use_vertex_color_mask = value; _dirty_decorations = true
@export_range(0.0, 1.0, 0.05) var mask_threshold: float = 0.2:
	set(value): mask_threshold = value; _dirty_decorations = true

# --- Internal ---
var _noise: FastNoiseLite
var _dirty: bool = false
var _dirty_decorations: bool = false

const MESH_NAME = "IslandMesh"
const COLLISION_NAME = "IslandCol"
const DECOR_NAME = "Decorations"

func _validate_property(property: Dictionary):
	if property.name in ["_cached_rock_points", "_cached_grass_grid"]:
		property.usage = PROPERTY_USAGE_NO_EDITOR | PROPERTY_USAGE_STORAGE
		
	if lock_mesh:
		var hidden_props = [
			"grass_material", "rock_material", "island_radius", "island_height",
			"grass_thickness", "overhang_width", "overhang_jitter", "vertical_profile",
			"shape_curve", "skew_strength", "noise_strength", "noise_scale", "noise_seed",
			"radial_segments", "vertical_rings", "grass_rings", "grass_bump_strength",
			"grass_noise_scale"
		]
		if property.name in hidden_props:
			property.usage = PROPERTY_USAGE_NO_EDITOR | PROPERTY_USAGE_STORAGE

func _ready():
	call_deferred("generate_island")

func _process(_delta):
	if _dirty:
		_dirty = false
		generate_island()
	elif _dirty_decorations:
		_dirty_decorations = false
		generate_decorations()

func _request_generate():
	if not lock_mesh:
		_dirty = true

func _ensure_noise():
	if not _noise:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_PERLIN
		_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		_noise.fractal_octaves = 3

func generate_island():
	_ensure_noise()

	var mesh_instance: MeshInstance3D
	var collision_shape: CollisionShape3D

	if has_node(MESH_NAME):
		mesh_instance = get_node(MESH_NAME)
	else:
		mesh_instance = MeshInstance3D.new()
		mesh_instance.name = MESH_NAME
		add_child(mesh_instance)
		if Engine.is_editor_hint() and get_tree() and get_tree().edited_scene_root:
			mesh_instance.owner = get_tree().edited_scene_root

	if has_node(COLLISION_NAME):
		collision_shape = get_node(COLLISION_NAME)
	else:
		collision_shape = CollisionShape3D.new()
		collision_shape.name = COLLISION_NAME
		add_child(collision_shape)
		if Engine.is_editor_hint() and get_tree() and get_tree().edited_scene_root:
			collision_shape.owner = get_tree().edited_scene_root

	var grass_grid = []
	var rock_surface_points = []

	if not lock_mesh:
		_noise.seed = noise_seed
		_noise.frequency = noise_scale * (10.0 / max(island_radius, 0.1))

		var st = SurfaceTool.new()
		
		# ==========================================
		# GRASS
		# ==========================================
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		
		if grass_material:
			st.set_material(grass_material)
		else:
			var def_mat = StandardMaterial3D.new()
			def_mat.albedo_color = Color(0.2, 0.5, 0.2)
			st.set_material(def_mat)

		var rim_top_positions = []
		var rim_bot_positions = []
		var edge_data = []
		
		for i in range(radial_segments + 1):
			var angle_ratio = float(i) / radial_segments
			var angle = angle_ratio * TAU
			var dir = Vector3(cos(angle), 0, sin(angle))
			
			var shape_mult = 1.0
			if shape_curve:
				shape_mult = shape_curve.sample(angle_ratio) * 2.0
			
			var base_radius_curved = island_radius * shape_mult
			var n_val = _noise.get_noise_2d(dir.x * island_radius, dir.z * island_radius)
			var r_mod = base_radius_curved + (n_val * noise_strength)
			
			edge_data.append({"dir": dir, "r_mod": r_mod})

		for ring in range(grass_rings + 1):
			var ring_ratio = float(ring) / grass_rings
			var current_ring_verts = []
			
			for i in range(radial_segments + 1):
				var data = edge_data[i]
				var current_radius = data.r_mod * ring_ratio
				var pos = data.dir * current_radius
				
				var bump_noise = _noise.get_noise_2d(pos.x * grass_noise_scale, pos.z * grass_noise_scale) 
				var edge_mask = 1.0 - ring_ratio
				pos.y = bump_noise * grass_bump_strength * edge_mask
				
				if ring < grass_rings and i < radial_segments:
					current_ring_verts.append(pos)
				elif ring < grass_rings and i == radial_segments:
					current_ring_verts.append(current_ring_verts[0]) 
				
				var uv_x = remap(pos.x, -island_radius, island_radius, 0, 1)
				var uv_y = remap(pos.z, -island_radius, island_radius, 0, 1)
				
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(uv_x, uv_y))
				st.set_color(Color.WHITE) # Initialize Vertex Color for Nexus
				st.add_vertex(pos)
				
				if ring == grass_rings:
					rim_top_positions.append(pos)
					
					var oh_noise = _noise.get_noise_2d((data.dir.x * island_radius) + 500, (data.dir.z * island_radius) + 500)
					var current_overhang = max(0.1, overhang_width + (oh_noise * overhang_width * 0.8))
					var v_jitter = _noise.get_noise_2d((data.dir.x * island_radius) - 500, (data.dir.z * island_radius) - 500)
					
					var rim_y = pos.y - grass_thickness + (v_jitter * overhang_jitter)
					var pos_bot = data.dir * (data.r_mod - current_overhang)
					pos_bot.y = rim_y
					rim_bot_positions.append(pos_bot)
				
				if ring > 0 and i > 0:
					var current_idx = (ring * (radial_segments + 1)) + i
					var prev_idx = current_idx - 1
					var top_idx = ((ring - 1) * (radial_segments + 1)) + i
					var top_prev_idx = top_idx - 1
					
					st.add_index(top_prev_idx)
					st.add_index(prev_idx)
					st.add_index(current_idx)
					
					st.add_index(top_prev_idx)
					st.add_index(current_idx)
					st.add_index(top_idx)
			
			if ring < grass_rings:
				grass_grid.append(current_ring_verts)

		# --- Side Walls ---
		var current_vert_count = (grass_rings + 1) * (radial_segments + 1)
		
		for i in range(radial_segments):
			var p1 = rim_top_positions[i]        
			var p2 = rim_top_positions[i+1]      
			var p1_bot = rim_bot_positions[i]    
			var p2_bot = rim_bot_positions[i+1]  
			
			var side_normal = (p1 - p1_bot).cross(p2 - p1).normalized()
			st.set_normal(side_normal)
			
			var v1 = p1; var v2 = p2; var v3 = p2_bot; var v4 = p1_bot
			
			var uv_w = 1.0 / radial_segments
			st.set_color(Color.WHITE) # Initialize Vertex Color for Nexus
			st.set_uv(Vector2(i * uv_w, 0)); st.add_vertex(v1)
			st.set_uv(Vector2((i+1) * uv_w, 0)); st.add_vertex(v2)
			st.set_uv(Vector2((i+1) * uv_w, 1)); st.add_vertex(v3)
			st.set_uv(Vector2(i * uv_w, 1)); st.add_vertex(v4)
			
			var base = current_vert_count + (i * 4)
			st.add_index(base); st.add_index(base + 3); st.add_index(base + 1)
			st.add_index(base + 1); st.add_index(base + 3); st.add_index(base + 2)

		var mesh = st.commit()

		# ==========================================
		# ROCK
		# ==========================================
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		
		if rock_material:
			st.set_material(rock_material)
		else:
			var def_rock = StandardMaterial3D.new()
			def_rock.albedo_color = Color(0.35, 0.3, 0.25)
			st.set_material(def_rock)

		var skew_n_x = _noise.get_noise_2d(4242, 4242)
		var skew_n_z = _noise.get_noise_2d(-4242, -4242)
		var tip_skew_vector = Vector3(skew_n_x, 0, skew_n_z) * skew_strength

		var vert_counter = 0
		var prev_ring_start = 0

		var rock_start_profile = []
		var rock_end_profile = []

		for v in range(vertical_rings + 1):
			var v_ratio = float(v) / vertical_rings
			
			var profile_scale = 1.0
			if vertical_profile:
				profile_scale = vertical_profile.sample(v_ratio)
			else:
				profile_scale = pow(1.0 - v_ratio, 0.8)
				
			var base_y = -grass_thickness - (island_height * v_ratio)
			var ring_start = vert_counter
			var current_ring_center = tip_skew_vector * (v_ratio * v_ratio)
			
			for r in range(radial_segments + 1):
				var final_pos = Vector3.ZERO
				
				if v == 0:
					final_pos = rim_bot_positions[r]
				else:
					var angle_ratio = float(r) / radial_segments
					var angle = angle_ratio * TAU
					var dir = Vector3(cos(angle), 0, sin(angle))
					
					var shape_mult = 1.0
					if shape_curve:
						shape_mult = shape_curve.sample(angle_ratio) * 2.0
					var base_radius_curved = island_radius * shape_mult
					
					var n_val = _noise.get_noise_2d(dir.x * island_radius, dir.z * island_radius)
					var r_mod = base_radius_curved + (n_val * noise_strength)
					
					var current_radius = (r_mod - overhang_width) * profile_scale
					var pos = dir * current_radius
					pos.y = base_y
					
					pos += current_ring_center
					
					var n_amp = noise_strength * profile_scale
					var nx = _noise.get_noise_3d(pos.x, pos.y, pos.z) * n_amp
					var ny = _noise.get_noise_3d(pos.x + 100, pos.y, pos.z) * n_amp
					var nz = _noise.get_noise_3d(pos.x, pos.y, pos.z + 100) * n_amp
					
					final_pos = pos + Vector3(nx, ny, nz)
					final_pos.y = min(final_pos.y, -grass_thickness - 0.1)
					
					if v > 1 and v < vertical_rings and r < radial_segments:
						var center_axis = Vector3(current_ring_center.x, final_pos.y, current_ring_center.z)
						var outward_normal = (final_pos - center_axis).normalized()
						rock_surface_points.append({
							"pos": final_pos,
							"normal": outward_normal
						})
				
				if r == 0 and v > 0:
					rock_start_profile.append(final_pos)
				elif r == radial_segments and v > 0:
					rock_end_profile.append(final_pos)
				
				st.set_color(Color.WHITE) # Initialize Vertex Color
				st.set_uv(Vector2(float(r)/radial_segments * 4.0, v_ratio))
				st.add_vertex(final_pos)
				vert_counter += 1
				
				if v > 0 and r > 0:
					var curr = ring_start + r
					var prev = prev_ring_start + r
					
					st.add_index(prev - 1); st.add_index(curr - 1); st.add_index(prev)
					st.add_index(prev); st.add_index(curr - 1); st.add_index(curr)
					
			prev_ring_start = ring_start

		if rim_top_positions[0].distance_to(rim_top_positions[radial_segments]) > 0.001:
			var prof0 = [rim_top_positions[0], rim_bot_positions[0]] + rock_start_profile
			var profN = [rim_top_positions[radial_segments], rim_bot_positions[radial_segments]] + rock_end_profile
			
			var base_idx = vert_counter
			for k in range(prof0.size()):
				var uv_y = float(k) / (prof0.size() - 1)
				st.set_color(Color.WHITE)
				st.set_uv(Vector2(0, uv_y)); st.add_vertex(prof0[k])
				st.set_color(Color.WHITE)
				st.set_uv(Vector2(1, uv_y)); st.add_vertex(profN[k])
				
				if k > 0:
					var curr_0 = base_idx + k * 2
					var curr_N = base_idx + k * 2 + 1
					var prev_0 = base_idx + (k - 1) * 2
					var prev_N = base_idx + (k - 1) * 2 + 1
					
					st.add_index(prev_0); st.add_index(curr_N); st.add_index(curr_0)
					st.add_index(prev_0); st.add_index(prev_N); st.add_index(curr_N)
			vert_counter += prof0.size() * 2

		st.generate_normals()
		st.generate_tangents()
		mesh = st.commit(mesh)
		
		mesh_instance.mesh = mesh
		if mesh.get_surface_count() > 0:
			collision_shape.shape = mesh.create_trimesh_shape()

		_cached_grass_grid = grass_grid.duplicate(true)
		_cached_rock_points = rock_surface_points.duplicate(true)
	
	# Pass onto generation
	generate_decorations()

func generate_decorations():
	var decor_node: Node3D
	var mesh_instance: MeshInstance3D = get_node_or_null(MESH_NAME)
	
	if has_node(DECOR_NAME):
		decor_node = get_node(DECOR_NAME)
		for child in decor_node.get_children():
			child.queue_free()
	else:
		decor_node = Node3D.new()
		decor_node.name = DECOR_NAME
		add_child(decor_node)
		if Engine.is_editor_hint() and get_tree() and get_tree().edited_scene_root:
			decor_node.owner = get_tree().edited_scene_root

	var grass_grid = _cached_grass_grid
	var rock_surface_points = _cached_rock_points

	# ==========================================
	# MULTIMESH DECORATIONS (Rocks)
	# ==========================================
	var valid_meshes = []
	for m in rock_decorations:
		if m != null: valid_meshes.append(m)

	if valid_meshes.size() > 0 and decoration_count > 0 and rock_surface_points.size() > 0:
		var rng = RandomNumberGenerator.new()
		rng.seed = noise_seed

		var instances_per_mesh = decoration_count / valid_meshes.size()
		var remainder = decoration_count % valid_meshes.size()

		for m_idx in range(valid_meshes.size()):
			var count = instances_per_mesh + (1 if m_idx < remainder else 0)
			if count <= 0: continue
			
			var mesh_item = valid_meshes[m_idx]
			var mmi = MultiMeshInstance3D.new()
			var mm = MultiMesh.new()
			
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.instance_count = count
			mm.mesh = mesh_item
			mmi.multimesh = mm
			
			decor_node.add_child(mmi)
			if Engine.is_editor_hint() and get_tree() and get_tree().edited_scene_root:
				mmi.owner = get_tree().edited_scene_root

			for i in range(count):
				var rand_idx = rng.randi() % rock_surface_points.size()
				var point_data = rock_surface_points[rand_idx]
				var pos = point_data["pos"]
				var normal = point_data["normal"]

				var t = Transform3D()
				var y_axis = normal 
				
				var x_axis = Vector3.UP.cross(y_axis).normalized()
				if x_axis.length_squared() < 0.001: 
					x_axis = Vector3.RIGHT
					
				var z_axis = x_axis.cross(y_axis).normalized()
				
				t.basis = Basis(x_axis, y_axis, z_axis) 
				t.basis = t.basis.rotated(y_axis, rng.randf() * TAU)
				var s = rng.randf_range(min_scale, max_scale)
				t.basis = t.basis.scaled(Vector3(s, s, s))
				t.origin = pos
				mm.set_instance_transform(i, t)

	# ==========================================
	# GRASS MULTIMESH & MASKING
	# ==========================================
	if grass_mesh and grass_per_quad > 0 and grass_grid.size() > 0:
		var rng = RandomNumberGenerator.new()
		rng.seed = noise_seed
		var final_grass_transforms = [] 
		
		var space_state = get_world_3d().direct_space_state if is_inside_tree() else null
		
		# --- Masking Preparation ---
		var mask_img: Image = null
		if grass_mask_texture:
			mask_img = grass_mask_texture.get_image()
			
		var painted_verts = PackedVector3Array()
		var painted_colors = PackedColorArray()
		
		if use_vertex_color_mask and mesh_instance and mesh_instance.mesh is ArrayMesh:
			if mesh_instance.mesh.get_surface_count() > 0:
				var arrays = mesh_instance.mesh.surface_get_arrays(0) # 0 is grass surface
				if arrays[Mesh.ARRAY_VERTEX] != null and arrays[Mesh.ARRAY_COLOR] != null:
					painted_verts = arrays[Mesh.ARRAY_VERTEX]
					painted_colors = arrays[Mesh.ARRAY_COLOR]

		# --- Placement Loop ---
		for r in range(grass_grid.size() - 1):
			for s in range(radial_segments):
				var v00 = grass_grid[r][s]
				var v10 = grass_grid[r][s+1]
				var v01 = grass_grid[r+1][s]
				var v11 = grass_grid[r+1][s+1]
				
				for g in range(grass_per_quad):
					var u = rng.randf()
					var v = rng.randf()
					
					var top_point = v00.lerp(v10, u)
					var bottom_point = v01.lerp(v11, u )
					var pos = top_point.lerp(bottom_point, v)
					
					var is_valid = true
					
					# 1. Texture Mask Check
					if mask_img and is_valid:
						var uv_x = clamp(remap(pos.x, -island_radius, island_radius, 0.0, 1.0), 0.0, 1.0)
						var uv_y = clamp(remap(pos.z, -island_radius, island_radius, 0.0, 1.0), 0.0, 1.0)
						var px = int(uv_x * (mask_img.get_width() - 1))
						var py = int(uv_y * (mask_img.get_height() - 1))
						var color_sample = mask_img.get_pixel(px, py)
						if color_sample.r < mask_threshold:
							is_valid = false
							
					# 2. Vertex Color Mask Check
					if use_vertex_color_mask and is_valid and painted_verts.size() > 0:
						var closest_dist = INF
						var closest_color = Color.WHITE
						
						# Find nearest painted vertex 
						for v_idx in range(painted_verts.size()):
							var dist = pos.distance_squared_to(painted_verts[v_idx])
							if dist < closest_dist:
								closest_dist = dist
								closest_color = painted_colors[v_idx]
								
						# Check the red channel of the painted vertex color
						if closest_color.r < mask_threshold:
							is_valid = false

					if not is_valid:
						continue # Skip placing this blade of grass

					var blocked = false
					if detect_overhead_models and space_state:
						var global_pos = to_global(pos)
						var ray_start = global_pos + Vector3(0, 3.0, 0)
						var query = PhysicsRayQueryParameters3D.create(ray_start, global_pos)
						query.collision_mask = obstacle_collision_mask
						query.exclude = [self.get_rid()] 
						var result = space_state.intersect_ray(query)
						if result:
							blocked = true
					
					if not blocked:
						var t = Transform3D()
						t.origin = pos
						t = t.rotated_local(Vector3.UP, rng.randf() * TAU)
						var scale_val = rng.randf_range(0.8, 1.2)
						t = t.scaled_local(Vector3(scale_val, scale_val, scale_val))
						final_grass_transforms.append(t)
						
		if final_grass_transforms.size() > 0:
			var grass_mmi = MultiMeshInstance3D.new() 
			grass_mmi.name = "GrassMultiMesh"
			
			if grass_mesh_material:
				grass_mmi.material_override = grass_mesh_material
				
			var gmm = MultiMesh.new()
			gmm.transform_format = MultiMesh.TRANSFORM_3D 
			gmm.instance_count = final_grass_transforms.size()
			gmm.mesh = grass_mesh
			grass_mmi.multimesh = gmm
			
			decor_node.add_child(grass_mmi)
			if Engine.is_editor_hint() and get_tree() and get_tree().edited_scene_root:
				grass_mmi.owner = get_tree().edited_scene_root
				
			for i in range(final_grass_transforms.size()):
				gmm.set_instance_transform(i, final_grass_transforms[i]) 
