class_name BaseEnemy
extends CharacterBody2D

var coin_scene = preload("res://game/objects/coins/Coin.tscn")
const IRON_MAIDEN_EXPLOSION := preload("res://game/combat/combat_effects/iron_maiden_explosion.tscn")
const IRON_MAIDEN_DAMAGE_RATIO := 0.25
const IRON_MAIDEN_RADIUS := 50.0

@export var move_speed: float = 100.0:
	get:
		return move_speed * get_gravity_speed_multiplier()

var _gravity_slow_timer: SceneTreeTimer
var base_move_speed := move_speed
var slow_token: int = 0
var poison: float = 0
var effect_protection: float = 1
var _poison_by_player := {}
var _current_weapon_attack: WeaponAttack
var _execute_threshold := 0.0
var _suppress_hit_procs := false

## Крутится в инспекторе. _apply_cooldown_buff() накидывает сложность + GameState.enemy_cooldown_multiplier.
@export var cooldown_time: float = 1.5
var base_hp: int = 50 
var damage: int = 1

@export var use_base_move_towards_player: bool = false
@export var use_pathfinding: bool = false
@export var drop_coin_on_death: bool = true
## Расстояние до следующей точки маршрута при непрерывном движении (паук и др.).
## Меньше — точнее на поворотах, больше — плавнее. На рывки червя не влияет.
@export var path_desired_distance: float = 8.0
@export var deals_melee_damage: bool = true
## Останавливать движение, пока враг наносит урон через HitArea (Hog и Aries отключают).
@export var stop_on_melee_hit: bool = true
## Пауза между ударами HitArea. 0 = каждый кадр, пока игрок в зоне.
@export var melee_hit_cooldown: float = 0.0
var base_move_stop_distance: float = 8.0
const NAV_LOCAL_MAX_DISTANCE_SQ := 250.0 * 250.0
const PATHFIND_UPDATE_INTERVAL := 0.2

var _pathfind_cooldown: float = 0.0
var _cached_nav_path: PackedVector2Array = PackedVector2Array()
var _melee_hit_cooldown_left: float = 0.0

var player_in_hit_range: bool = false
var player_in_vision: bool = false
var active: bool = false

var current_hp: int
var is_dead: bool = false

var player: CharacterBody2D
var _killer: Node
const RETARGET_DISTANCE_RATIO := 4.0


func switch_to_nearest_target() -> void:
	player = DungeonManager.nearest_alive(global_position)
	_pathfind_cooldown = 0.0


func can_change_target() -> bool:
	return true


func update_target() -> void:
	if not is_instance_valid(player) or not player.is_alive() or player.is_queued_for_deletion():
		switch_to_nearest_target()
		return
	if DungeonManager.members.size() < 2 or not can_change_target():
		return
	var nearest := DungeonManager.nearest_alive(global_position)
	if nearest == null or nearest == player:
		return
	var current_distance := global_position.distance_squared_to(player.global_position)
	var nearest_distance := global_position.distance_squared_to(nearest.global_position)
	if current_distance > 0 and current_distance >= nearest_distance * RETARGET_DISTANCE_RATIO ** 2:
		player = nearest
		_pathfind_cooldown = 0.0


func _another_player_visible(leaving: Node) -> bool:
	if DungeonManager.members.size() > 1:
		for actor in DungeonManager.members:
			if actor != leaving and actor.is_alive() and $FieldViewArea.overlaps_body(actor):
				return true
	return false


func melee_victim() -> CharacterBody2D:
	if DungeonManager.members.size() == 1:
		return player if is_instance_valid(player) and player.is_alive() else null
	if is_instance_valid(player) and player.is_alive() and $HitArea.overlaps_body(player):
		return player
	var nearby: Array = $HitArea.get_overlapping_bodies().filter(
		func(body): return body.is_in_group("player"))
	return DungeonManager.nearest_alive(global_position, nearby)


