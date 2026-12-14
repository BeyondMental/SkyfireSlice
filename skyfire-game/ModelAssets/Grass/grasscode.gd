extends MultiMeshInstance3D

# Drag and drop your Player node here in the Inspector
@export var player_path: NodePath

var player: Node3D
var grass_material: ShaderMaterial

func _ready():
	# 1. Get the player node
	if player_path:
		player = get_node(player_path)
	
	# 2. Locate the ShaderMaterial
	# Priority 1: Check if it's set in "Material Override" on the GeometryInstance section
	grass_material = material_override as ShaderMaterial
	
	# Priority 2: Check if it's set on the actual Mesh resource inside the MultiMesh
	if not grass_material and multimesh and multimesh.mesh:
		grass_material = multimesh.mesh.surface_get_material(0) as ShaderMaterial
		
	# Error check to help you debug if nothing happens
	if not grass_material:
		push_warning("Grass ShaderMaterial not found! Make sure it is assigned to the Mesh or Material Override.")

func _process(_delta):
	# Update the shader parameter every frame
	if player and grass_material:
		grass_material.set_shader_parameter("player_position", player.global_position)
