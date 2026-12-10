class_name Spell
extends Node

enum Element { NONE, ELECTRICITY, WATER, WIND, EARTH, FIRE }
enum TargetType { FOES, FRIENDS, SELF, ALL_UNITS }
enum StatDuration { NONE, END_OF_TURN, END_OF_COMBAT }

@export_group("Identity")
@export var spell_id: StringName = &""
@export var spell_name: String = "New Spell"
@export_multiline var description: String = ""
@export var icon: Texture2D

@export_group("Power & Cost")
@export var mana_cost: int = 5
@export var base_spell_damage: float = 1.0
@export var is_healing: bool = false
@export var element: Element = Element.FIRE
@export var can_crit: bool = true
@export var ignores_magic_defense: bool = false

@export_group("Hex Targeting")
# Range 0 allows targeting any valid hex on the arena
@export var cast_range: int = 3
@export var aoe_radius: int = 0
@export var target_type: TargetType = TargetType.FOES
@export var can_target_empty_hex: bool = false

@export_group("Visuals & Animation")
@export var cast_particles: PackedScene
@export var projectile_particles: PackedScene
@export var impact_particles: PackedScene
@export var vfx_height_offset: float = 1.0
@export var cast_animation: StringName = &"cast"

@export_group("Stat Changes")
@export var modifies_stats: bool = false
@export var stat_changes: StatBlock
@export var stat_duration: StatDuration = StatDuration.END_OF_TURN

# Tracks source equipment if this spell node was granted by equipped gear
var granted_by_item: EquipmentItem = null

func get_unique_key() -> StringName:
	if spell_id != &"":
		return spell_id
	return StringName(spell_name.to_lower())

func is_in_range(hex_distance: int) -> bool:
	return cast_range <= 0 or hex_distance <= cast_range

func is_valid_unit_target(caster_is_player_side: bool, target_is_player_side: bool, is_self: bool) -> bool:
	match target_type:
		TargetType.SELF:
			return is_self
		TargetType.FRIENDS:
			return caster_is_player_side == target_is_player_side
		TargetType.FOES:
			return caster_is_player_side != target_is_player_side
		TargetType.ALL_UNITS:
			return true
	return false

# Deterministic pre-crit estimate used for combat hover previews
func calculate_expected_amount(caster_stats: StatBlock, target_stats: StatBlock = null) -> int:
	if caster_stats == null or base_spell_damage <= 0.0:
		return 0

	var raw := base_spell_damage * float(caster_stats.magic_attack)
	if is_healing:
		return maxi(1, int(round(raw)))

	if not ignores_magic_defense and target_stats != null:
		var mitigation := 100.0 / (100.0 + maxf(0.0, float(target_stats.magic_defense)))
		raw *= mitigation

	return maxi(1, int(round(raw)))

# Rolls final spell output including critical hits for combat resolution
func roll_spell_output(caster_stats: StatBlock, target_stats: StatBlock = null) -> Dictionary:
	var amount := calculate_expected_amount(caster_stats, target_stats)
	var is_crit := false

	if amount > 0 and can_crit and caster_stats != null:
		if randf() < caster_stats.crit_rate:
			is_crit = true
			amount = maxi(1, int(round(float(amount) * caster_stats.crit_damage)))

	return {
		"amount": amount,
		"is_crit": is_crit,
		"is_healing": is_healing,
		"element": element
	}

# Packages temporary stat buffs or debuffs for CombatManager to track and expire
func build_stat_modifier_payload(caster: Node) -> Dictionary:
	if not modifies_stats or stat_changes == null or stat_duration == StatDuration.NONE:
		return {}
	return {
		"source_id": get_unique_key(),
		"source_name": spell_name,
		"caster": caster,
		"stat_delta": stat_changes.duplicate() as StatBlock,
		"duration": stat_duration
	}

func spawn_cast_vfx(world_parent: Node, world_pos: Vector3) -> void:
	_spawn_particle_scene(cast_particles, world_parent, world_pos)

func spawn_impact_vfx(world_parent: Node, world_pos: Vector3) -> void:
	_spawn_particle_scene(impact_particles, world_parent, world_pos)

func _spawn_particle_scene(scene: PackedScene, world_parent: Node, world_pos: Vector3) -> void:
	if scene == null or world_parent == null:
		return
	var inst := scene.instantiate()
	world_parent.add_child(inst)
	if inst is Node3D:
		inst.global_position = world_pos + Vector3(0.0, vfx_height_offset, 0.0)
	if inst is GPUParticles3D or inst is CPUParticles3D:
		inst.emitting = true
		inst.finished.connect(inst.queue_free)
