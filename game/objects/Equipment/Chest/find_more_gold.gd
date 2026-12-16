extends Base_equip

static func extra_chance(player: Node) -> float:
	return 0.2 * player.equipment_copies("Find_More_Gold")
