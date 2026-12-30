extends SwordShot
class_name SolarisShot

const AURA_GROUP := "solaris_aura"
const PLAYER_OFFSET := Vector2(0, -10)
const AURA_META := "solaris_aura"
const MAX_TICKS_PER_PHYSICS_FRAME := 128

var _cooldown := 0.0
## Мини-ауры на креплениях Satellite (пусто если режим обычный).
var _orbit_auras: Array = []
var _satellite_mode := false
var _orbit_ctrl: SatelliteOrbitController
var _aura_origin: Vector2
const CRYSTAL_ECHO_VISUAL := preload("res://game/combat/combat_effects/equipment_echo_projectile.gd")
var _base_spec: ShotSpec
@onready var _aura_sprite: AnimatedSprite2D = $shot_Animated


func bind_owner_effects(_owner_effects: EffectContainer) -> void:
	# The persistent aura attacks using current owner stats on each tick.
	pass


func _build_damage_info(target: Node, amount: float) -> DamageInfo:
	var info := super(target, amount)
	if is_instance_valid(player):
		var owner_modifiers: Array[HitModifier] = player.effects.get_hit_modifiers()
		info.hit_modifiers = owner_modifiers + info.hit_modifiers
	return info


func _get_weapon_hit_point() -> Vector2:
	return _aura_origin


func _configure_weapon() -> void:
	extra_reload = 1
	self_damage_multiplier = 1
	speed = 0
	use_spread = false
	pellet_count = 1


func _ready() -> void:
	prepare_launch()
	_base_spec = ShotSpec.new(self)
	visible = false
	set_physics_process(false)
	rotation = 0.0

	# Инстанс от fire() — только для extra_reload у игрока, урон делает постоянная аура
	var existing := _find_for_player(player)
	if existing != null and existing != self:
		queue_free()
		return

	visible = true
	add_to_group(AURA_GROUP)
	if player:
		player.set_meta(AURA_META, self)
		_sync_satellite_mode()
	_update_aura_scale()
	_cooldown = 0.0
	set_physics_process(true)


func _exit_tree() -> void:
	_release_satellite()
	if is_instance_valid(player) and player.has_meta(AURA_META) and player.get_meta(AURA_META) == self:
		player.remove_meta(AURA_META)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		queue_free()
		return
	if player.shot_id != "Solaris":
		_deactivate()
		return

	# Держим ауру в том же мире/сцене, что и игрок.
	_ensure_same_scene_as_player()
	visible = player.equipment_copies("One_Bullet_Cult") == 0
	if not visible:
		_release_satellite()
		return

	_sync_satellite_mode()

	var new_range: float = player.atk_range
	if not is_equal_approx(new_range, atk_range):
		atk_range = new_range
		_update_aura_scale()
		_refresh_orbit_aura_scales()

	player.extra_fire_rate = extra_reload

	if _satellite_mode:
		_update_orbit_aura_positions()
	else:
		global_position = player.global_position + PLAYER_OFFSET
		rotation = 0.0

	if player.equipment_copies("Reverse_Trigger") > 0:
		_cooldown = 0.0
		return
	_cooldown -= delta
	var ticks := 0
	while _cooldown <= 0.0 and ticks < MAX_TICKS_PER_PHYSICS_FRAME:
		if not player.is_alive() or player.is_shooting_blocked():
			_cooldown = 0.0
			break
		_tick_aura()
		ticks += 1


