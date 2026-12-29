@tool
class_name StatBlock
extends Resource

@export var max_hp: int = 0
@export var max_mana: int = 0
@export var speed: int = 0
@export var attack: int = 0
@export var magic_attack: int = 0
@export var crit_rate: float = 0.0
@export var crit_damage: float = 0.0
@export var defense: int = 0
@export var magic_defense: int = 0

static func create_character_defaults() -> StatBlock:
	var block := StatBlock.new()
	block.max_hp = 100
	block.max_mana = 30
	block.speed = 10
	block.attack = 12
	block.magic_attack = 12
	block.crit_rate = 0.05
	block.crit_damage = 1.5
	block.defense = 8
	block.magic_defense = 8
	return block

func scaled(multiplier: float) -> StatBlock:
	var out := StatBlock.new()
	out.max_hp = int(round(float(max_hp) * multiplier))
	out.max_mana = int(round(float(max_mana) * multiplier))
	out.speed = int(round(float(speed) * multiplier))
	out.attack = int(round(float(attack) * multiplier))
	out.magic_attack = int(round(float(magic_attack) * multiplier))
	out.crit_rate = crit_rate * multiplier
	out.crit_damage = crit_damage * multiplier
	out.defense = int(round(float(defense) * multiplier))
	out.magic_defense = int(round(float(magic_defense) * multiplier))
	return out

func add_in_place(other: StatBlock) -> void:
	if other == null:
		return
	max_hp += other.max_hp
	max_mana += other.max_mana
	speed += other.speed
	attack += other.attack
	magic_attack += other.magic_attack
	crit_rate += other.crit_rate
	crit_damage += other.crit_damage
	defense += other.defense
	magic_defense += other.magic_defense

func clamp_as_final_stats() -> void:
	max_hp = maxi(1, max_hp)
	max_mana = maxi(0, max_mana)
	speed = maxi(1, speed)
	attack = maxi(0, attack)
	magic_attack = maxi(0, magic_attack)
	crit_rate = clampf(crit_rate, 0.0, 1.0)
	crit_damage = maxf(1.0, crit_damage)
	defense = maxi(0, defense)
	magic_defense = maxi(0, magic_defense)
