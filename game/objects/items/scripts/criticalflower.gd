extends Item

func apply_item_effect() -> void:
	add_stat_effect([
		StatModifier.flat(&"luck_bonus", 1),
		StatModifier.flat(&"accuracy_bonus", 1),
	], [StatModifier.flat(&"critical_flower_power", effect_power)])
