extends Base_equip

const INTERVAL := 1.0

static func damage_ratio(copies: int) -> float:
	return 0.03 * copies
