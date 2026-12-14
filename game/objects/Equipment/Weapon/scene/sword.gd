extends BaseShot
class_name SwordShot

const MELEE_COPY_DECAY := 0.85
const MELEE_TIP_OFFSET_MULT := 100.0

@onready var anim_sprite: AnimatedSprite2D = $shot_Animated
@onready var col_shape: CollisionShape2D = $CollisionShape2D

var _melee_size_scale: float = 1.0
var _fire_direction := Vector2.RIGHT
var _melee_boomerang_legs: Array = []
var _melee_boomerang_leg_index := 0
var _melee_boomerang_copy := false
var _melee_spin_duration := 0.0
var _tutorial_hit_targets := {}


func _configure_weapon() -> void:
	speed = 0
	extra_reload = 1
	self_damage_multiplier = 0.8


func _ready() -> void:
	prepare_launch()
	rotation = direction.angle()
	if not _melee_boomerang_copy:
		_fire_direction = direction.normalized()
	_melee_size_scale = clampf(0.4 + get_effective_range() / 300.0, 0.6, 4.0) * get_attack_size_multiplier()
	scale = Vector2(_melee_size_scale, _melee_size_scale)

	if spread_shot_enabled and not _melee_boomerang_copy:
		_play_attack_sfx()
		call_deferred("_deferred_melee_star_and_spread")
		return

	if not _melee_boomerang_copy:
		_play_attack_sfx()
		if boomerang_power > 0:
			_melee_boomerang_legs = BoomerangPath.build_legs(boomerang_power)

	if not anim_sprite.is_connected("frame_changed", Callable(self, "_on_frame_changed")):
		anim_sprite.frame_changed.connect(_on_frame_changed)
	if not anim_sprite.is_connected("animation_finished", Callable(self, "_on_animation_finished")):
		anim_sprite.animation_finished.connect(_on_animation_finished)
	if not is_connected("body_entered", Callable(self, "_on_body_entered")):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited_ricochet):
		body_exited.connect(_on_body_exited_ricochet)

	if satellite_enabled and GameState.SatelliteOrbit:
		# Сразу первый кадр — не проигрывать замах до конца (иначе «застревает»).
		anim_sprite.play("default")
		anim_sprite.pause()
		anim_sprite.frame = 0
		_on_frame_changed()
		call_deferred("_try_apply_star_fruit")
		call_deferred("_deferred_melee_satellite_register")
	else:
		anim_sprite.play("default")
		_on_frame_changed()
		call_deferred("_try_apply_star_fruit")
		call_deferred("_try_register_satellite")


func _deferred_melee_satellite_register() -> void:
	_try_register_satellite()
	# Если орбита не взяла снаряд — не оставляем вечный замороженный спрайт.
	if not exploded and not satellite_orbit:
		queue_free()
		return
	# Анимация больше не управляет жизнью на орбите.
	if anim_sprite and anim_sprite.is_connected("animation_finished", Callable(self, "_on_animation_finished")):
		anim_sprite.animation_finished.disconnect(_on_animation_finished)


func _physics_process(delta: float) -> void:
	if exploded:
		return
	if satellite_orbit:
		_physics_process_satellite(delta)


func _uses_melee_ricochet() -> bool:
	return true


func _get_flight_direction() -> Vector2:
	var dir := direction.normalized()
	if dir != Vector2.ZERO:
		return dir
	dir = _fire_direction.normalized()
	if dir != Vector2.ZERO:
		return dir
	return Vector2.RIGHT


func _on_body_entered(body: Node) -> void:
	if exploded:
		return
	if body.name == "Player" or body.is_in_group("player"):
		return
	if _ricochet_overlap_id != 0 and body.get_instance_id() == _ricochet_overlap_id:
		return

	if body.has_method("hit"):
		if not _is_ricochet_ignored(body):
			# The moving hitbox can leave and reenter the same enemy within one swing.
			if GameState.in_tutorial:
				var target_id := body.get_instance_id()
				if _tutorial_hit_targets.has(target_id):
					return
				_tutorial_hit_targets[target_id] = true
			_deal_hit(body, _get_final_damage(body))
		_try_ricochet(body)
	else:
		_try_ricochet(body)


