extends Base_equip

static func speed_multiplier(player: Node) -> float:
	return pow(0.75, player.equipment_copies("Slow_Enemy_Projectiles")) if player != null else 1.0
