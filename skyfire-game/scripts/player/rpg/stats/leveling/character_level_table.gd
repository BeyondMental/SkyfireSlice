@tool
class_name CharacterLevelTable
extends Resource

enum GrowthPreset { CUSTOM, THAIS, MAMBO, GUNDA, LEILANI }

@export var character_id: StringName = &"thais"
@export var milestones: Array[LevelMilestone] = []

@export_group("Inspector Level Curve Tool")
@export var growth_preset: GrowthPreset = GrowthPreset.THAIS
@export_range(2, 50) var generate_up_to_level: int = 12
@export var base_xp_requirement: int = 100
@export var xp_curve_exponent: float = 1.45

@export_tool_button("Add Next Level Milestone") var add_level_btn: Callable = add_next_milestone
@export_tool_button("Sort & Validate Milestones") var sort_table_btn: Callable = sort_and_validate
@export_tool_button("Generate Preset Curve") var generate_curve_btn: Callable = generate_preset_curve

# Appends the next sequential level milestone with scaled XP in the Inspector
func add_next_milestone() -> void:
	sort_and_validate()
	var next_lvl := 2
	if not milestones.is_empty():
		next_lvl = milestones[-1].level + 1

	var entry := LevelMilestone.new()
	entry.level = next_lvl
	entry.xp_required = _calculate_curve_xp(next_lvl)
	entry.stat_buffs = _build_preset_stat_buff(growth_preset, next_lvl)
	milestones.append(entry)

	emit_changed()
	notify_property_list_changed()

# Orders entries by level ascending and ensures XP thresholds strictly increase
func sort_and_validate() -> void:
	var valid_entries: Array[LevelMilestone] = []
	for m in milestones:
		if m != null:
			if m.stat_buffs == null:
				m.stat_buffs = StatBlock.new()
			valid_entries.append(m)

	valid_entries.sort_custom(func(a: LevelMilestone, b: LevelMilestone) -> bool:
		return a.level < b.level
	)

	var prev_xp := 0
	var seen_levels: Dictionary = {}
	for m in valid_entries:
		if seen_levels.has(m.level):
			push_warning("CharacterLevelTable (%s): Duplicate milestone for level %d." % [character_id, m.level])
		seen_levels[m.level] = true
		if m.xp_required <= prev_xp:
			m.xp_required = prev_xp + base_xp_requirement
		prev_xp = m.xp_required

	milestones = valid_entries
	emit_changed()
	notify_property_list_changed()

# Builds levels 2..generate_up_to_level while keeping any unlocked_spells already assigned
func generate_preset_curve() -> void:
	var existing_spells_by_level: Dictionary = {}
	for m in milestones:
		if m != null and not m.unlocked_spells.is_empty():
			existing_spells_by_level[m.level] = m.unlocked_spells.duplicate()

	match growth_preset:
		GrowthPreset.THAIS:
			character_id = &"thais"
		GrowthPreset.MAMBO:
			character_id = &"mambo"
		GrowthPreset.GUNDA:
			character_id = &"gunda"
		GrowthPreset.LEILANI:
			character_id = &"leilani"

	var rebuilt: Array[LevelMilestone] = []
	for lvl in range(2, generate_up_to_level + 1):
		var entry := LevelMilestone.new()
		entry.level = lvl
		entry.xp_required = _calculate_curve_xp(lvl)
		entry.stat_buffs = _build_preset_stat_buff(growth_preset, lvl)
		if existing_spells_by_level.has(lvl):
			var saved_spells: Array[PackedScene] = existing_spells_by_level[lvl]
			entry.unlocked_spells = saved_spells
		rebuilt.append(entry)

	milestones = rebuilt
	emit_changed()
	notify_property_list_changed()

# Returns all milestones crossed when advancing from old_level to total_xp
func get_newly_reached_milestones(old_level: int, total_xp: int) -> Array[LevelMilestone]:
	var unlocked: Array[LevelMilestone] = []
	for m in milestones:
		if m != null and m.level > old_level and total_xp >= m.xp_required:
			unlocked.append(m)
	unlocked.sort_custom(func(a: LevelMilestone, b: LevelMilestone) -> bool:
		return a.level < b.level
	)
	return unlocked

# Returns cumulative XP needed for the next level, or -1 if at max configured level
func get_xp_for_next_level(current_level: int) -> int:
	for m in milestones:
		if m != null and m.level > current_level:
			return m.xp_required
	return -1

func _calculate_curve_xp(target_level: int) -> int:
	var step := float(maxi(1, target_level - 1))
	return int(round(float(base_xp_requirement) * pow(step, xp_curve_exponent)))

func _build_preset_stat_buff(preset: GrowthPreset, target_level: int) -> StatBlock:
	var b := StatBlock.new()
	var even_lvl := (target_level % 2) == 0

	match preset:
		GrowthPreset.THAIS:
			b.max_hp = 12
			b.max_mana = 10
			b.speed = 1 if even_lvl else 0
			b.attack = 1
			b.magic_attack = 5
			b.crit_rate = 0.005
			b.crit_damage = 0.02
			b.defense = 1
			b.magic_defense = 3
		GrowthPreset.MAMBO:
			b.max_hp = 15
			b.max_mana = 9
			b.speed = 1
			b.attack = 1
			b.magic_attack = 3
			b.crit_rate = 0.005
			b.crit_damage = 0.01
			b.defense = 2
			b.magic_defense = 2
		GrowthPreset.GUNDA:
			b.max_hp = 24
			b.max_mana = 4
			b.speed = 1 if even_lvl else 0
			b.attack = 5
			b.magic_attack = 2
			b.crit_rate = 0.008
			b.crit_damage = 0.02
			b.defense = 4
			b.magic_defense = 1
		GrowthPreset.LEILANI:
			b.max_hp = 14
			b.max_mana = 11
			b.speed = 0 if (target_level % 5 == 0) else 1
			b.attack = 1
			b.magic_attack = 4
			b.crit_rate = 0.004
			b.crit_damage = 0.01
			b.defense = 2
			b.magic_defense = 4
	return b
