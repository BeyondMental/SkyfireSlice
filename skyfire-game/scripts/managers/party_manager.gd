extends Node

signal active_leader_changed(previous_leader_id: StringName, new_leader_id: StringName)
signal active_party_changed(party_ids: Array[StringName])
signal inventory_changed
signal currency_changed(new_amount: int)
signal member_xp_changed(character_id: StringName, current_xp: int, next_level_xp: int)
signal member_leveled_up(character_id: StringName, new_level: int, milestone: LevelMilestone)

const MAX_PARTY_SIZE: int = 4
const VALID_ROSTER_IDS: Array[StringName] = [&"thais", &"mambo", &"gunda", &"leilani"]

@export var active_party_ids: Array[StringName] = [&"thais", &"mambo", &"gunda", &"leilani"]
@export var active_leader_id: StringName = &"thais"
@export var starting_currency: int = 300
@export var starting_inventory: Array[EquipmentItem] = []
@export var level_tables: Array[CharacterLevelTable] = []

var currency: int = 0
var unequipped_gear: Array[EquipmentItem] = []
var roster_nodes: Dictionary = {}
var is_party_locked_in_combat: bool = false

var _level_table_map: Dictionary = {}
var _saved_member_state: Dictionary = {}
var _shared_camera_rig: Node3D

func _ready() -> void:
	currency = starting_currency
	_index_level_tables()

	for template in starting_inventory:
		if template != null:
			unequipped_gear.append(template.create_runtime_copy())

func _unhandled_input(event: InputEvent) -> void:
	if is_party_locked_in_combat:
		return

	for i in range(mini(active_party_ids.size(), MAX_PARTY_SIZE)):
		var action_name := "party_slot_%d" % (i + 1)
		if InputMap.has_action(action_name) and event.is_action_pressed(action_name):
			set_active_leader(active_party_ids[i])
			return

	if InputMap.has_action("party_cycle_next") and event.is_action_pressed("party_cycle_next"):
		cycle_active_leader(1)

func _index_level_tables() -> void:
	_level_table_map.clear()
	for table in level_tables:
		if table != null and table.character_id != &"":
			_level_table_map[_clean_id(table.character_id)] = table

func register_level_table(table: CharacterLevelTable) -> void:
	if table == null or table.character_id == &"":
		return
	var key := _clean_id(table.character_id)
	_level_table_map[key] = table
	if not level_tables.has(table):
		level_tables.append(table)

func register_character_node(character: PartyCharacter) -> void:
	if character == null:
		return
	var id := _clean_id(character.character_id)
	if not VALID_ROSTER_IDS.has(id):
		push_warning("PartyManager: Unrecognized character_id '%s'." % id)

	roster_nodes[id] = character

	# Capture the first available overworld CameraPivot rig
	if _shared_camera_rig == null and character.camera_pivot != null:
		_shared_camera_rig = character.camera_pivot
	elif character.camera_pivot != null and character.camera_pivot != _shared_camera_rig:
		# Remove duplicate camera rigs
		var extra_rig := character.detach_camera_rig()
		extra_rig.queue_free()

	_restore_or_capture_member_state(id, character)
	call_deferred("_refresh_party_roles", false)

func unregister_character_node(character: PartyCharacter) -> void:
	if character == null:
		return
	var id := _clean_id(character.character_id)
	_snapshot_member_state(id, character)
	if roster_nodes.get(id) == character:
		roster_nodes.erase(id)

func get_character_node(character_id: StringName) -> PartyCharacter:
	return roster_nodes.get(_clean_id(character_id)) as PartyCharacter

func get_active_leader_node() -> PartyCharacter:
	return get_character_node(active_leader_id)

func get_active_party_nodes() -> Array[PartyCharacter]:
	var result: Array[PartyCharacter] = []
	for id in active_party_ids:
		var node := get_character_node(id)
		if is_instance_valid(node):
			result.append(node)
	return result

# Updates active members
func set_active_party(member_ids: Array[StringName]) -> void:
	var cleaned: Array[StringName] = []
	for raw_id in member_ids:
		var id := _clean_id(raw_id)
		if VALID_ROSTER_IDS.has(id) and not cleaned.has(id) and cleaned.size() < MAX_PARTY_SIZE:
			cleaned.append(id)

	if cleaned.is_empty():
		return

	active_party_ids = cleaned
	if not active_party_ids.has(_clean_id(active_leader_id)):
		active_leader_id = active_party_ids[0]

	_refresh_party_roles(true)
	active_party_changed.emit(active_party_ids)

func set_active_leader(target_id: StringName) -> bool:
	var clean_target := _clean_id(target_id)
	if is_party_locked_in_combat or not active_party_ids.has(clean_target):
		return false
	if clean_target == _clean_id(active_leader_id):
		return false

	var current_leader := get_active_leader_node()
	if current_leader != null and current_leader.is_in_flight_mode():
		return false

	var next_leader := get_character_node(clean_target)
	if next_leader == null:
		return false

	var prev_id := active_leader_id
	active_leader_id = clean_target
	_refresh_party_roles(true)
	active_leader_changed.emit(prev_id, active_leader_id)
	return true

