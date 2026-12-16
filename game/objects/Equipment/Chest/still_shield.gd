extends Base_equip

const INTERVAL := 3.0

static func can_restore(player: Node, copies: int) -> bool:
	return player.now_move_direction.length_squared() <= 1.0 and player.hp_list.black < copies
