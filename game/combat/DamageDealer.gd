extends Node
const EXPLOSION_SCENE := preload("uid://b2iw2atdj0500")


func get_hit_contact_point(from_node: Node, target: Node, weapon_point: Vector2) -> Vector2:
	if not target is Node2D or not from_node is Node2D:
		return weapon_point

	var target_2d := target as Node2D
	var from_2d := from_node as Node2D
	var space_state := from_2d.get_world_2d().direct_space_state
	var query := PhysicsRayQueryParameters2D.create(target_2d.global_position, weapon_point)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.collision_mask = 4

	var result := space_state.intersect_ray(query)
	if not result.is_empty():
		return result.position

	return _closest_point_on_body(target_2d, weapon_point)


func apply_hit_modifiers(info: DamageInfo) -> void:
	_apply_modifiers(info, false)


func _apply_modifiers(info: DamageInfo, per_target: bool) -> void:
	var shooter := info.get_shooter()
	if shooter:
		for modifier in shooter.modifiers._modifiers:
			if modifier.is_per_target() == per_target:
				modifier.apply(info)
	for modifier in info.hit_modifiers:
		if modifier.is_per_target() == per_target:
			modifier.apply(info)
	if per_target and info.weapon_attack != null:
		var player := info.get_shooter()
		if player != null and player.has_method("get_boot_execution_bonus"):
			info.execute_threshold += player.get_boot_execution_bonus()


func deal_damage(from_node: Node, primary_target: Node, info: DamageInfo) -> void:
	if is_instance_valid(info.source) and info.source.is_in_group("player") and "effects" in info.source:
		info.hit_modifiers = info.source.effects.get_hit_modifiers()
	apply_hit_modifiers(info)
	if info.aoe_radius > 0.0:
		_deal_area(from_node, info, info.aoe_radius, primary_target)
	else:
		_deal_single(primary_target, info, from_node)
	if info.explosive and info.explosive_radius > 0.0:
		_spawn_explosion(from_node, info)


func _spawn_explosion(from_node: Node, info: DamageInfo) -> void:
	var explosion: CombatExplosion = EXPLOSION_SCENE.instantiate()
	explosion.global_position = info.hit_position
	explosion.setup(info.explosive_radius)
	explosion.weapon_attack = info.weapon_attack
	from_node.get_tree().current_scene.call_deferred('add_child', explosion)




func _deal_single(target: Node, info: DamageInfo, weapon_source: Node) -> void:
	if not _can_be_damaged(target):
		return
	var hit_info := info.duplicate_info()
	hit_info.target = target
	_apply_modifiers(hit_info, true)
	if hit_info.enchantment:
		apply_weapon_enchantment(hit_info.enchantment, target, hit_info)
	var extra := hit_info.additional_enchantments.duplicate()
	if hit_info.extra_enchantment:
		extra.push_front(hit_info.extra_enchantment)
	for enchantment in extra:
		apply_weapon_enchantment(enchantment, target, hit_info)
	apply_damage(target, hit_info.damage, hit_info.is_clear, hit_info.weapon_attack, weapon_source,
		hit_info.execute_threshold)


func apply_weapon_enchantment(enchantment: EnchantmentResource, target: Node, info: DamageInfo) -> void:
	enchantment.apply_on_hit(target, info.direction, info.hack, info.hack_direction, info.weapon_attack)
	if info.weapon_attack == null or not target is BaseEnemy:
		return
	var player := info.get_shooter()
	if player == null:
		return
	for neighbor in EnchantMaster.extra_targets(player, target):
		var direction: Vector2 = target.global_position.direction_to(neighbor.global_position)
		enchantment.apply_on_hit(neighbor, direction, info.hack, info.hack_direction, info.weapon_attack)


## Для уже рассчитанного урона: без повторного применения модификаторов.
func apply_damage(target: Node, amount: float, is_clear: bool, weapon_attack: WeaponAttack,
		weapon_source: Node = null, execute_threshold := 0.0) -> void:
	if weapon_attack != null and target is BaseEnemy:
		var hp_before: int = target.current_hp
		target.hit_from_weapon(amount, is_clear, weapon_attack, execute_threshold)
		if is_instance_valid(target) and (target.current_hp < hp_before \
				or (amount > 0.0 and target.is_in_group("training_target"))):
			var player := weapon_attack.shooter
			if player != null and player.is_alive():
				player.on_weapon_damage_dealt(target)
				if weapon_source is BaseShot or (is_instance_valid(weapon_source) \
						and weapon_source.has_method("get_hit_echo_launch")):
					player.spawn_hit_echo(target, amount, weapon_attack, weapon_source)
	elif target is BaseEnemy and execute_threshold > 0.0:
		target.hit_with_threshold(amount, is_clear, execute_threshold)
	else:
		target.hit(amount, is_clear)


