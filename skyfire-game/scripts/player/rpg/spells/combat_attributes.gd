class_name CombatAttributes
extends Node

signal stats_changed
signal vitals_changed(current_hp: int, max_hp: int, current_mana: int, max_mana: int)
signal equipment_changed(slot: EquipmentItem.SlotType, old_item: EquipmentItem, new_item: EquipmentItem)
signal leveled_up(new_level: int)
signal defeated

@export var character_id_override: StringName = &""
@export var level: int = 1
@export var current_xp: int = 0
@export var base_stats: StatBlock

@export_group("Starting Equipment")
@export var weapon: EquipmentItem
@export var armor: EquipmentItem
@export var accessory: EquipmentItem

@export_group("Node Links")
@export var spell_container: SpellContainer

var level_bonus_stats: StatBlock = StatBlock.new()
var combat_modifier_stats: StatBlock = StatBlock.new()
var effective_stats: StatBlock = StatBlock.new()

var current_hp: int = 1
var current_mana: int = 0

func _ready() -> void:
	if base_stats == null:
		base_stats = StatBlock.create_character_defaults()
	if spell_container == null and get_parent() != null:
		spell_container = get_parent().get_node_or_null("Spells") as SpellContainer

	_validate_and_bind_starting_gear()
	recalculate_stats(false)
	current_hp = get_max_hp()
	current_mana = get_max_mana()
	vitals_changed.emit(current_hp, get_max_hp(), current_mana, get_max_mana())

func get_owner_character_id() -> StringName:
	if character_id_override != &"":
		return character_id_override
	if owner != null and "character_id" in owner:
		return owner.character_id
	return &""

# Recomputes total stats from base, level ups, 3 gear slots, and active combat modifiers
func recalculate_stats(emit_signals: bool = true) -> void:
	var prev_max_hp := effective_stats.max_hp
	var prev_max_mana := effective_stats.max_mana

	var total := StatBlock.new()
	total.add_in_place(base_stats)
	total.add_in_place(level_bonus_stats)

	if weapon != null:
		total.add_in_place(weapon.get_effective_stats())
	if armor != null:
		total.add_in_place(armor.get_effective_stats())
	if accessory != null:
		total.add_in_place(accessory.get_effective_stats())

	total.add_in_place(combat_modifier_stats)
	total.clamp_as_final_stats()
	effective_stats = total

	current_hp = clampi(current_hp, 0, effective_stats.max_hp)
	current_mana = clampi(current_mana, 0, effective_stats.max_mana)

	if emit_signals:
		stats_changed.emit()
		if effective_stats.max_hp != prev_max_hp or effective_stats.max_mana != prev_max_mana:
			vitals_changed.emit(current_hp, effective_stats.max_hp, current_mana, effective_stats.max_mana)

func can_equip(item: EquipmentItem) -> bool:
	if item == null:
		return false
	return item.can_be_equipped_by(get_owner_character_id())

# Equips item into its matching slot, returning any displaced item for PartyManager inventory storage
func equip_item(item: EquipmentItem) -> Dictionary:
	if not can_equip(item):
		return {"success": false, "previous_item": null}

	var old_item := unequip_slot(item.slot_type, false)
	_set_slot_reference(item.slot_type, item)
	_bind_item(item)

	recalculate_stats()
	equipment_changed.emit(item.slot_type, old_item, item)
	return {"success": true, "previous_item": old_item}

func unequip_slot(slot: EquipmentItem.SlotType, refresh_now: bool = true) -> EquipmentItem:
	var existing := get_equipped_item(slot)
	if existing == null:
		return null

	_unbind_item(existing)
	_set_slot_reference(slot, null)

	if refresh_now:
		recalculate_stats()
		equipment_changed.emit(slot, existing, null)
	return existing

func get_equipped_item(slot: EquipmentItem.SlotType) -> EquipmentItem:
	match slot:
		EquipmentItem.SlotType.WEAPON:
			return weapon
		EquipmentItem.SlotType.ARMOR:
			return armor
		EquipmentItem.SlotType.ACCESSORY:
			return accessory
	return null

func get_max_hp() -> int:
	return effective_stats.max_hp

func get_max_mana() -> int:
	return effective_stats.max_mana

func get_speed() -> int:
	return effective_stats.speed

func get_attack() -> int:
	return effective_stats.attack

func get_magic_attack() -> int:
	return effective_stats.magic_attack

func get_crit_rate() -> float:
	return effective_stats.crit_rate

func get_crit_damage() -> float:
	return effective_stats.crit_damage

func get_defense() -> int:
	return effective_stats.defense

func get_magic_defense() -> int:
	return effective_stats.magic_defense

# Derives hex movement allowance per turn from effective speed
func get_hex_move_budget() -> int:
	return maxi(2, int(effective_stats.speed / 4.0))

# Deterministic physical attack preview for hovering adjacent enemies in combat
func calculate_basic_attack_preview(target: CombatAttributes) -> int:
	var raw := float(get_attack())
	if target != null:
		var mitigation := 100.0 / (100.0 + maxf(0.0, float(target.get_defense())))
		raw *= mitigation
	return maxi(1, int(round(raw)))

