@tool
class_name LevelMilestone
extends Resource

@export_range(2, 99) var level: int = 2:
	set(value):
		level = maxi(2, value)
		emit_changed()

@export var xp_required: int = 100:
	set(value):
		xp_required = maxi(1, value)
		emit_changed()

@export var stat_buffs: StatBlock:
	set(value):
		stat_buffs = value
		emit_changed()

@export var unlocked_spells: Array[PackedScene] = []:
	set(value):
		unlocked_spells = value
		emit_changed()

func _init() -> void:
	if stat_buffs == null:
		stat_buffs = StatBlock.new()