func _tick_aura() -> void:
	weapon_attack = player.begin_weapon_attack()
	damage = int(StatManager.get_stat(player, "damage")) * int(weapon_attack.damage_multiplier)
	atk_range = player.atk_range
	var stage := EffectContainer.Stage.MELEE_LAUNCH
	hack = int(player.effects.resolve(stage, &"hack", _base_spec.hack))
	base_crit_bonus = player.effects.resolve(stage, &"base_crit_bonus", _base_spec.base_crit_bonus)
	critical_flower_power = player.effects.resolve(stage, &"critical_flower_power", _base_spec.critical_flower_power)
	steal_life_charge = player.take_weapon_heal_charge()
	player._on_shot_spawned_equips()
	enchantment = player.shot_enchantment
	extra_enchantment = null
	additional_enchantments.clear()
	var enchantments: Array[EnchantmentResource] = player.WILD_BOOTS.roll_enchantments(player)
	if not enchantments.is_empty():
		extra_enchantment = enchantments[0]
		additional_enchantments.assign(enchantments.slice(1))

	var circles := _get_attack_circles()
	_deal_attack_circles(circles)
	# Reverse Trigger places these repeats on its own half-second timeline.
	var delays: Array[float] = []
	if player.equipment_copies("Reverse_Trigger") == 0:
		delays = player.DOUBLE_SHOTS.delays(player)
	for delay in delays:
		var context := [weapon_attack, steal_life_charge, damage, enchantment, extra_enchantment, hack,
			base_crit_bonus, critical_flower_power, additional_enchantments.duplicate()]
		get_tree().create_timer(delay, false).timeout.connect(
			_deal_echo.bind(circles, context, player.combat_room_revision)
		)
	_queue_crystal_echo(circles)

	player.fire_rate = StatManager.get_stat(player, "fire_rate")
	_cooldown += maxf(player.fire_rate, 0.000001)


func repeat_charged_pulse() -> void:
	if weapon_attack:
		var circles := _get_attack_circles()
		_deal_attack_circles(circles)
		_queue_crystal_echo(circles)


func _ensure_same_scene_as_player() -> void:
	if player == null or not is_inside_tree():
		return
	var dest := get_tree().current_scene
	if dest == null:
		dest = player.get_parent()
	if dest == null:
		return
	if get_parent() != dest:
		reparent(dest)
		player.set_meta(AURA_META, self)


func _release_satellite() -> void:
	if is_instance_valid(_orbit_ctrl):
		_orbit_ctrl.release_aura(self)
	_orbit_ctrl = null
	_satellite_mode = false
	_clear_orbit_auras()


func _sync_satellite_mode() -> void:
	if not player.SatelliteOrbit:
		if _satellite_mode:
			_release_satellite()
			_update_aura_scale()
		_aura_sprite.show()
		return
	if not is_instance_valid(_orbit_ctrl):
		_orbit_ctrl = SatelliteOrbitController.for_player(player)
	_satellite_mode = true
	_orbit_ctrl.reserve_for_aura(self)
	var slots := _orbit_ctrl.get_max_slots()
	if _orbit_auras.size() != slots:
		_orbit_ctrl.snap_even_layout()
		_rebuild_orbit_auras(slots)
		_update_orbit_aura_positions()
	_aura_sprite.hide()
	$Crit.hide()


func _rebuild_orbit_auras(slots: int) -> void:
	_clear_orbit_auras()
	var aura_scale := _base_aura_scale() / float(slots)
	for i in slots:
		var aura := _make_orbit_visual(aura_scale)
		_orbit_auras.append({"node": aura, "slot": i})


func _make_orbit_visual(sc: float) -> Node2D:
	var holder := Node2D.new()
	holder.top_level = true
	holder.z_as_relative = false
	holder.z_index = z_index
	var copy := _aura_sprite.duplicate() as AnimatedSprite2D
	copy.show()
	holder.add_child(copy)
	holder.scale = Vector2(sc, sc)
	add_child(holder)
	return holder


func _clear_orbit_auras() -> void:
	for entry in _orbit_auras:
		var n = entry.get("node")
		if n != null and is_instance_valid(n):
			n.hide()
			n.queue_free()
	_orbit_auras.clear()


