extends Base_equip


func effect_on() -> void:
	GameState.LuckyGoldShield = true


func effect_off() -> void:
	GameState.LuckyGoldShield = has_promoted_copy()


static func on_special_room_entered(player: Node) -> void:
	var copies: int = player.equipment_copies("Lucky_Gold_Shield")
	if copies > 0:
		GameState.add_coins(copies)
		SoundManager.play_coin_wild_pitch(-8.0, 8.0)
