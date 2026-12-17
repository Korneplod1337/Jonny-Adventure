extends Node
var _modifiers: Array[HitModifier] = []
var _modifier_ids: Dictionary = {}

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


## Assassination: первый удар → сколько уровней крита форсить (стаки предмета).
func try_assassination_first_hit(target: Node) -> int:
	var mod := get_modifier_by_id("assassination")
	if mod != null and mod.has_method("consume_first_hit_stacks"):
		return int(mod.consume_first_hit_stacks(target))
	return 0


func get_modifier_by_id(id: String) -> HitModifier:
	return _modifier_ids.get(id) as HitModifier


func _apply_modifiers(info: DamageInfo, per_target: bool) -> void:
	var execute_threshold := 0.0
	for modifier in _modifiers:
		if modifier.is_per_target() == per_target:
			if modifier is ExecuteLowHpHitModifier:
				execute_threshold += modifier.hp_threshold
			else:
				modifier.apply(info)
	for modifier in info.hit_modifiers:
		if modifier.is_per_target() == per_target:
			if modifier is ExecuteLowHpHitModifier:
				execute_threshold += modifier.hp_threshold
			else:
				modifier.apply(info)
	if per_target and info.weapon_attack != null:
		var player := get_tree().get_first_node_in_group("player")
		if player != null and player.has_method("get_boot_execution_bonus"):
			execute_threshold += player.get_boot_execution_bonus()
	ExecuteLowHpHitModifier.apply_threshold(info, execute_threshold)


func get_penetration(base: int, shot_modifiers: Array[HitModifier]) -> int:
	var value := base
	for modifier in _modifiers:
		value = modifier.modify_penetration(value)
	for modifier in shot_modifiers:
		value = modifier.modify_penetration(value)
	return value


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




func add_modifier(modifier: HitModifier, id: String = "") -> void:
	if id != "":
		remove_modifier_by_id(id)
		_modifier_ids[id] = modifier
	_modifiers.append(modifier)

func remove_modifier(modifier: HitModifier) -> void:
	_modifiers.erase(modifier)
	for key in _modifier_ids.keys():
		if _modifier_ids[key] == modifier:
			_modifier_ids.erase(key)
			break

func remove_modifier_by_id(id: String) -> void:
	if not _modifier_ids.has(id):
		return
	var modifier: HitModifier = _modifier_ids[id]
	_modifiers.erase(modifier)
	_modifier_ids.erase(id)


func promote_modifier(id: String) -> void:
	if _modifier_ids.has(id):
		_modifier_ids["promotion:" + id] = _modifier_ids[id]
		_modifier_ids.erase(id)

func clear_modifiers() -> void:
	_modifiers.clear()
	_modifier_ids.clear()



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
	apply_damage(target, hit_info.damage, hit_info.is_clear, hit_info.weapon_attack, weapon_source)


func apply_weapon_enchantment(enchantment: EnchantmentResource, target: Node, info: DamageInfo) -> void:
	enchantment.apply_on_hit(target, info.direction, info.hack, info.hack_direction, info.weapon_attack)
	if info.weapon_attack == null or not target is BaseEnemy:
		return
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return
	for neighbor in EnchantMaster.extra_targets(player, target):
		var direction: Vector2 = target.global_position.direction_to(neighbor.global_position)
		enchantment.apply_on_hit(neighbor, direction, info.hack, info.hack_direction, info.weapon_attack)


## Для уже рассчитанного урона: без повторного применения модификаторов.
func apply_damage(target: Node, amount: float, is_clear: bool, weapon_attack: WeaponAttack,
		weapon_source: Node = null) -> void:
	if weapon_attack != null and target is BaseEnemy:
		var hp_before: int = target.current_hp
		target.hit_from_weapon(amount, is_clear, weapon_attack)
		if is_instance_valid(target) and (target.current_hp < hp_before \
				or (amount > 0.0 and target.is_in_group("training_target"))):
			var player := get_tree().get_first_node_in_group("player")
			if player != null and player.has_method("on_weapon_damage_dealt"):
				player.on_weapon_damage_dealt(target)
				if weapon_source is BaseShot or (is_instance_valid(weapon_source) \
						and weapon_source.has_method("get_hit_echo_launch")):
					player.spawn_hit_echo(target, amount, weapon_attack, weapon_source)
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
	return body != null and body.has_method("hit") and body.name != "Player"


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