func _attack_stat(attack: WeaponAttack, stat: String) -> float:
	var shooter := attack.shooter if attack else null
	return StatManager.get_stat(shooter, stat) if is_instance_valid(shooter) else 0.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
var animated_speed := GameState.animated_world_speed
@onready var cooldown_timer: Timer = $CooldownTimer
@onready var blind_timer: Timer = $BlindTimer
@onready var poison_timer: Timer = $PoisonTimer

signal _enemy_die(int)

@onready var effect_icons = $EffectAnchor/EffectIcons
var knockback_velocity: Vector2 = Vector2.ZERO
var _navigation_agent: NavigationAgent2D
var damage_flash_token: int = 0
var hitstun: float = 0.0  # Время в секундах паузы движения (0.3-0.5 сек)
@export var knockback_friction: float = 400.0  # Скорость затухания толчка
@export var hitstun_duration: float = 0.2  # Длительность hitstun


func _ready() -> void:
	blind_timer.wait_time = 0.5
	
	_apply_level_buffs()
	
	base_move_speed = move_speed
	current_hp = base_hp
	cooldown_timer.wait_time = cooldown_time

	sprite.animation_finished.connect(_on_sprite_animation_finished)
	sprite.frame = 0
	sprite.speed_scale = animated_speed
	
	switch_to_nearest_target()

	if use_pathfinding:
		_setup_pathfinding()


func _physics_process(delta: float) -> void:
	if _melee_hit_cooldown_left > 0.0:
		_melee_hit_cooldown_left = maxf(0.0, _melee_hit_cooldown_left - delta)

	if active or not is_instance_valid(player):
		update_target()
	if not active or is_dead:
		return
	if not player:
		return

	if use_pathfinding and _navigation_agent and player:
		_pathfind_cooldown -= delta
		if _pathfind_cooldown <= 0.0:
			_pathfind_cooldown = PATHFIND_UPDATE_INTERVAL
			_refresh_navigation_path()

	var dealing_melee := _deal_melee_damage_to_player()
	#Отталкивание
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)
	if hitstun > 0:
		hitstun -= delta
		move_and_slide()
	else:
		knockback_velocity = Vector2.ZERO  # Останавливаем остатки
	velocity += knockback_velocity  # Добавляем knockback к общему velocity
	if hitstun <= 0:
		if dealing_melee and stop_on_melee_hit:
			velocity = Vector2.ZERO
			move_and_slide()
			return

		if use_base_move_towards_player:
			_base_move_towards_player(delta)
			return

		_custom_physics(delta)


func _base_move_towards_player(_delta: float) -> void:
	if not player:
		velocity = Vector2.ZERO
		return

	var dir := get_direction_to_player()
	if dir == Vector2.ZERO:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	velocity = dir * move_speed
	sprite.flip_h = dir.x < 0
	move_and_slide()


func _setup_pathfinding() -> void:
	if _navigation_agent:
		return
	_navigation_agent = NavigationAgent2D.new()
	_navigation_agent.name = "NavigationAgent2D"
	_navigation_agent.path_desired_distance = path_desired_distance
	_navigation_agent.target_desired_distance = base_move_stop_distance
	_navigation_agent.radius = _navigation_agent_radius()
	_navigation_agent.path_max_distance = 4000.0
	_navigation_agent.avoidance_enabled = false
	add_child(_navigation_agent)
	_navigation_agent.target_position = global_position
	_pathfind_cooldown = 0.0

func _navigation_agent_radius() -> float:
	var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision and collision.shape is RectangleShape2D:
		var rect := collision.shape as RectangleShape2D
		var half := rect.size * 0.5 * Vector2(scale.x, scale.y)
		return half.length() + 4.0
	if collision and collision.shape is CircleShape2D:
		var circle := collision.shape as CircleShape2D
		return circle.radius * maxf(scale.x, scale.y) + 4.0
	return 22.0
