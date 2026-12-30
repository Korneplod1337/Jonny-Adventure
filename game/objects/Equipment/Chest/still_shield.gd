extends Base_equip

const INTERVAL := 3.0

static func can_restore(player: Node, copies: int) -> bool:
	return player.hp_list.black < copies


func effect_off() -> void:
	if not has_promoted_copy():
		get_player()._combat_equip._still_elapsed = 0.0
