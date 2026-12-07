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
	player = get_tree().get_first_node_in_group("player")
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
	player = get_tree().get_first_node_in_group("player")
	if player == null:
		# Переход уровня — ждём игрока, не самоуничтожаемся.
		return
	if player.shot_id != "Solaris":
		_deactivate()
		return

	# Держим ауру в том же мире/сцене, что и игрок.
	_ensure_same_scene_as_player()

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

	_cooldown -= delta
	var ticks := 0
	while _cooldown <= 0.0 and ticks < MAX_TICKS_PER_PHYSICS_FRAME:
		if player.movement_locked or player.attack_locked:
			_cooldown = 0.0
			break
		_tick_aura()
		ticks += 1


func _tick_aura() -> void:
	weapon_attack = WeaponAttack.new()
	damage = int(StatManager.get_stat(player, "damage"))
	atk_range = player.atk_range
	var stage := EffectContainer.Stage.MELEE_LAUNCH
	hack = int(player.effects.resolve(stage, &"hack", _base_spec.hack))
	base_crit_bonus = player.effects.resolve(stage, &"base_crit_bonus", _base_spec.base_crit_bonus)
	critical_flower_power = player.effects.resolve(stage, &"critical_flower_power", _base_spec.critical_flower_power)
	steal_life_charge = player.take_weapon_heal_charge()
	player._on_shot_spawned_equips()
	enchantment = player.shot_enchantment
	extra_enchantment = null
	if GameState.WildBoots:
		var magic := StatManager.get_stat(player, "magic")
		var chance := lerpf(0.2, 0.4, clampf(magic / 4.0, 0.0, 1.0))
		if randf() < chance:
			extra_enchantment = EquipManager.roll_guaranteed_enchantment()

	if _satellite_mode:
		_deal_orbit_auras_damage()
	else:
		_deal_aura_damage()

	player.fire_rate = StatManager.get_stat(player, "fire_rate")
	_cooldown += maxf(player.fire_rate, 0.000001)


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
	if not GameState.SatelliteOrbit:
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


func _deal_orbit_auras_damage() -> void:
	_refresh_orbit_aura_scales()
	if not is_instance_valid(_orbit_ctrl):
		return
	var base_r := _get_aura_radius_unscaled()
	var nslot := maxi(_orbit_auras.size(), 1)
	var radius := base_r * (_base_aura_scale() / float(nslot))
	if radius <= 0.0:
		return
	for entry in _orbit_auras:
		var slot: int = int(entry.get("slot", 0))
		var pos := _orbit_ctrl.get_anchor_world_pos(slot)
		_deal_aura_at(pos, radius)


func _base_aura_scale() -> float:
	return clampf(0.8 + atk_range / 300.0, 0.8, 8.0)


func _update_aura_scale() -> void:
	_melee_size_scale = _base_aura_scale()
	if _satellite_mode:
		var n := _orbit_auras.size()
		scale = Vector2.ONE * (_melee_size_scale / float(maxi(n, 1)))
	else:
		scale = Vector2(_melee_size_scale, _melee_size_scale)


func _deal_aura_damage() -> void:
	_update_aura_scale()
	var radius := _get_aura_radius()
	if radius <= 0.0:
		return
	_deal_aura_at(global_position, radius)
	_show_crit_effect()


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
	if p == null or not is_instance_valid(p):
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
