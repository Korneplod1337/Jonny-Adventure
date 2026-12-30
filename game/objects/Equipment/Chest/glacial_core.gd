extends Base_equip


func effect_on() -> void:
	install_stats([StatModifier.flat(&"magic_bonus", 5)])


func effect_off() -> void:
	remove_stats()


func promote_effect(player: Node) -> void:
	player.effects.promote_source(_stat_source())


static func strength(attack: WeaponAttack) -> float:
	return 1.0 + 0.2 * attack.shooter.equipment_copies("Glacial_Core") \
		if attack and is_instance_valid(attack.shooter) else 1.0


static func lightning_bonus(player: Node) -> float:
	return 0.1 * player.equipment_copies("Glacial_Core") if is_instance_valid(player) else 0.0
