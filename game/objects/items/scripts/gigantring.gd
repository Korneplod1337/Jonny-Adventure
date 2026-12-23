extends Item

func apply_item_effect() -> void:
	player.size_bonus_percent += int(effect_power)
	player.hp_bonus += 4
	player.max_hp = int(StatManager.get_stat(player, "hp"))
	player._emit_stats_changed()
