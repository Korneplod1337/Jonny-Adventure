extends Base_equip

static func threshold(player: Node) -> float:
	return 0.12 * player.equipment_copies("Finisher_Boots")
