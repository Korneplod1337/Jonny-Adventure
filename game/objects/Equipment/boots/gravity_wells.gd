class_name GravityWells
extends Base_equip

const PULL_RADIUS := 120.0
const PULL_DISTANCE := 12.0


static func on_hit(shot: BaseShot, target: Node) -> void:
	# Solaris is a SwordShot too: each enemy hit anchors its own well.
	if not shot is SwordShot or shot.weapon_attack == null or not target is BaseEnemy or target.is_dead:
		return
	_queue_pull(shot._get_player(), target.global_position, target.get_instance_id())


static func on_projectile_destroyed(shot: BaseShot) -> void:
	if not shot is SwordShot:
		_queue_pull(shot._get_player(), shot.global_position)


static func _queue_pull(player: Node, center: Vector2, anchor_id := 0) -> void:
	if is_instance_valid(player) and player.equipment_copies("Gravity_Wells") > 0:
		pull_enemies.call_deferred(player, center, player.combat_room_revision, anchor_id)


static func pull_enemies(player: Node, center: Vector2, room_revision: int, anchor_id := 0) -> void:
	if not is_instance_valid(player) or player.floor_transition_active \
			or player.combat_room_revision != room_revision:
		return
	var copies: int = player.equipment_copies("Gravity_Wells")
	if copies == 0:
		return
	var room: Node2D = player.get_combat_room()
	var magic_ratio := clampf(StatManager.get_stat(player, "magic") / 4.0, 0.0, 1.0)
	var radius := PULL_RADIUS * lerpf(1.0, 1.5, magic_ratio)
	var distance := PULL_DISTANCE * lerpf(1.0, 2.0, magic_ratio) * copies
	var rings := PullRings.new()
	rings.radius = radius
	rings.top_level = true
	rings.position = center
	rings.z_as_relative = false
	rings.z_index = 9
	(room if room != null else player.get_parent()).add_child(rings)
	for enemy in player.get_tree().get_nodes_in_group("Enemy"):
		if not enemy is BaseEnemy or enemy.is_dead or enemy.get_instance_id() == anchor_id:
			continue
		if room != null and not room.is_ancestor_of(enemy):
			continue
		var offset: Vector2 = center - enemy.global_position
		if offset.length_squared() <= radius * radius:
			enemy.move_and_collide(offset.limit_length(distance))


class PullRings extends Node2D:
	const PHASE_TIME := 0.1
	const PURPLE := Color("#c387df")
	var radius: float
	var elapsed := 0.0

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= PHASE_TIME * 2.0:
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var phase := elapsed / PHASE_TIME
		var color := Color(PURPLE, minf(phase, 1.0))
		var outer := radius * minf(1.0, 2.0 - phase)
		draw_arc(Vector2.ZERO, outer, 0.0, TAU, 96, color, 1.5, true)
		draw_arc(Vector2.ZERO, outer * 0.66, 0.0, TAU, 96, color, 1.5, true)
