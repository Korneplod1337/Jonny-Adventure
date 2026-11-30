extends Item

func apply_item_effect() -> void:
	add_stat_effect([
		StatModifier.flat(&"damage_bonus", 1),
		StatModifier.flat(&"accuracy_bonus", 1),
	], [StatModifier.flat(&"hack", 1)])
