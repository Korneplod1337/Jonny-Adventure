extends Base_equip

const SCOPE := preload("res://game/objects/Equipment/head/shatter_scope.gd")


static func radius(player: Node) -> float:
	return lerpf(200.0, 600.0, clampf(StatManager.get_stat(player, "magic") / 4.0, 0.0, 1.0))


static func on_kill(player: Node, victim: Node2D) -> void:
	if not is_instance_valid(player) or not player.has_method("equipment_copies"):
		return
	var copies: int = player.equipment_copies("Rime_Boots")
	if copies == 0 or not SCOPE.enchanted(victim):
		return
	var room: Node2D = player.get_combat_room()
	if not room or not room.is_ancestor_of(victim):
		return
	var reach := radius(player)
	var ice := IceEnchantment.new()
	ice.level = mini(1 + copies, 3)
	var attack := WeaponAttack.new()
	attack.shooter = player
	for enemy in room.get_tree().get_nodes_in_group("Enemy"):
		if enemy is BaseEnemy and not enemy.is_dead and room.is_ancestor_of(enemy) \
				and enemy.is_visible_in_tree() and victim.global_position.distance_squared_to(enemy.global_position) <= reach * reach:
			ice.apply_on_hit(enemy, Vector2.ZERO, 0, Vector2.ZERO, attack)
	var ring := Line2D.new()
	ring.position = room.to_local(victim.global_position)
	ring.z_index = -1
	ring.default_color = Color("99edff")
	ring.closed = true
	ring.width = 5.0
	for i in 64:
		ring.add_point(Vector2.RIGHT.rotated(TAU * i / 64.0) * reach)
	ring.scale = Vector2.ONE * 0.08
	room.add_child(ring)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "modulate:a", 0.0, 0.4)
	tween.chain().tween_callback(ring.queue_free)