func _update_orbit_aura_positions() -> void:
	if not is_instance_valid(_orbit_ctrl):
		return
	for entry in _orbit_auras:
		var n: Node2D = entry.get("node") as Node2D
		var slot: int = int(entry.get("slot", 0))
		if n == null or not is_instance_valid(n):
			continue
		n.global_position = _orbit_ctrl.get_anchor_world_pos(slot)
		n.global_rotation = 0.0


func _refresh_orbit_aura_scales() -> void:
	if not _satellite_mode:
		return
	var nslot := maxi(_orbit_auras.size(), 1)
	var sc := _base_aura_scale() / float(maxi(nslot, 1))
	for entry in _orbit_auras:
		var n: Node2D = entry.get("node") as Node2D
		if n:
			n.scale = Vector2(sc, sc)


func _get_attack_circles() -> Array[Vector3]:
	var circles: Array[Vector3] = []
	if not _satellite_mode:
		_update_aura_scale()
		circles.append(Vector3(global_position.x, global_position.y, _get_aura_radius()))
		return circles
	_refresh_orbit_aura_scales()
	if not is_instance_valid(_orbit_ctrl):
		return circles
	var base_r := _get_aura_radius_unscaled()
	var nslot := maxi(_orbit_auras.size(), 1)
	var radius := base_r * (_base_aura_scale() / float(nslot))
	for entry in _orbit_auras:
		var slot: int = int(entry.get("slot", 0))
		var pos := _orbit_ctrl.get_anchor_world_pos(slot)
		circles.append(Vector3(pos.x, pos.y, radius))
	return circles


func _deal_attack_circles(circles: Array[Vector3]) -> void:
	for circle in circles:
		if circle.z > 0.0:
			_deal_aura_at(Vector2(circle.x, circle.y), circle.z + weapon_attack.area_bonus)
	if not _satellite_mode:
		_show_crit_effect()


func _deal_echo(circles: Array[Vector3], context: Array, room_revision: int) -> void:
	if not is_instance_valid(player) or player.shot_id != "Solaris" \
			or player.combat_room_revision != room_revision or player.floor_transition_active:
		return
	var current := [weapon_attack, steal_life_charge, damage, enchantment, extra_enchantment, hack,
		base_crit_bonus, critical_flower_power, additional_enchantments.duplicate()]
	_set_attack_context(context)
	_deal_attack_circles(circles)
	_queue_crystal_echo(circles)
	_set_attack_context(current)


func _set_attack_context(context: Array) -> void:
	weapon_attack = context[0]
	steal_life_charge = context[1]
	damage = context[2]
	enchantment = context[3]
	extra_enchantment = context[4]
	hack = context[5]
	base_crit_bonus = context[6]
	critical_flower_power = context[7]
	additional_enchantments.assign(context[8])


func _base_aura_scale() -> float:
	var size := clampf(0.8 + atk_range / 300.0, 0.8, 8.0) * get_attack_size_multiplier()
	if is_instance_valid(player):
		size *= player.get_saw_mask_size_multiplier()
	return size


func _update_aura_scale() -> void:
	_melee_size_scale = _base_aura_scale()
	if _satellite_mode:
		var n := _orbit_auras.size()
		scale = Vector2.ONE * (_melee_size_scale / float(maxi(n, 1)))
	else:
		scale = Vector2(_melee_size_scale, _melee_size_scale)


func _queue_crystal_echo(circles: Array[Vector3]) -> void:
	var copies: int = player.ECHO_CRYSTALS.copies(player)
	var valid_pulse := _can_deal_crystal_echo.bind(player.combat_room_revision)
	for index in copies:
		for circle in circles:
			var echo := CRYSTAL_ECHO_VISUAL.new()
			echo.position = ShotFactory.local_position(get_parent(), Vector2(circle.x, circle.y))
			echo.damage = damage * 0.5
			echo.attack = weapon_attack
			echo.pulse_radius = circle.z
			echo.pulse_is_valid = valid_pulse
			echo.collision_mask = collision_mask
			echo.pulse_delay = player.ECHO_CRYSTALS.delay(index)
			get_parent().add_child(echo)