## path_lookahead > 0 — направление рывка на эту дистанцию вдоль пути (червь).
## path_lookahead == 0 — следующая точка маршрута (паук и др.).
func get_direction_to_player(path_lookahead: float = 0.0) -> Vector2:
	if not player:
		return Vector2.ZERO

	var to_player := player.global_position - global_position
	if to_player.length() <= base_move_stop_distance:
		return Vector2.ZERO

	if not use_pathfinding or not _navigation_agent:
		return to_player.normalized()

	var path := _get_navigation_path_to_player()
	if path.size() < 2:
		return Vector2.ZERO

	if path_lookahead > 0.0:
		var remaining := path_lookahead
		var cursor := global_position
		for i in range(1, path.size()):
			var segment_end: Vector2 = path[i]
			var segment_vec := segment_end - cursor
			var segment_len := segment_vec.length()
			if segment_len < 0.01:
				cursor = segment_end
				continue
			if remaining <= segment_len:
				var aim := cursor + segment_vec.normalized() * remaining
				var dash_dir := aim - global_position
				return dash_dir.normalized() if dash_dir.length_squared() > 0.01 else Vector2.ZERO
			remaining -= segment_len
			cursor = segment_end
		var final_dir := path[path.size() - 1] - global_position
		return final_dir.normalized() if final_dir.length_squared() > 0.01 else Vector2.ZERO

	var target_index := 1
	for i in range(1, path.size()):
		target_index = i
		if global_position.distance_to(path[i]) > path_desired_distance:
			break

	var dir := path[target_index] - global_position
	return dir.normalized() if dir.length_squared() >= 4.0 else Vector2.ZERO


func _get_navigation_path_to_player() -> PackedVector2Array:
	return _cached_nav_path


func _refresh_navigation_path() -> void:
	_cached_nav_path = PackedVector2Array()
	if not player or not _navigation_agent:
		return

	_navigation_agent.target_position = player.global_position

	var map_rid := _navigation_agent.get_navigation_map()
	if map_rid == RID() or NavigationServer2D.map_get_iteration_id(map_rid) == 0:
		return
	var from := NavigationServer2D.map_get_closest_point(map_rid, global_position)
	if from.distance_squared_to(global_position) > NAV_LOCAL_MAX_DISTANCE_SQ:
		return
	var to := NavigationServer2D.map_get_closest_point(map_rid, player.global_position)
	_cached_nav_path = NavigationServer2D.map_get_path(map_rid, from, to, true)


func _apply_difficulty_offset(hard_value: float, med_offset: float, easy_offset: float) -> float:
	match DungeonManager.difficulty:
		"hard":
			return hard_value
		"med":
			return hard_value + med_offset
		_:
			return hard_value + easy_offset


func _scale_hp(hard_hp: int, med_offset: int, easy_offset: int) -> int:
	return int(
		_apply_difficulty_offset(float(hard_hp), float(med_offset), float(easy_offset))
		* GameState.enemy_hp_multiplier
	)

func _scale_damage(
	hard_dmg: int,
	med_offset: int,
	easy_offset: int ) -> int:
	return int(
		_apply_difficulty_offset(float(hard_dmg), float(med_offset), float(easy_offset))
		* GameState.enemy_dmg_multiplier
	)

func _scale_move_speed(hard_speed: float, med_offset: float, easy_offset: float) -> float:
	return _apply_difficulty_offset(hard_speed, med_offset, easy_offset) \
		* GameState.enemy_ms_multiplier * GameState.time_flow_mult

func _scale_cooldown(hard_cd: float, med_offset: float, easy_offset: float) -> float:
	return _apply_difficulty_offset(hard_cd, med_offset, easy_offset) * GameState.enemy_cooldown_multiplier


## Скейл экспортированного cooldown_time (сложность + GameState.enemy_cooldown_multiplier).
## Вызывать в _apply_level_buffs до вычисления таймингов от cooldown_time.
func _apply_cooldown_buff(med_offset: float = 0.0, easy_offset: float = 0.0) -> void:
	cooldown_time = _scale_cooldown(cooldown_time, med_offset, easy_offset)


