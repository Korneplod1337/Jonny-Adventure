extends Item

func apply_item_effect() -> void:
	add_stat_effect([], [StatModifier.flat(&"ricochet", int(effect_power))])