func _perform_melee_ricochet(body: Node) -> bool:
	if satellite_orbit:
		ricochet -= 1
		satellite_orbit_sign *= -1.0
		if _satellite_ctrl and _satellite_ctrl.has_method("flip_anchor_sign_for_shot"):
			_satellite_ctrl.flip_anchor_sign_for_shot(self)
		if is_instance_valid(body):
			_ricochet_overlap_id = body.get_instance_id()
		return true

	var bounce := _compute_bounce_info(body)
	var normal: Vector2 = bounce.normal
	var hit_point: Vector2 = bounce.point
	var in_dir := _get_flight_direction()
	var out_dir := _apply_ricochet_spread(in_dir.bounce(normal))
	if out_dir.length_squared() < 0.0001:
		out_dir = _apply_ricochet_spread(-in_dir)

	ricochet -= 1

	var bounce_id := body.get_instance_id() if is_instance_valid(body) else 0
	if bounce_id != 0:
		_ricochet_overlap_id = bounce_id

	# Tip of current swing sits on impact; slash continues along bounce direction.
	var tip_local := col_shape.position if col_shape else Vector2.ZERO
	var tip_world_offset := tip_local.rotated(out_dir.angle()) * scale
	var spawn_pos := hit_point - tip_world_offset + normal * 4.0

	var parent_node := get_parent()
	if parent_node == null:
		return false

	var copy := _create_melee_copy(ShotSpec.new(self), out_dir)
	copy._fire_direction = out_dir
	if bounce_id != 0:
		copy._ricochet_ignore_ids.append(bounce_id)
	copy.monitoring = false
	copy.position = ShotFactory.local_position(parent_node, spawn_pos)
	ShotFactory.spawn.call_deferred(parent_node, copy)
	copy.set_deferred("monitoring", true)
	return true


func _create_melee_copy(spec: ShotSpec, out_dir: Vector2) -> SwordShot:
	var copy := ShotFactory.create_child(self, spec, out_dir) as SwordShot
	copy._melee_boomerang_copy = true
	copy._melee_boomerang_legs = _melee_boomerang_legs
	copy._melee_boomerang_leg_index = _melee_boomerang_leg_index
	copy._melee_spin_duration = _melee_spin_duration
	return copy


func _on_frame_changed() -> void:
	var frame = anim_sprite.frame

	match frame:
		0:
			col_shape.position = Vector2(50, -34)
			col_shape.rotation = 0.45
		1:
			col_shape.position = Vector2(55.25, -25.5)
			col_shape.rotation = 0.82
		2:
			col_shape.position = Vector2(58.5, -17)
			col_shape.rotation = 1.09
		3:
			col_shape.position = Vector2(62.75, -8.5)
			col_shape.rotation = 1.36
		4:
			col_shape.position = Vector2(67, 0)
			col_shape.rotation = 1.65
		5:
			col_shape.position = Vector2(62, 11)
			col_shape.rotation = 2
		6:
			col_shape.position = Vector2(55, 22)
			col_shape.rotation = 2.37
		7:
			col_shape.position = Vector2(48, 32)
			col_shape.rotation = 2.74


func _on_animation_finished() -> void:
	if exploded:
		return
	if satellite_orbit or satellite_armed:
		# На Satellite жизнь считает satellite_time_left — анимацию не зацикливаем.
		anim_sprite.pause()
		anim_sprite.frame = 0
		_on_frame_changed()
		return
	_try_spawn_melee_boomerang_copy()
	_finish_shot()


func _try_spawn_melee_boomerang_copy() -> bool:
	var next_index := _melee_boomerang_leg_index + 1
	if next_index >= _melee_boomerang_legs.size():
		return false

	var leg: Dictionary = _melee_boomerang_legs[next_index]
	var spec := ShotSpec.new(self)
	spec.atk_range *= MELEE_COPY_DECAY
	var copy := _create_melee_copy(spec, _fire_direction if leg.forward else -_fire_direction)
	copy._melee_boomerang_leg_index = next_index
	copy._fire_direction = _fire_direction
	if _melee_spin_duration > 0.0:
		copy._melee_spin_duration = _melee_spin_duration * MELEE_COPY_DECAY

	var tip_offset := direction.normalized() * (_melee_size_scale * MELEE_TIP_OFFSET_MULT)
	var parent := get_parent()
	copy.position = ShotFactory.local_position(parent, global_position + tip_offset)
	ShotFactory.spawn(parent, copy)
	return true


func explosion(_animation_index) -> void:
	pass


func _on_explosion_finished() -> void:
	pass
