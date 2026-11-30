extends Item

func apply_item_effect() -> void:
	add_stat_effect(
		[StatModifier.flat(&"accuracy_bonus", 2)],
		[StatModifier.flat(&"base_crit_bonus", effect_power)]
	)
