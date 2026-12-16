extends Base_equip

static func is_active(player: Node) -> bool:
	return player.equipment_copies("Tumble_When_Firing") > 0

static func displacement(player: Node) -> Vector2:
	if player.movement_locked or player.walk_input_locked or player.is_dashing \
			or player.now_move_direction.length_squared() <= 1.0:
		return Vector2.ZERO
	return player.now_move_direction.normalized() * 20.0
