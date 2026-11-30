extends Item

func apply_item_effect() -> void:
	add_stat_effect([], [StatModifier.flat(&"star_fruit", 1)])