func _deal_melee_damage_to_player() -> bool:
	if not player_in_hit_range or not deals_melee_damage or not player:
		return false
	if _melee_hit_cooldown_left > 0.0:
		return false
	var atk := get_attack_damage()
	var victim := melee_victim()
	if not victim:
		return false
	victim.take_damage(atk.x, atk.y, atk.z, self)
	if melee_hit_cooldown > 0.0:
		_melee_hit_cooldown_left = melee_hit_cooldown
	return true


func _apply_level_buffs() -> void: ## apply stats and level buffs
	if GameState.has_level_buf("Deathly"):
		damage *= 2


func get_attack_damage() -> Vector3i:
	return _build_damage_vector(damage)


func get_projectile_damage() -> Vector3i:
	return get_attack_damage()


func _build_damage_vector(dmg: int) -> Vector3i:
	var phy := 0
	var mag := 0
	if GameState.has_level_buf("Toxic"):
		mag = dmg
	else:
		phy = dmg
	return Vector3i(phy, mag, 0)


func _custom_physics(_delta: float) -> void:
	velocity = Vector2.ZERO


func enemy_action() -> void:
	pass


func apply_gravity_slow(duration: float) -> void:
	_gravity_slow_timer = get_tree().create_timer(duration, false, true)


func get_gravity_speed_multiplier() -> float:
	return 0.5 if _gravity_slow_timer != null and _gravity_slow_timer.time_left > 0.0 else 1.0


func apply_slow(mult: float, duration: float, weapon_attack: WeaponAttack = null) -> void:
	slow_token += 1
	var my_token := slow_token
	mult = maxf(0.0, mult - _attack_stat(weapon_attack, "magic") / 4)
	move_speed = base_move_speed * mult

	_add_effect("freeze")
	get_tree().create_timer(duration).timeout.connect(_reset_slow_later.bind(my_token))

func _reset_slow_later(token: int) -> void:
	if token != slow_token:
		return
	move_speed = base_move_speed
	_remove_effect("freeze")


func apply_poison(effect: float, weapon_attack: WeaponAttack = null) -> void:
	# Keep the latest attack per contributor so one player cannot claim another's poison.
	var shooter := weapon_attack.shooter if weapon_attack else null
	var amount := effect * (1.0 + _attack_stat(weapon_attack, "magic"))
	var stack: Dictionary = _poison_by_player.get(shooter, {"amount": 0.0})
	stack.amount += amount
	stack.attack = weapon_attack
	_poison_by_player[shooter] = stack
	poison += amount
	_add_effect("poison")
	if poison_timer.is_stopped():
		poison_timer.start(2)

func _on_poison_timer_timeout() -> void:
	for stack in _poison_by_player.values():
		DamageDealer.apply_damage(self, stack.amount, true, stack.attack)
		if is_dead:
			return
		stack.amount *= 0.5
	poison /= 2
	if poison <= 20:
		poison = 0
		_poison_by_player.clear()
		_remove_effect("poison")
		poison_timer.stop()
		return
	poison_timer.start(2)
	

func apply_fire(
	effect: float,
	duration: float,
	hack_power: int = 0,
	hack_dir: Vector2 = Vector2.RIGHT,
	weapon_attack: WeaponAttack = null
) -> void:
	print('add fire effect: ', effect)
	if 'fire1' not in active_effects and 'fire0' not in active_effects:
		_add_effect('fire0')
	elif 'fire0' in active_effects:
		_remove_effect('fire0')
		_add_effect('fire1')
		_reset_fire_later(effect, duration, hack_power, hack_dir, weapon_attack)


