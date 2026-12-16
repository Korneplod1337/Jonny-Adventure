extends Base_equip

static func retaliation(player: Node) -> int:
	return 2 * player.equipment_copies("Reflect_Damage")
