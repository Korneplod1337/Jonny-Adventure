class_name MariasGuard
extends Base_equip


static func suppress_rolled_red(player: Node, modifiers: Array) -> void:
	if not is_instance_valid(player) or player.equipment_copies("Marias_Guard") == 0:
		return
	for modifier in modifiers:
		if modifier[2] == Color.RED:
			modifier[1] = false
