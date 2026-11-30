extends Item

func apply_item_effect() -> void:
	add_stat_effect([StatModifier.flat(&"range_bonus", 3)])
