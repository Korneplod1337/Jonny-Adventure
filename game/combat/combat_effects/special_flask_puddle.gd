extends Area2D
class_name SpecialFlaskPuddle

const BASE_COLLISION_RADIUS := 15.0
const PUDDLE_DAMAGE_MULT := 0.5
const CRIT_WORLD_OFFSET := Vector2(0, -60)

@export var lifetime: float = 2.0
@export var tick_interval: float = 1
@export var radius: float = 40.0

var enchantment: EnchantmentResource
var extra_enchantment: EnchantmentResource
var hack: int = 0
var aoe_radius: float = 0.0
var _weapon_attack: WeaponAttack
var _heal_charge: StealLifeAbility.HealCharge
var _player: Node = null
var _active: bool = false
var _crit_sprite: int = -1
var _echo_damage := -1.0
var _crystal_fade_out: Tween
var _flask_launch: Dictionary

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _damage_timer: Timer = $Timer
@onready var _crit: AnimatedSprite2D = $Crit


static func get_player_level_sum(p: Node) -> float:
	if p == null:
		return 8.0
	return (
		StatManager.get_level(p, &"hit_points_level")
		+ StatManager.get_level(p, &"move_speed_level")
		+ StatManager.get_level(p, &"luck_level")
		+ StatManager.get_level(p, &"magic_level")
		+ StatManager.get_level(p, &"damage_level")
		+ StatManager.get_level(p, &"spread_level")
		+ StatManager.get_level(p, &"fire_rate_level")
		+ StatManager.get_level(p, &"range_level")
	)


static func scale_from_player(p: Node) -> Dictionary:
	var sum := get_player_level_sum(p)
	var t := clampf((sum - 8.0) / 72.0, 0.0, 1.0)
	return {
		"lifetime": lerpf(4.0, 2.0, t),
		"radius": lerpf(60.0, 180.0, t),
		"tick_interval": lerpf(2, 0.5, t),
	}
# 0.5 * 2 / 1 = 1 x60r 
# 0.5 * 4 / 0.5 = 4 x180r

# 0.5 * 4 / 2 = 1 x60r
# 0.5 * 2 / 0.5 = 2 x180r

func setup_from_shot(shot: BaseShot, at_position: Vector2) -> void:
	global_position = at_position
	_player = shot._get_player()
	_weapon_attack = shot.weapon_attack
	enchantment = shot.enchantment
	extra_enchantment = shot.extra_enchantment
	hack = shot.hack
	aoe_radius = shot.aoe_radius
	_heal_charge = shot.steal_life_charge
	var scaled := scale_from_player(_player)
	lifetime = scaled.lifetime
	# Если снаряд уменьшен (scale) — лужа тоже.
	var shot_sc := maxf(absf(shot.scale.x), absf(shot.scale.y))
	if shot_sc <= 0.0:
		shot_sc = 1.0
	radius = scaled.radius * shot_sc
	if shot.echo_damage >= 0.0:
		_echo_damage = shot.echo_damage * PUDDLE_DAMAGE_MULT / shot.self_damage_multiplier
	else:
		radius += shot._get_opening_area_bonus()
		_flask_launch = ShotFactory.echo_snapshot(shot, at_position, Vector2.RIGHT, 0.0)
	tick_interval = scaled.tick_interval


func _ready() -> void:
	if _echo_damage >= 0.0:
		modulate.a = 0.0
		ShotFactory.fade_crystal(self, ShotFactory.CRYSTAL_OPACITY)
	monitoring = false
	var scale_factor := radius / BASE_COLLISION_RADIUS
	scale = Vector2.ONE * scale_factor
	_sprite.speed_scale = GameState.animated_world_speed
	_sprite.play("spawn")
	_damage_timer.wait_time = maxf(tick_interval, 0.05)
	_damage_timer.one_shot = false
	if _crit:
		_crit.visible = false
		_crit.top_level = true


func _on_body_entered(body: Node2D) -> void:
	if _active and _can_damage(body):
		_damage_body(body)


func _on_area_entered(area: Area2D) -> void:
	var trap := area.get_parent() as Mantrap
	if _active and trap != null and not trap.is_dead:
		_damage_body(trap)


func _on_damage_timer_timeout() -> void:
	_tick_damage()


func _tick_damage() -> void:
	if not _active:
		return
	for body in get_overlapping_bodies():
		if _can_damage(body):
			_damage_body(body)
	for area in get_overlapping_areas():
		_on_area_entered(area)


