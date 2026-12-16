extends Base_equip

static func multiplier(player: Node) -> int:
	return 1 + player.equipment_copies("Healing_Crown")