func _can_deal_crystal_echo(room_revision: int) -> bool:
	return is_instance_valid(player) \
		and player.shot_id == "Solaris" and player.combat_room_revision == room_revision \
		and not player.floor_transition_active


func _get_opening_area_bonus() -> float:
	return 0.0


func _deal_aura_at(pos: Vector2, radius: float) -> void:
	_aura_origin = pos
	var space := get_world_2d().direct_space_state
	var circle := CircleShape2D.new()
	circle.radius = radius

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, pos)
	query.collision_mask = collision_mask
	query.collide_with_areas = false
	query.collide_with_bodies = true

	var hit_targets: Dictionary = {}
	for result in space.intersect_shape(query, 64):
		var body: Node = result.get("collider")
		if body == null:
			continue
		if body.is_in_group("player") or body.name == "Player":
			continue
		if body.has_method("hit") and not hit_targets.has(body):
			hit_targets[body] = true
			direction = pos.direction_to((body as Node2D).global_position)
			_deal_hit(body, _get_final_damage(body))


func _get_aura_radius_unscaled() -> float:
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null or col.shape == null:
		return 47.0
	var shape_scale := absf(col.scale.x)
	if col.shape is CircleShape2D:
		return (col.shape as CircleShape2D).radius * shape_scale
	return 47.0 * shape_scale


func _get_aura_radius() -> float:
	return _get_aura_radius_unscaled() * absf(scale.x)


func _show_crit_effect() -> void:
	if crit_sprite < 0:
		return
	var crit_node := get_node_or_null("Crit")
	if crit_node is AnimatedSprite2D:
		crit_node.frame = crit_sprite
		crit_node.show()
		crit_node.global_rotation = 0.0
		crit_node.global_position = global_position + CRIT_WORLD_OFFSET


func _on_body_entered(_body: Node) -> void:
	pass


func _allows_ricochet() -> bool:
	return false


func _uses_melee_ricochet() -> bool:
	return false


func _on_frame_changed() -> void:
	pass


func _on_animation_finished() -> void:
	pass


static func _find_for_player(p: Node) -> SolarisShot:
	if is_instance_valid(p) and p.has_meta(AURA_META):
		var aura = p.get_meta(AURA_META)
		if is_instance_valid(aura) and aura is SolarisShot and not aura.is_queued_for_deletion():
			return aura
	return null


static func scale_cooldown_for_player(p: Node, factor: float) -> void:
	var aura := _find_for_player(p)
	if aura != null and aura._cooldown > 0.0:
		aura._cooldown *= factor


static func remove_for_player(p: Node) -> void:
	var aura := _find_for_player(p)
	if aura != null:
		aura._deactivate()


func _deactivate() -> void:
	set_physics_process(false)
	hide()
	_release_satellite()
	queue_free()


## Вызвать после смены этажа / сцены — пересоздать ауру если Solaris экипирован.
static func ensure_for_player(p: Node) -> SolarisShot:
	if not is_instance_valid(p) or not p.is_alive():
		return null
	if str(p.get("shot_id")) != "Solaris":
		return null
	var existing := _find_for_player(p)
	if existing != null:
		if existing.get_tree() == p.get_tree():
			existing._ensure_same_scene_as_player()
			return existing
	# Старая аура умерла со сценой — спавним заново.
	var scene: PackedScene = p.get("shot_scene") as PackedScene
	if scene == null:
		return null
	var aura: SolarisShot = scene.instantiate() as SolarisShot
	if aura == null:
		return null
	aura.player = p
	aura.damage = p.damage
	aura.atk_range = p.atk_range
	var dest := p.get_tree().current_scene
	if dest == null:
		dest = p.get_parent()
	if dest == null:
		aura.queue_free()
		return null
	aura.position = ShotFactory.local_position(dest, p.global_position + PLAYER_OFFSET)
	ShotFactory.spawn(dest, aura)
	return aura
