class_name PiercingShots
extends Base_equip

const WALL_LAYER := 1 << 4


static func is_enabled(player: Node) -> bool:
	return is_instance_valid(player) and player.equipment_copies("Piercing_Shots") > 0
