extends Base_equip

func _stat_source() -> StringName:
	return &"equip:range_runner"

func effect_on() -> void:
	install_stats([StatModifier.flat(&"speed_bonus", 4), StatModifier.flat(&"range_bonus", 6)])

func effect_off() -> void:
	remove_stats()

func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())
