class_name EquipmentItem
extends Resource

enum SlotType { WEAPON, ARMOR, ACCESSORY }
enum PartyMemberLock { ANY, THAIS, MAMBO, GUNDA, LEILANI }

@export var item_id: StringName = &""
@export var item_name: String = "New Equipment"
@export_multiline var description: String = ""
@export var icon: Texture2D

@export var slot_type: SlotType = SlotType.WEAPON
@export var weapon_member_lock: PartyMemberLock = PartyMemberLock.ANY

@export var base_stats: StatBlock
@export var plus_level: int = 0:
	set(value):
		plus_level = clampi(value, 0, max_plus_level)
		emit_changed()
@export var max_plus_level: int = 10
@export var stat_multiplier_per_plus: float = 0.20

@export var base_sell_value: int = 100
@export var sell_growth_per_plus: float = 0.25
@export var upgrade_cost_ratio: float = 1.5

# PackedScenes whose root node uses the Spell class
@export var granted_spells: Array[PackedScene] = []

# Enforces member lock on weapons while keeping armor and accessories open to everyone
func can_be_equipped_by(character_id: StringName) -> bool:
	if slot_type != SlotType.WEAPON:
		return true
	if weapon_member_lock == PartyMemberLock.ANY:
		return true

	var clean_id := String(character_id).to_lower()
	match weapon_member_lock:
		PartyMemberLock.THAIS:
			return clean_id == "thais"
		PartyMemberLock.MAMBO:
			return clean_id == "mambo"
		PartyMemberLock.GUNDA:
			return clean_id == "gunda"
		PartyMemberLock.LEILANI:
			return clean_id == "leilani"
	return false

func get_plus_multiplier() -> float:
	return 1.0 + (float(plus_level) * stat_multiplier_per_plus)

func get_effective_stats() -> StatBlock:
	if base_stats == null:
		return StatBlock.new()
	return base_stats.scaled(get_plus_multiplier())

# Computes current sell price scaled by plus level
func get_sell_value() -> int:
	var raw := float(base_sell_value) * (1.0 + float(plus_level) * sell_growth_per_plus)
	return maxi(1, int(round(raw)))

# Derives upgrade cost directly from the item's sell value and next plus tier
func get_upgrade_cost() -> int:
	var raw := float(get_sell_value()) * upgrade_cost_ratio * float(plus_level + 1)
	return maxi(1, int(round(raw)))

func can_upgrade() -> bool:
	return plus_level < max_plus_level

# Upgrades item by +1 and triggers emit_changed so equipped characters auto-refresh stats
func upgrade() -> bool:
	if not can_upgrade():
		return false
	plus_level += 1
	return true

# Duplicates item cleanly so inventory copies track separate plus levels
func create_runtime_copy() -> EquipmentItem:
	var copy := duplicate(true) as EquipmentItem
	copy.granted_spells = granted_spells.duplicate()
	return copy
