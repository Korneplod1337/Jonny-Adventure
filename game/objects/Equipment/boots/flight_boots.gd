class_name FlightBoots
extends Base_equip

const TERRAIN_MASK := (1 << 5) | (1 << 7)


static func collision_mask_for(player: Node, mask: int) -> int:
	return mask & ~TERRAIN_MASK if player.equipment_copies("Flight_Boots") > 0 else mask