func deal_echo_damage(target: Node, amount: float, attack: WeaponAttack, is_clear := false) -> void:
	if target is BaseEnemy:
		target.hit_from_echo(amount, attack, is_clear)
	elif _can_be_damaged(target) and not target.is_in_group("player"):
		target.hit(amount, is_clear)


func _deal_area(from_node: Node, info: DamageInfo, radius: float, primary_target: Node) -> void:
	var mask := 4
	if info.weapon_attack != null and info.weapon_attack.area_bonus > 0.0:
		mask |= 64
	var targets := _find_targets_in_radius(from_node, info.hit_position, radius, mask)
	if _can_be_damaged(primary_target) and primary_target not in targets:
		targets.append(primary_target)

	for target in targets:
		var target_info := info.duplicate_info()
		if from_node is BaseShot and target != primary_target and from_node.scope_multiplier != 1.0:
			target_info.damage *= BaseShot.SHATTER_SCOPE.splash_multiplier(from_node, target)
		if target is Node2D:
			target_info.direction = (target.global_position - info.hit_position).normalized()
		_deal_single(target, target_info, from_node)

func _find_targets_in_radius(from_node: Node, center: Vector2, radius: float, mask: int) -> Array[Node]:
	var targets: Array[Node] = []
	var space_state = from_node.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = radius

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, center)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.collision_mask = mask

	for collision in space_state.intersect_shape(query):
		var body: Node = collision.collider
		if _can_be_damaged(body) and body not in targets:
			targets.append(body)
	return targets

func _can_be_damaged(body: Node) -> bool:
	return body != null and body.has_method("hit") and not body.is_in_group("player")


func _closest_point_on_body(body: Node2D, from_point: Vector2) -> Vector2:
	var best_point := from_point
	var best_dist_sq := INF

	for child in body.get_children():
		if child is CollisionShape2D and child.shape != null:
			var point := _closest_point_on_collision_shape(child, from_point)
			var dist_sq := from_point.distance_squared_to(point)
			if dist_sq < best_dist_sq:
				best_dist_sq = dist_sq
				best_point = point

	return best_point


func _closest_point_on_collision_shape(col: CollisionShape2D, global_point: Vector2) -> Vector2:
	var shape := col.shape
	var local_point := col.global_transform.affine_inverse() * global_point

	if shape is CircleShape2D:
		var circle: CircleShape2D = shape
		var dir := local_point
		if dir.length_squared() < 0.001:
			dir = Vector2.RIGHT
		else:
			dir = dir.normalized()
		return col.global_transform * (dir * circle.radius)

	if shape is RectangleShape2D:
		var rect_shape: RectangleShape2D = shape
		var half := rect_shape.size / 2.0
		var rect := Rect2(-half, rect_shape.size)
		return col.global_transform * _closest_point_on_rect_boundary(rect, local_point)

	return col.global_position


func _closest_point_on_rect_boundary(rect: Rect2, point: Vector2) -> Vector2:
	if rect.has_point(point):
		var dist_left := point.x - rect.position.x
		var dist_right := rect.end.x - point.x
		var dist_top := point.y - rect.position.y
		var dist_bottom := rect.end.y - point.y
		var min_dist := minf(dist_left, minf(dist_right, minf(dist_top, dist_bottom)))
		if is_equal_approx(min_dist, dist_left):
			return Vector2(rect.position.x, point.y)
		if is_equal_approx(min_dist, dist_right):
			return Vector2(rect.end.x, point.y)
		if is_equal_approx(min_dist, dist_top):
			return Vector2(point.x, rect.position.y)
		return Vector2(point.x, rect.end.y)

	return Vector2(
		clampf(point.x, rect.position.x, rect.end.x),
		clampf(point.y, rect.position.y, rect.end.y)
	)
