extends Item

func apply_item_effect() -> void:
	add_stat_effect([], [StatModifier.flat(&"boomerang_power", int(effect_power))])
