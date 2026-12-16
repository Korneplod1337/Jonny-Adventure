extends Base_equip

static func is_active(player: Node) -> bool:
	return is_instance_valid(player) and player.equipment_copies("Fortify_Magic_Ability") > 0
