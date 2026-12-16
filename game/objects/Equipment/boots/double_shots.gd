extends Base_equip

static func delays(player: Node) -> Array[float]:
	var result: Array[float] = []
	for index in player.equipment_copies("Double_Shots"):
		result.append((index + 1) * 0.1)
	return result
