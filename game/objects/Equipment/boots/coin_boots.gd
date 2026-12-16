extends Base_equip

static func on_hit(player: Node2D, target: Node2D) -> void:
	if target.is_in_group("training_target") or GameState.has_level_buf("Barren"):
		return
	var luck_ratio := clampf(inverse_lerp(0.1, 2.0, StatManager.get_stat(player, "luck")), 0.0, 1.0)
	for copy in player.equipment_copies("Coin_Boots"):
		if randf() < lerpf(0.10, 0.14, luck_ratio):
			var toward_player := target.global_position.direction_to(player.global_position)
			target.spawn_coin(Vector2.INF, toward_player * 25.0)