# Rolls physical standard attack with crit chance and crit damage multiplier
func roll_basic_attack(target: CombatAttributes) -> Dictionary:
	var amount := calculate_basic_attack_preview(target)
	var is_crit := randf() < get_crit_rate()
	if is_crit:
		amount = maxi(1, int(round(float(amount) * get_crit_damage())))
	return {"amount": amount, "is_crit": is_crit}

func preview_spell_on(spell: Spell, target: CombatAttributes = null) -> int:
	if spell == null:
		return 0
	return spell.calculate_expected_amount(effective_stats, target.effective_stats if target != null else null)

func apply_damage(amount: int) -> int:
	if amount <= 0 or current_hp <= 0:
		return 0
	var prev := current_hp
	current_hp = maxi(0, current_hp - amount)
	vitals_changed.emit(current_hp, get_max_hp(), current_mana, get_max_mana())
	if current_hp == 0:
		defeated.emit()
	return prev - current_hp

func heal(amount: int) -> int:
	if amount <= 0 or current_hp <= 0:
		return 0
	var prev := current_hp
	current_hp = mini(get_max_hp(), current_hp + amount)
	vitals_changed.emit(current_hp, get_max_hp(), current_mana, get_max_mana())
	return current_hp - prev

func spend_mana(cost: int) -> bool:
	if cost < 0 or current_mana < cost:
		return false
	current_mana -= cost
	vitals_changed.emit(current_hp, get_max_hp(), current_mana, get_max_mana())
	return true

func restore_mana(amount: int) -> void:
	if amount <= 0:
		return
	current_mana = mini(get_max_mana(), current_mana + amount)
	vitals_changed.emit(current_hp, get_max_hp(), current_mana, get_max_mana())

func restore_all_vitals() -> void:
	current_hp = get_max_hp()
	current_mana = get_max_mana()
	vitals_changed.emit(current_hp, get_max_hp(), current_mana, get_max_mana())

# Applies permanent level-up rewards pushed by PartyManager
func apply_level_milestone(new_level: int, stat_buffs: StatBlock, unlocked_spells: Array[PackedScene] = []) -> void:
	var old_max_hp := get_max_hp()
	var old_max_mana := get_max_mana()

	level = maxi(level, new_level)
	if stat_buffs != null:
		level_bonus_stats.add_in_place(stat_buffs)

	if spell_container != null:
		for spell_scene in unlocked_spells:
			spell_container.add_innate_spell(spell_scene)

	recalculate_stats(false)
	current_hp = mini(get_max_hp(), current_hp + maxi(0, get_max_hp() - old_max_hp))
	current_mana = mini(get_max_mana(), current_mana + maxi(0, get_max_mana() - old_max_mana))

	stats_changed.emit()
	vitals_changed.emit(current_hp, get_max_hp(), current_mana, get_max_mana())
	leveled_up.emit(level)

# Receives aggregated temporary combat buffs and debuffs from CombatManager
func set_combat_stat_modifiers(modifier_sum: StatBlock) -> void:
	combat_modifier_stats = modifier_sum if modifier_sum != null else StatBlock.new()
	recalculate_stats()

func clear_combat_stat_modifiers() -> void:
	combat_modifier_stats = StatBlock.new()
	recalculate_stats()

func _set_slot_reference(slot: EquipmentItem.SlotType, item: EquipmentItem) -> void:
	match slot:
		EquipmentItem.SlotType.WEAPON:
			weapon = item
		EquipmentItem.SlotType.ARMOR:
			armor = item
		EquipmentItem.SlotType.ACCESSORY:
			accessory = item

func _bind_item(item: EquipmentItem) -> void:
	if item == null:
		return
	if not item.changed.is_connected(_on_equipped_item_upgraded):
		item.changed.connect(_on_equipped_item_upgraded)
	if spell_container != null:
		spell_container.grant_equipment_spells(item)

func _unbind_item(item: EquipmentItem) -> void:
	if item == null:
		return
	if item.changed.is_connected(_on_equipped_item_upgraded):
		item.changed.disconnect(_on_equipped_item_upgraded)
	if spell_container != null:
		spell_container.revoke_equipment_spells(item)

func _validate_and_bind_starting_gear() -> void:
	if weapon != null:
		if weapon.slot_type == EquipmentItem.SlotType.WEAPON and can_equip(weapon):
			_bind_item(weapon)
		else:
			push_warning("Starting weapon rejected due to slot or character lock mismatch.")
			weapon = null
	if armor != null:
		if armor.slot_type == EquipmentItem.SlotType.ARMOR:
			_bind_item(armor)
		else:
			armor = null
	if accessory != null:
		if accessory.slot_type == EquipmentItem.SlotType.ACCESSORY:
			_bind_item(accessory)
		else:
			accessory = null

func _on_equipped_item_upgraded() -> void:
	recalculate_stats()