func _reset_fire_later(effect: float, duration: float, hack_power: int, hack_dir: Vector2,
		weapon_attack: WeaponAttack) -> void:
	await get_tree().create_timer(duration).timeout
	if not is_instance_valid(self) or is_dead:
		return
	if weapon_attack == null or not is_instance_valid(weapon_attack.shooter):
		_remove_effect('fire1')
		return
	var fire_damage := effect * (_attack_stat(weapon_attack, 'damage') / 20.0) \
		* (1.0 + _attack_stat(weapon_attack, 'magic')) / 2.0
	DamageDealer.apply_damage(self, fire_damage, true, weapon_attack)
	if hack_power > 0 and fire_damage > 0.0:
		var parent := get_tree().current_scene
		if parent == null:
			parent = get_parent()
		HackCleave.spawn_batch(
			parent,
			self,
			hack_dir.normalized() if hack_dir != Vector2.ZERO else Vector2.RIGHT,
			fire_damage * 0.5,
			hack_power,
			weapon_attack
		)
	_remove_effect('fire1')
	
func apply_knockback(direction: Vector2, force: float, weapon_attack: WeaponAttack = null) -> void:
	knockback_velocity = direction.normalized() * force * (1 + _attack_stat(weapon_attack, 'magic')/4)
	hitstun = hitstun_duration


var _lightning_token: int = 0

func apply_lightning(duration: float = 0.75) -> void:
	_lightning_token += 1
	var my_token := _lightning_token
	_add_effect("lightning")
	await get_tree().create_timer(duration).timeout
	if my_token != _lightning_token:
		return
	_remove_effect("lightning")


var active_effects: Array[StringName] = []
func _add_effect(effect: StringName) -> void:
	if not active_effects.has(effect):
		active_effects.append(effect)
	effect_icons.show_effects(active_effects)

func _remove_effect(effect: StringName) -> void:
	active_effects.erase(effect)
	effect_icons.show_effects(active_effects)




# СИГНАЛЫ
func _on_field_view_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_vision = true
		update_target()
		if use_pathfinding:
			_pathfind_cooldown = 0.0
		if blind_timer.is_stopped() and not active:
			blind_timer.start()

func _on_field_view_area_body_exited(body: Node2D) -> void:
	if _another_player_visible(body):
		return
	if body.is_in_group("player"):
		player_in_vision = false
		active = false  # не видит игрока и спит
		blind_timer.stop()
		cooldown_timer.stop()
		velocity = Vector2.ZERO

func _on_blind_timer_timeout() -> void:
	if player_in_vision:
		active = true
		if use_pathfinding:
			_pathfind_cooldown = 0.0
		cooldown_timer.start()

func _on_cooldown_timer_timeout() -> void:
	enemy_action()

func _on_area_2d_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_hit_range = true

func _on_hit_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_hit_range = false
		for actor in DungeonManager.members:
			if actor != body and actor.is_alive() and $HitArea.overlaps_body(actor):
				player_in_hit_range = true
				break

func hit_from_weapon(amount: float, clear: bool, weapon_attack: WeaponAttack, execute_threshold := 0.0) -> void:
	var was_alive := not is_dead
	var previous_attack := _current_weapon_attack
	_current_weapon_attack = weapon_attack
	hit_with_threshold(amount, clear, execute_threshold)
	_current_weapon_attack = previous_attack
	if was_alive and is_dead:
		weapon_attack.record_kill(get_instance_id())


func hit_from_echo(amount: float, weapon_attack: WeaponAttack, is_clear := false) -> void:
	var previous := _suppress_hit_procs
	_suppress_hit_procs = true
	hit_from_weapon(amount, is_clear, weapon_attack)
	_suppress_hit_procs = previous


func hit_with_threshold(amount: float, clear: bool, threshold: float) -> void:
	var previous := _execute_threshold
	_execute_threshold = threshold
	hit(amount, clear)
	_execute_threshold = previous


func _damage_after_resistance(amount: float) -> float:
	return amount


