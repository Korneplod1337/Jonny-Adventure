extends Base_equip

func effect_on() -> void:
	var modifiers: Array[StatModifier] = [StatModifier.flat(&"hp", 1)]
	for bonus in [&"hp_bonus", &"speed_bonus", &"luck_bonus", &"magic_bonus", &"damage_bonus",
			&"accuracy_bonus", &"range_bonus", &"fire_rate_bonus"]:
		modifiers.append(StatModifier.flat(bonus, 2))
	install_stats(modifiers)

func effect_off() -> void:
	remove_stats()

func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())
