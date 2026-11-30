extends Item

func apply_item_effect() -> void:
	add_stat_effect([], [
		StatModifier.flat(&"sine_amplitude", effect_power),
		StatModifier.scale_by(&"range_multiplier", 1.75),
	], true)
