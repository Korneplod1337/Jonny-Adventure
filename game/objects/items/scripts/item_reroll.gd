extends Node2D

const BACKLIGHT := preload("res://game/objects/shadow/backlight.gd")
const SHUFFLE_SFX := preload("res://sound/sound/card_shuffle.wav")
const PICKUP_INTERVAL := 0.1
const ORBIT_RADIUS := 100.0
const INNER_RING_LIMIT := 18
const LANDING_MASK := 16 | 32 | 128

var _player: CharacterBody2D
var _hud: Node
var _results: Array[Dictionary]
var _icons: Array[Sprite2D] = []
var _pending_drops: Array[Item] = []
var _owns_reroll := false


func begin(player: CharacterBody2D, hud: Node, results: Array[Dictionary]) -> void:
	_player = player
	_hud = hud
	_results = results
	_owns_reroll = true
	_player.inventory.reroll_active = true
	_player.inventory.reserve_rerolled_uniques(results)
	player.set_movement_locked(true)
	player.set_victory_controls(true)
	if hud:
		hud.set_ui_locked(true)
	global_position = player.global_position + Vector2(0, -16)
	z_index = player.z_index + 4
	_animate.call_deferred()


func _animate() -> void:
	await _show_flash()
	await _eject_inventory()
	var expand := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for index in _icons.size():
		expand.tween_property(_icons[index], "position", _radial_offset(index, ORBIT_RADIUS), 0.25)
	await expand.finished
	var spin := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	spin.tween_method(_orbit, 0.0, TAU, 1.20)
	await spin.finished
	await _mix_icons()
	await _scatter_results()
	if get_parent().has_method("refresh_minimap"):
		get_parent().refresh_minimap()
	_release_controls()
	queue_free()


func _show_flash() -> void:
	var glow := Sprite2D.new()
	glow.z_index = _player.z_index - z_index - 1
	glow.scale = Vector2(2.0, 2.0)
	add_child(glow)
	SoundManager.play_shine()
	for index in 5:
		glow.texture = BACKLIGHT.TEXTURES[randi_range(1, 4)]
		glow.rotation += 0.14
		await create_tween().tween_interval(0.06).finished
	glow.queue_free()


func _eject_inventory() -> void:
	for index in _results.size():
		var removed: Dictionary = _player.inventory.remove_latest_inventory_pickup(_player)
		var icon := Sprite2D.new()
		icon.texture = _player.inventory.remove_item_copy(removed.id)
		icon.scale = Vector2(2, 2)
		add_child(icon)
		_icons.append(icon)
		SoundManager.play(SHUFFLE_SFX, 0.0, randf_range(0.95, 1.07))
		var pop := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		pop.tween_property(icon, "position", _radial_offset(index, 34.0), PICKUP_INTERVAL)
		await pop.finished


func _orbit(angle: float) -> void:
	for index in _icons.size():
		_icons[index].position = _radial_offset(index, ORBIT_RADIUS).rotated(angle)


func _mix_icons() -> void:
	var inward := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for icon in _icons:
		inward.tween_property(icon, "position", icon.position.normalized() * 12.0, 0.22)
	await inward.finished
	var order := _icons.duplicate()
	for step in 10:
		order.shuffle()
		for index in order.size():
			var icon: Sprite2D = order[index]
			icon.z_index = index
			icon.position = Vector2.from_angle(randf() * TAU) * randf_range(2.0, 13.0)
		await create_tween().tween_interval(PICKUP_INTERVAL).finished


func _scatter_results() -> void:
	var burst := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for index in _results.size():
		var result := _results[index]
		var drop := result.scene.instantiate() as Item
		drop.cost = 0
		drop.loot_tier = result.tier
		var landing := _reachable_landing(_scatter_offset(index, _results.size()))
		drop.position = ShotFactory.local_position(get_parent(), landing)
		_pending_drops.append(drop)
		var icon := _icons[index]
		icon.texture = drop.item_icon
		icon.z_index = 0
		icon.global_position = _player.global_position
		burst.tween_property(icon, "global_position", landing, 0.31)
	SoundManager.play_breaking()
	await burst.finished
	for drop in _pending_drops:
		get_parent().add_child(drop)
	_pending_drops.clear()


func _scatter_offset(index: int, total: int) -> Vector2:
	var inner_count := mini(total, INNER_RING_LIMIT)
	var inner_step := TAU / inner_count
	if index < inner_count:
		var angle := index * inner_step - PI / 2.0
		return Vector2.from_angle(angle) * randf_range(40.0, 80.0)

	var outer_step := TAU / (total - inner_count)
	var angle := (index - inner_count) * outer_step + inner_step / 2.0 - PI / 2.0
	return Vector2.from_angle(angle) * randf_range(90.0, 130.0)


func _reachable_landing(offset: Vector2) -> Vector2:
	var space := _player.get_world_2d().direct_space_state
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, _player.global_position)
	query.collision_mask = LANDING_MASK
	query.motion = offset
	var fractions := space.cast_motion(query)
	var safe_fraction := fractions[0] if not fractions.is_empty() else 0.0
	return _player.global_position + offset * safe_fraction


func _radial_offset(index: int, radius: float) -> Vector2:
	return Vector2.from_angle(TAU * index / _results.size() - PI / 2.0) * radius


func _release_controls() -> void:
	if not _owns_reroll:
		return
	_owns_reroll = false
	if is_instance_valid(_player):
		_player.inventory.reroll_active = false
	if is_instance_valid(_player) and _player.is_inside_tree() and not _player.is_queued_for_deletion():
		_player.set_victory_controls(false)
		_player.set_movement_locked(false)
	if is_instance_valid(_hud) and _hud.is_inside_tree():
		_hud.set_ui_locked(false)


func _exit_tree() -> void:
	for drop in _pending_drops:
		drop.free()
	_release_controls()
