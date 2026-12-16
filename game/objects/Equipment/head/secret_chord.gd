extends Base_equip

static func empower_first(attack: WeaponAttack, copies: int) -> void:
	attack.damage_multiplier = 1.0 + copies
	attack.area_bonus = 100.0 * copies
	attack.size_multiplier = 1.0 + copies
