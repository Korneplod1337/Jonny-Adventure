extends Base_equip

const INTERVAL := 3.0

static func damage_multiplier(player: Node) -> float:
	return 1.0 + player.equipment_copies("Steel_Heart")
