class_name GravityWells
extends Base_equip

const PULL_RADIUS := 120.0
const PULL_DISTANCE := 12.0


static func pull_enemies(player: Node, center: Vector2, room_revision: int) -> void:
	if not is_instance_valid(player) or player.floor_transition_active \
			or player.combat_room_revision != room_revision:
		return
	var copies: int = player.equipment_copies("Gravity_Wells")
	if copies == 0:
		return
	var room: Node2D = player.get_combat_room()
	for enemy in player.get_tree().get_nodes_in_group("Enemy"):
		if not enemy is BaseEnemy or enemy.is_dead or (room != null and not room.is_ancestor_of(enemy)):
			continue
		var offset: Vector2 = center - enemy.global_position
		if offset.length_squared() <= PULL_RADIUS * PULL_RADIUS:
			enemy.move_and_collide(offset.limit_length(PULL_DISTANCE * copies))