func cycle_active_leader(direction: int = 1) -> bool:
	if active_party_ids.size() <= 1:
		return false
	var idx := active_party_ids.find(_clean_id(active_leader_id))
	if idx == -1:
		idx = 0
	var next_idx := posmod(idx + direction, active_party_ids.size())
	return set_active_leader(active_party_ids[next_idx])

func _refresh_party_roles(smooth_camera: bool) -> void:
	var leader_key := _clean_id(active_leader_id)
	var leader_node := get_character_node(leader_key)

	for id in roster_nodes.keys():
		var member := roster_nodes[id] as PartyCharacter
		if is_instance_valid(member) and id != leader_key and member.camera_pivot != null:
			_shared_camera_rig = member.detach_camera_rig()

	if is_instance_valid(leader_node):
		leader_node.visible = true
		if _shared_camera_rig != null:
			leader_node.attach_camera_rig(_shared_camera_rig, smooth_camera)
		if not is_party_locked_in_combat:
			leader_node.apply_party_role(true, 0)

	var follower_slot := 1
	for id in active_party_ids:
		var clean := _clean_id(id)
		if clean == leader_key:
			continue
		var follower := get_character_node(clean)
		if is_instance_valid(follower):
			if not is_party_locked_in_combat:
				follower.apply_party_role(false, follower_slot)
			follower_slot += 1

	for id in roster_nodes.keys():
		if not active_party_ids.has(id):
			var benched := roster_nodes[id] as PartyCharacter
			if is_instance_valid(benched):
				benched.is_party_leader = false
				benched.set_stowed_for_flight(true)

func get_complete_gear_collection() -> Array[EquipmentItem]:
	var all_items: Array[EquipmentItem] = unequipped_gear.duplicate()
	for id in VALID_ROSTER_IDS:
		var attrs := _get_member_attributes(id)
		if attrs != null:
			for slot in [EquipmentItem.SlotType.WEAPON, EquipmentItem.SlotType.ARMOR, EquipmentItem.SlotType.ACCESSORY]:
				var eq := attrs.get_equipped_item(slot)
				if eq != null and not all_items.has(eq):
					all_items.append(eq)
	return all_items

func find_item_wearer(item: EquipmentItem) -> StringName:
	if item == null:
		return &""
	for id in VALID_ROSTER_IDS:
		var attrs := _get_member_attributes(id)
		if attrs != null:
			if attrs.weapon == item or attrs.armor == item or attrs.accessory == item:
				return id
	return &""

func add_gear_to_inventory(item: EquipmentItem, duplicate_instance: bool = true) -> EquipmentItem:
	if item == null:
		return null
	var stored := item.create_runtime_copy() if duplicate_instance else item
	if not unequipped_gear.has(stored):
		unequipped_gear.append(stored)
	inventory_changed.emit()
	return stored

func equip_gear_on_member(character_id: StringName, item: EquipmentItem) -> bool:
	var target_id := _clean_id(character_id)
	var attrs := _get_member_attributes(target_id)
	if attrs == null or item == null or not attrs.can_equip(item):
		return false

	var current_wearer := find_item_wearer(item)
	if current_wearer == target_id:
		return true
	if current_wearer != &"":
		var prev_attrs := _get_member_attributes(current_wearer)
		if prev_attrs != null:
			prev_attrs.unequip_slot(item.slot_type)

	unequipped_gear.erase(item)
	var outcome: Dictionary = attrs.equip_item(item)
	if not outcome.get("success", false):
		unequipped_gear.append(item)
		return false

	var displaced := outcome.get("previous_item") as EquipmentItem
	if displaced != null and not unequipped_gear.has(displaced):
		unequipped_gear.append(displaced)

	_snapshot_member_state(target_id, get_character_node(target_id))
	inventory_changed.emit()
	return true

func unequip_member_slot(character_id: StringName, slot: EquipmentItem.SlotType) -> EquipmentItem:
	var target_id := _clean_id(character_id)
	var attrs := _get_member_attributes(target_id)
	if attrs == null:
		return null

	var removed := attrs.unequip_slot(slot)
	if removed != null and not unequipped_gear.has(removed):
		unequipped_gear.append(removed)
		_snapshot_member_state(target_id, get_character_node(target_id))
		inventory_changed.emit()
	return removed

func add_currency(amount: int) -> void:
	if amount == 0:
		return
	currency = maxi(0, currency + amount)
	currency_changed.emit(currency)

