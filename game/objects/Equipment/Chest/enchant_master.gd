class_name EnchantMaster
extends Base_equip


static func extra_targets(player: Node, target: Node2D) -> Array[Node]:
	var result: Array[Node] = []
	var copies: int = player.equipment_copies("Enchant_Master")
	if copies == 0:
		return result
	var room: Node2D = player.get_combat_room()
	if room == null or not room.is_ancestor_of(target):
		return result
	for enemy in player.get_tree().get_nodes_in_group("Enemy"):
		if enemy is BaseEnemy and enemy != target and not enemy.is_dead and room.is_ancestor_of(enemy):
			result.append(enemy)
	result.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(target.global_position) \
			< b.global_position.distance_squared_to(target.global_position)
	)
	result.resize(mini(copies, result.size()))
	return result
