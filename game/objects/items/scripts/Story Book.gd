extends Item

func apply_item_effect() -> void:
	player.size_bonus_percent += int(effect_power)
