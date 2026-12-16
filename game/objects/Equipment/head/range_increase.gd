extends Base_equip

func effect_on() -> void:
	install_stats([StatModifier.flat(&"range_bonus", 10)])

func effect_off() -> void:
	remove_stats()

func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())