func upgrade_equipment(item: EquipmentItem) -> bool:
	if item == null or not item.can_upgrade():
		return false
	var cost := item.get_upgrade_cost()
	if currency < cost:
		return false

	currency -= cost
	item.upgrade()
	currency_changed.emit(currency)
	inventory_changed.emit()
	return true

func sell_equipment(item: EquipmentItem) -> int:
	if item == null:
		return 0
	var wearer := find_item_wearer(item)
	if wearer != &"":
		unequip_member_slot(wearer, item.slot_type)

	if not unequipped_gear.has(item):
		return 0

	var payout := item.get_sell_value()
	unequipped_gear.erase(item)
	add_currency(payout)
	inventory_changed.emit()
	return payout

func award_xp(character_id: StringName, xp_amount: int) -> int:
	if xp_amount <= 0:
		return 0
	var clean := _clean_id(character_id)
	var attrs := _get_member_attributes(clean)
	if attrs == null:
		return 0

	var old_level := attrs.level
	attrs.current_xp += xp_amount

	var levels_gained := 0
	var table: CharacterLevelTable = _level_table_map.get(clean) as CharacterLevelTable
	if table != null:
		var unlocked := table.get_newly_reached_milestones(old_level, attrs.current_xp)
		for milestone in unlocked:
			attrs.apply_level_milestone(milestone.level, milestone.stat_buffs, milestone.unlocked_spells)
			levels_gained += 1
			member_leveled_up.emit(clean, attrs.level, milestone)

	var next_xp := table.get_xp_for_next_level(attrs.level) if table != null else -1
	member_xp_changed.emit(clean, attrs.current_xp, next_xp)
	_snapshot_member_state(clean, get_character_node(clean))
	return levels_gained

func award_combat_completion_xp(total_enemy_xp: int, bonus_multiplier: float = 0.5) -> int:
	var bonus_xp := maxi(1, int(round(float(total_enemy_xp) * bonus_multiplier)))
	if total_enemy_xp <= 0:
		return 0
	for id in active_party_ids:
		award_xp(id, bonus_xp)
	return bonus_xp

func get_next_level_xp(character_id: StringName) -> int:
	var clean := _clean_id(character_id)
	var attrs := _get_member_attributes(clean)
	var table: CharacterLevelTable = _level_table_map.get(clean) as CharacterLevelTable
	if attrs == null or table == null:
		return -1
	return table.get_xp_for_next_level(attrs.level)

func set_combat_lock(locked: bool) -> void:
	is_party_locked_in_combat = locked
	if not locked:
		_refresh_party_roles(true)

func _get_member_attributes(character_id: StringName) -> CombatAttributes:
	var node := get_character_node(character_id)
	if node != null and node.combat_attributes != null:
		return node.combat_attributes
	return null

func _snapshot_member_state(clean_id: StringName, character: PartyCharacter) -> void:
	if character == null or character.combat_attributes == null:
		return
	var a := character.combat_attributes
	_saved_member_state[clean_id] = {
		"level": a.level,
		"current_xp": a.current_xp,
		"level_bonus_stats": a.level_bonus_stats.duplicate() as StatBlock,
		"current_hp": a.current_hp,
		"current_mana": a.current_mana,
		"weapon": a.weapon,
		"armor": a.armor,
		"accessory": a.accessory
	}

func _restore_or_capture_member_state(clean_id: StringName, character: PartyCharacter) -> void:
	if character == null or character.combat_attributes == null:
		return
	if not _saved_member_state.has(clean_id):
		_snapshot_member_state(clean_id, character)
		return

	var data: Dictionary = _saved_member_state[clean_id]
	var a := character.combat_attributes
	a.level = data.get("level", a.level)
	a.current_xp = data.get("current_xp", a.current_xp)
	var saved_bonuses := data.get("level_bonus_stats") as StatBlock
	if saved_bonuses != null:
		a.level_bonus_stats = saved_bonuses.duplicate() as StatBlock

	# Re-unlock any innate spells earned up to current persisted level
	var table: CharacterLevelTable = _level_table_map.get(clean_id) as CharacterLevelTable
	if table != null and a.spell_container != null:
		for m in table.get_newly_reached_milestones(1, a.current_xp):
			for sp in m.unlocked_spells:
				a.spell_container.add_innate_spell(sp)

	for slot_key in ["weapon", "armor", "accessory"]:
		var saved_item := data.get(slot_key) as EquipmentItem
		if saved_item != null:
			a.equip_item(saved_item)

	a.recalculate_stats(false)
	a.current_hp = clampi(data.get("current_hp", a.get_max_hp()), 1, a.get_max_hp())
	a.current_mana = clampi(data.get("current_mana", a.get_max_mana()), 0, a.get_max_mana())
	a.vitals_changed.emit(a.current_hp, a.get_max_hp(), a.current_mana, a.get_max_mana())

func _clean_id(raw_id: StringName) -> StringName:
	return StringName(String(raw_id).to_lower())
