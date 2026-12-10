class_name SpellContainer
extends Node

signal spells_changed

# Returns active spells deduplicated by ID so overlapping gear and learned spells do not double-list
func get_available_spells() -> Array[Spell]:
	var result: Array[Spell] = []
	var seen: Dictionary = {}

	for child in get_children():
		if child is Spell and not child.is_queued_for_deletion():
			var key : StringName = child.get_unique_key()
			if not seen.has(key):
				seen[key] = true
				result.append(child)
	return result

func get_castable_spells(current_mana: int) -> Array[Spell]:
	var castable: Array[Spell] = []
	for spell in get_available_spells():
		if spell.mana_cost <= current_mana:
			castable.append(spell)
	return castable

func has_innate_spell(spell_key: StringName) -> bool:
	for child in get_children():
		if child is Spell and child.granted_by_item == null and child.get_unique_key() == spell_key:
			return true
	return false

# Permanently unlocks a spell from a level-up milestone
func add_innate_spell(spell_scene: PackedScene) -> Spell:
	if spell_scene == null:
		return null
	var instance := spell_scene.instantiate() as Spell
	if instance == null:
		return null

	if has_innate_spell(instance.get_unique_key()):
		instance.queue_free()
		return null

	instance.granted_by_item = null
	add_child(instance)
	spells_changed.emit()
	return instance

# Attaches temporary spells granted by an equipped weapon, armor, or accessory
func grant_equipment_spells(item: EquipmentItem) -> void:
	if item == null or item.granted_spells.is_empty():
		return

	var added := false
	for spell_scene in item.granted_spells:
		if spell_scene == null:
			continue
		var instance := spell_scene.instantiate() as Spell
		if instance != null:
			instance.granted_by_item = item
			add_child(instance)
			added = true

	if added:
		spells_changed.emit()

# Removes only the spell instances tied to a specific unequipped item
func revoke_equipment_spells(item: EquipmentItem) -> void:
	if item == null:
		return

	var removed := false
	for child in get_children():
		if child is Spell and child.granted_by_item == item:
			remove_child(child)
			child.queue_free()
			removed = true

	if removed:
		spells_changed.emit()