func _damage_body(body: Node) -> void:
	if _echo_damage >= 0.0:
		DamageDealer.deal_echo_damage(body, _echo_damage, _weapon_attack)
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if _player == null:
		return

	var amount := _roll_player_damage(body)
	if amount <= 0.0:
		return

	var info := DamageInfo.new()
	info.damage = amount
	info.source = _player
	info.weapon_attack = _weapon_attack
	info.hit_position = global_position
	info.enchantment = enchantment
	info.extra_enchantment = extra_enchantment
	info.hack = hack
	info.aoe_radius = aoe_radius
	var to_target := Vector2.RIGHT
	if body is Node2D:
		to_target = ((body as Node2D).global_position - global_position)
		if to_target.length_squared() < 0.0001:
			to_target = Vector2.RIGHT
		else:
			to_target = to_target.normalized()
	info.direction = to_target
	info.hack_direction = to_target

	DamageDealer.deal_damage(self, body, info)
	if _heal_charge != null:
		_heal_charge.heal_on_hit(_player)
		_heal_charge = null
	_show_crit_effect()
	_spawn_hack(body, amount)


func get_hit_echo_launch(origin: Vector2, dir: Vector2, amount: float) -> Dictionary:
	var launch := _flask_launch.duplicate()
	launch.origin = origin
	launch.direction = dir
	launch.damage = amount * 0.5
	return launch


func _roll_player_damage(target: Node = null) -> float:
	_crit_sprite = -1
	var base := StatManager.get_stat(_player, "damage") * PUDDLE_DAMAGE_MULT
	if _weapon_attack != null:
		base *= _weapon_attack.damage_multiplier
	if enchantment and enchantment.has_method("get_damage_low"):
		base *= enchantment.get_damage_low()
	if extra_enchantment and extra_enchantment.has_method("get_damage_low"):
		base *= extra_enchantment.get_damage_low()

	var chance := 0.1
	chance += StatManager.get_stat(_player, "luck") / 2.0
	chance += _player.crit_chance_bonus

	var spread_val := StatManager.get_stat(_player, "spread")
	var crit_bonus := 50.0 / (spread_val + 40.0)
	var total_crit := 1.0
	while true:
		if randf() < chance:
			_crit_sprite += 1
			total_crit += crit_bonus
			chance -= 0.2
			if _crit_sprite == 4:
				StatsManager.add_statistic_progress("Mega_crit", 1)
				SoundManager.play_megacrit()
				break
		else:
			break
	if target != null:
		var forced := DamageDealer.try_assassination_first_hit(target)
		for _i in forced:
			if _crit_sprite >= 4:
				break
			_crit_sprite += 1
			total_crit += crit_bonus
			if _crit_sprite == 4:
				StatsManager.add_statistic_progress("Mega_crit", 1)
				SoundManager.play_megacrit()
				break
	return base * total_crit


func _show_crit_effect() -> void:
	if _crit_sprite < 0 or _crit == null:
		return
	_crit.global_position = global_position + CRIT_WORLD_OFFSET
	_crit.global_rotation = 0.0
	_crit.scale = Vector2(2, 2)
	_crit.frame = _crit_sprite
	_crit.show()


func _spawn_hack(target: Node, dealt_damage: float) -> void:
	if hack <= 0 or dealt_damage <= 0.0:
		return
	if not target is Node2D or not is_instance_valid(target):
		return
	var parent := get_tree().current_scene
	if parent == null:
		parent = get_parent()
	var dir := ((target as Node2D).global_position - global_position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	HackCleave.spawn_batch(parent, target as Node2D, dir, dealt_damage * 0.5, hack, _weapon_attack)


func _can_damage(body: Node) -> bool:
	return body != null and body.has_method("hit") and not body.is_in_group("player")


func _activate() -> void:
	_active = true
	monitoring = true
	_sprite.play("default")
	_damage_timer.start()
	get_tree().create_timer(lifetime).timeout.connect(_start_end)
	call_deferred("_tick_damage")


func _start_end() -> void:
	if not _active:
		return
	_active = false
	_damage_timer.stop()
	set_deferred("monitoring", false)
	if _echo_damage >= 0.0:
		_crystal_fade_out = ShotFactory.fade_crystal(self, 0.0)
	_sprite.play("end")


func _on_animation_finished() -> void:
	match _sprite.animation:
		&"spawn":
			_activate()
		&"end":
			if _crystal_fade_out != null and _crystal_fade_out.is_running():
				_crystal_fade_out.finished.connect(queue_free)
			else:
				queue_free()
