extends Item


func apply_item_effect() -> void:
	player.base_damage += 2.0
	player.base_move_speed += 5.0
	player.fire_rate_bonus += 1
	player._refresh_effect_stats()
