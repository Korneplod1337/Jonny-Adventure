extends Base_equip


func effect_on() -> void:
	get_player().LuckyHead = true


func effect_off() -> void:
	get_player().LuckyHead = has_promoted_copy()


static func on_main_floor_entered(player: Node) -> void:
	var copies: int = player.equipment_copies("lucky_head")
	if copies > 0:
		GameState.enemy_hp_multiplier *= pow(0.97, copies)
		StatManager.upgrade_stat(player, "luck", copies)
