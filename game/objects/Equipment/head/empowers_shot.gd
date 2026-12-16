extends Base_equip

const PERIOD := 6

static func multiplier(copies: int) -> float:
	return 1.0 + copies
