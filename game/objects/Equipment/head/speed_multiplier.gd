extends Base_equip

func effect_on() -> void:
	install_stats([StatModifier.flat(&"speed_bonus", 6)])
	GameState.animated_world_speed += 0.2

func effect_off() -> void:
	remove_stats()
	GameState.animated_world_speed -= 0.2

func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())
