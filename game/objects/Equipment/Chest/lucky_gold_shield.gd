extends Base_equip


func effect_on() -> void:
	get_player().LuckyGoldShield = true


func effect_off() -> void:
	get_player().LuckyGoldShield = has_promoted_copy()


static func on_special_room_entered(player: Node) -> void:
	var copies: int = player.equipment_copies("Lucky_Gold_Shield")
	if copies > 0:
		player.change_coins(copies)
		SoundManager.play_coin_wild_pitch(-8.0, 8.0)
