## CoinRoulette — 60% +1 монета, 40% 1 физ. урон себе. CD: время.
class_name CoinRouletteAbility
extends BaseAbility

const SUCCESS_CHANCE := 0.6


func _init() -> void:
	ability_id = "CoinRoulette"
	cooldown_type = CooldownType.TIME
	cooldown_time = 1.0


func activate() -> bool:
	if randf() < (0.8 if is_fortified() else SUCCESS_CHANCE):
		GameState.add_coins(1)
	else:
		player.take_damage(1)
	return true
