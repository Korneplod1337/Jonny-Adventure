extends Base_equip

static func on_main_floor_entered(player: Node) -> void:
	if player.equipment_copies("Sacrifice_Slot") > 0:
		StatManager.upgrade_all_levels(player)

func effect_on() -> void:
	install_stats([StatModifier.flat(&"equip_stat_level", 1)])

func effect_off() -> void:
	remove_stats()

func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())