func _subtract_hit_damage(amount: float) -> void:
	var hp_before := current_hp
	current_hp -= _damage_after_resistance(amount)
	if _execute_threshold > 0.0 and current_hp < hp_before:
		ExecuteLowHpHitModifier.try_execute(self, _execute_threshold)


func hit(amount: float, clear:= false) -> void:
	if is_dead:
		return
	if not clear:
		amount *= effect_protection
	_flash_damage()
	_subtract_hit_damage(amount)
	if current_hp <= 0:
		die()


func _flash_damage() -> void:
	damage_flash_token += 1
	var my_token := damage_flash_token
	sprite.modulate.a = 0.75
	await get_tree().create_timer(0.1).timeout
	if my_token != damage_flash_token or not is_instance_valid(self):
		return
	sprite.modulate.a = 1.0

func die() -> void:
	if is_dead:
		return
	is_dead = true
	_killer = _current_weapon_attack.shooter if _current_weapon_attack else player
	preload("res://game/objects/Equipment/boots/rime_boots.gd").on_kill(_killer, self)
	active = false
	player_in_vision = false
	velocity = Vector2.ZERO

	_try_iron_maiden_explosion()

	$CollisionShape2D.call_deferred("set_disabled", true)
	$HitArea/CollisionShape2D.call_deferred("set_disabled", true)
	$FieldViewArea.hide()
	$HitArea.hide()
	cooldown_timer.stop()
	blind_timer.stop()
	poison_timer.stop()
	_play_death_animation()
	_enemy_die.emit(1)


func _play_death_animation() -> void:
	sprite.play("die")


func _try_iron_maiden_explosion() -> void:
	if _suppress_hit_procs or GameState.iron_maiden_chance <= 0.0:
		return
	if randf() >= GameState.iron_maiden_chance:
		return
	var explosion: CombatExplosion = IRON_MAIDEN_EXPLOSION.instantiate()
	explosion.global_position = global_position
	explosion.setup(IRON_MAIDEN_RADIUS, float(base_hp) * IRON_MAIDEN_DAMAGE_RATIO)
	explosion.weapon_attack = _current_weapon_attack
	get_tree().current_scene.call_deferred("add_child", explosion)

func _on_sprite_animation_finished() -> void:
	if sprite.animation == "die":
		_finish_death()


func _finish_death() -> void:
	_try_spawn_death_loot()
	queue_free()
	StatsManager.add_statistic_progress("kills", 1)


func _try_spawn_death_loot() -> void:
	if not drop_coin_on_death:
		return

	if GameState.has_level_buf("Barren"):
		return

	if GameState.has_level_buf("Explosive"):
		spawn_skull()
		return

	if GameState.has_level_buf("Midas"):
		spawn_coin()
		return

	var coin_chance := 0.0
	if is_instance_valid(_killer):
		coin_chance = StatManager.get_stat(_killer, "luck") / 1.6
		coin_chance += preload("res://game/objects/Equipment/Chest/find_more_gold.gd").extra_chance(_killer)
	if coin_chance >= 1.0 or randf() < coin_chance:
		spawn_coin()

	if GameState.has_level_buf("Bountiful") and randf() < 0.2:
		spawn_coin(global_position + Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 24.0)))

	if GameState.extra_enemy_coin_chance > 0.0 and randf() < GameState.extra_enemy_coin_chance:
		spawn_coin(global_position + Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 24.0)))


func spawn_coin(at_pos: Vector2 = Vector2.INF, toss_offset := Vector2.ZERO) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var coin := coin_scene.instantiate()
	var origin := global_position if at_pos == Vector2.INF else at_pos
	coin.position = parent.to_local(origin) if parent is Node2D else origin
	coin.toss_offset = toss_offset
	parent.call_deferred("add_child", coin)


func spawn_skull() -> void:
	var skull := preload("res://game/objects/obstacles/skull.tscn").instantiate()
	skull.global_position = global_position
	get_tree().current_scene.call_deferred("add_child", skull)
