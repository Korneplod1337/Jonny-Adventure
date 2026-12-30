extends Node2D

const RADIUS := 54.0
const SPACING := 24.0
var revision: int
var _lifetime: float
var _elapsed := 0.0
var _scan_in := 0.0
var _points: Array[Vector2] = []
var _times: Array[float] = []
var _attack := WeaponAttack.new()
var _ice := IceEnchantment.new()
const FOG := preload("res://image/equip/ability/AbsoluteZero_mist.png")
var _wisps: Array[Sprite2D] = []
var _affected := {}


func setup(player: Node, lifetime: float) -> void:
	revision = player.combat_room_revision
	_lifetime = lifetime
	_attack.shooter = player
	_ice.level = 1
	z_index = -2


func deposit(world_pos: Vector2) -> void:
	var point := to_local(world_pos)
	if not _points.is_empty():
		var from := _points.back() as Vector2
		var distance := from.distance_to(point)
		if distance < SPACING and _elapsed - _times.back() < 0.24:
			return
		# Fill gaps at high movement speed, but never bridge a teleport.
		if distance < RADIUS * 5:
			for i in range(1, ceili(distance / SPACING)):
				_add_patch(from.move_toward(point, SPACING * i))
	_add_patch(point)


func _add_patch(point: Vector2) -> void:
	_points.append(point)
	_times.append(_elapsed)
	var wisp := Sprite2D.new()
	wisp.texture = FOG
	wisp.position = point
	wisp.modulate.a = 0.0
	add_child(wisp)
	_wisps.append(wisp)


func _physics_process(delta: float) -> void:
	var player := _attack.shooter
	if not is_instance_valid(player) or revision != player.combat_room_revision:
		queue_free()
		return
	_elapsed += delta
	while not _times.is_empty() and _elapsed - _times[0] >= _lifetime:
		_times.pop_front()
		_points.pop_front()
		_wisps.pop_front().queue_free()
	if _times.is_empty():
		queue_free()
		return
	for i in _wisps.size():
		var age := _elapsed - _times[i]
		var phase := _times[i] * 19.0 + age
		_wisps[i].position = _points[i] + Vector2(cos(phase) * 9.0, sin(phase) * 6.0)
		_wisps[i].scale = Vector2.ONE * (1.2 + age * 0.08)
		_wisps[i].modulate.a = 0.6 * smoothstep(0.0, 0.18, age) * smoothstep(0.0, 0.8, _lifetime - age)
	queue_redraw()
	_scan_in -= delta
	if _scan_in > 0.0:
		return
	_scan_in = 0.08
	var inside := {}
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if not enemy is BaseEnemy or enemy.is_dead or not enemy.is_visible_in_tree() \
				or not get_parent().is_ancestor_of(enemy):
			continue
		var pos := to_local(enemy.global_position)
		for point in _points:
			if point.distance_squared_to(pos) > RADIUS * RADIUS:
				continue
			var id := enemy.get_instance_id()
			# Leave stronger ice intact. Refresh if the enemy stays in the haze.
			if &"freeze" not in enemy.active_effects or (_affected.has(id) \
					and _affected[id].token == enemy.slow_token and _affected[id].refresh <= _elapsed):
				_ice.apply_on_hit(enemy, Vector2.ZERO, 0, Vector2.ZERO, _attack)
				inside[id] = {"token": enemy.slow_token, "refresh": _elapsed + 2.0}
			elif _affected.has(id):
				inside[id] = _affected[id]
			break
	_affected = inside


func _draw() -> void:
	for i in _points.size():
		var age := _elapsed - _times[i]
		var alpha := smoothstep(0.0, 0.18, age) * smoothstep(0.0, 0.8, _lifetime - age)
		var phase := _times[i] * 19.0 + age
		var center := _points[i] + Vector2(cos(phase) * 9.0, sin(phase) * 6.0)
		var spark := center + Vector2(sin(phase * 2.0) * 31, -age * 9.0)
		draw_rect(Rect2(spark, Vector2(3, 3)), Color(0.8, 1, 1, alpha * 0.7))
