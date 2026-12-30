extends Base_equip

const WAIT := 6.0
const DOUBLE_STACK_STEP := 2.0
const MARK_OFFSET := Vector2(0, -55)


func effect_off() -> void:
	if not has_promoted_copy():
		get_player().contract.cancel()


static func wait_time(copies: int) -> float:
	# A promoted copy plus a worn duplicate cuts the wait, but not the reward.
	return maxf(1.0, WAIT - DOUBLE_STACK_STEP * float(maxi(copies - 1, 0)))


class Indicator extends Node2D:
	const SEGMENTS := 40
	const DISC_RADIUS := 8.8
	const FILL_RADIUS := 7.2
	const RIM_RADIUS := 9.4
	const BASE_ALPHA := 0.6
	const IDLE_DISC := Color("25182b")
	const IDLE_FILL := Color("d98b32")
	const IDLE_RIM := Color("3c2939")
	const SUCCESS_FILL := Color("ffe98a")
	const SUCCESS_RIM := Color("ffd45c")
	const FAIL_DISC := Color("35151d")
	const FAIL_FILL := Color("8e1828")
	const FAIL_RIM := Color("9b2534")
	const BURN_FILL := Color("ffd15c")
	const BURN_RIM := Color("fff2b8")

	var _disc: Polygon2D
	var _fill: Polygon2D
	var _rim: Line2D
	var _fail_time := -1.0
	var _fail_origin := Vector2.ZERO

	func _init() -> void:
		# Standard Polygon2D/Line2D nodes are also captured for the partner's world.
		_disc = Polygon2D.new()
		_disc.name = "Disc"
		_disc.polygon = _circle(DISC_RADIUS)
		_disc.color = IDLE_DISC
		_disc.z_index = 0
		add_child(_disc)

		_fill = Polygon2D.new()
		_fill.name = "Fill"
		_fill.polygon = _sector(0.0)
		_fill.color = IDLE_FILL
		_fill.z_index = 1
		add_child(_fill)

		_rim = Line2D.new()
		_rim.name = "Rim"
		_rim.width = 2.0
		_rim.default_color = IDLE_RIM
		_rim.joint_mode = Line2D.LINE_JOINT_ROUND
		_rim.points = _ring()
		_rim.z_index = 2
		add_child(_rim)
		modulate.a = BASE_ALPHA

	static func _circle(radius: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i in SEGMENTS:
			points.append(Vector2.RIGHT.rotated(TAU * float(i) / float(SEGMENTS)) * radius)
		return points

	static func _ring() -> PackedVector2Array:
		var points := _circle(RIM_RADIUS)
		points.append(points[0])
		return points

	static func _sector(fraction: float) -> PackedVector2Array:
		var f := clampf(fraction, 0.0, 1.0)
		if f >= 1.0:
			return _circle(FILL_RADIUS)
		var points := PackedVector2Array([Vector2.ZERO])
		var sweep := TAU * f
		# Clockwise from twelve o'clock.
		for i in range(SEGMENTS + 1):
			var angle := -PI * 0.5 + sweep * float(i) / float(SEGMENTS)
			points.append(Vector2.RIGHT.rotated(angle) * FILL_RADIUS)
		return points

	func show_progress(fraction: float) -> void:
		_fail_time = -1.0
		modulate = Color(1.0, 1.0, 1.0, BASE_ALPHA)
		_disc.color = IDLE_DISC
		_rim.default_color = IDLE_RIM
		_fill.color = IDLE_FILL
		_fill.visible = fraction > 0.0001
		_fill.polygon = _sector(fraction)

	func play_success() -> void:
		_disc.color = Color("3a2a20")
		_fill.color = SUCCESS_FILL
		_fill.visible = true
		_fill.polygon = _sector(1.0)
		_rim.default_color = SUCCESS_RIM
		_rim.width = 2.4
		var tween := create_tween().set_parallel()
		tween.tween_property(self, "scale", Vector2.ONE * 1.18, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "modulate:a", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(queue_free)

	func play_failure() -> void:
		_disc.color = FAIL_DISC
		_fill.color = FAIL_FILL
		_rim.default_color = FAIL_RIM
		_rim.width = 2.2
		_fail_origin = position
		_fail_time = 0.0

	func _process(delta: float) -> void:
		if _fail_time < 0.0:
			return
		_fail_time += delta
		var t := _fail_time
		position.x = _fail_origin.x + sin(t * 85.0) * 3.2 * (1.0 - clampf(t / 0.5, 0.0, 1.0))
		modulate.a = BASE_ALPHA * (1.0 - clampf((t - 0.3) / 0.22, 0.0, 1.0))
		if t >= 0.52:
			queue_free()

	func play_burn() -> void:
		_fail_time = -1.0
		_disc.color = Color("4a2c1c")
		_fill.color = BURN_FILL
		_fill.visible = true
		_fill.polygon = _sector(1.0)
		_rim.default_color = BURN_RIM
		_rim.width = 2.4
		scale = Vector2.ONE * 0.25
		modulate = Color(1.0, 0.92, 0.62, 0.0)
		var appear := create_tween().set_parallel()
		appear.tween_property(self, "scale", Vector2.ONE * 1.16, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		appear.tween_property(self, "modulate", Color(1.0, 1.0, 1.0, BASE_ALPHA), 0.12)
		appear.chain().tween_callback(_burn_away)

	func _burn_away() -> void:
		var tween := create_tween().set_parallel()
		tween.tween_property(self, "position:y", position.y - 18.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "scale", Vector2(0.74, 0.08), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(self, "modulate", Color(1.0, 0.32, 0.06, 0.0), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.chain().tween_callback(queue_free)


class Trial:
	var indicator: Indicator
	var elapsed := 0.0
	var duration := WAIT
	var active := false
	var completed := false
	var _player: Node

	func _sync_duration() -> void:
		if completed or not is_instance_valid(_player):
			return
		var copies: int = _player.equipment_copies("Pacifist_Contract")
		if copies > 0:
			duration = maxf(1.0, WAIT - DOUBLE_STACK_STEP * float(maxi(copies - 1, 0)))

	func enter(player: Node, room: Node) -> void:
		cancel()
		if not room or not "_room_clear_emitted" in room or room._room_clear_emitted \
				or not player.is_alive() or player.equipment_copies("Pacifist_Contract") == 0:
			return
		_player = player
		elapsed = 0.0
		completed = false
		_sync_duration()
		active = true
		indicator = Indicator.new()
		indicator.name = "PacifistTimer"
		indicator.z_index = 25
		indicator.position = MARK_OFFSET
		player.add_child(indicator)
		indicator.show_progress(0.0)

	func advance(delta: float) -> void:
		if not active or completed:
			return
		# Picking up a duplicate (or losing one) changes the requirement live.
		_sync_duration()
		elapsed = minf(duration, elapsed + delta)
		if elapsed + 0.000001 < duration:
			if is_instance_valid(indicator):
				indicator.show_progress(elapsed / duration)
			return
		elapsed = duration
		completed = true
		var shown := indicator
		indicator = null
		if is_instance_valid(shown):
			shown.play_success()

	func fired() -> void:
		if not active or completed or elapsed + 0.000001 >= duration:
			return
		active = false
		elapsed = 0.0
		_player = null
		var shown := indicator
		indicator = null
		if is_instance_valid(shown):
			shown.play_failure()

	func cancel() -> void:
		active = false
		completed = false
		elapsed = 0.0
		_player = null
		if is_instance_valid(indicator):
			indicator.hide()
			indicator.queue_free()
		indicator = null

	func consume(player: Node) -> int:
		var copies: int = player.equipment_copies("Pacifist_Contract")
		var completed_trial: bool = active and completed and copies > 0 and player.is_alive()
		if is_instance_valid(indicator):
			indicator.queue_free()
		indicator = null
		active = false
		completed = false
		elapsed = 0.0
		_player = null
		if not completed_trial:
			return 0
		var mark := Indicator.new()
		mark.name = "PacifistBurn"
		mark.z_index = 25
		mark.position = MARK_OFFSET
		player.add_child(mark)
		mark.play_burn()
		return 1


static func settle(room: Node) -> int:
	var steps := 0
	for actor in DungeonManager.members:
		if actor.get_combat_room() == room:
			steps = maxi(steps, actor.contract.consume(actor))
	return mini(steps, 1)


static func upgrade(room: Node, scene: PackedScene, steps: int) -> PackedScene:
	if steps <= 0:
		return scene
	var dungeon := room.get_tree().current_scene
	if dungeon and "extra_floor" in dungeon and not dungeon.extra_floor.took_damage:
		return room.CHEST_TREASURE
	if scene == room.CHEST_SMALL:
		return room.CHEST_BIG
	if scene == room.CHEST_BIG:
		return room.CHEST_TREASURE
	return scene
