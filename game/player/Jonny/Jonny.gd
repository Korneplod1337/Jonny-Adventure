extends CharacterBody2D
class_name Jonny

var ST = StatManager
var player_name = 'Jonny'

@onready var interactcomp = $InteractingComponents/InteractRange/CollisionShape2D
@onready var head_sprite: AnimatedSprite2D = $Head
@onready var chest_sprite: AnimatedSprite2D = $Chest
@onready var boots_sprite: AnimatedSprite2D = $Boots
@onready var body_parts := [
	$AnimatedSprite2D,
	$Chest,
	$Boots ]
@onready var head_parts := [
	$AnimatedShot,
	$Head]

@onready var hp_list := {
	"red": max(0, StatManager.get_stat(self, 'hp')),
	"green": 0, # magic shield
	"blue": 0,  # clear shield
	"black": 2, # shield
	}

var base_max_hp: 			int  = 3    #6
var base_move_speed:			float = 250.0 #380 при ср
var base_luck: 				float = 0.2
var base_magic: 				float = 0.0
var base_damage: 			float = 25.0
var base_spread: 			float = 14.0
var base_range: 				float = 150.0
var base_fire_rate: 			float = 0.4
## Монеты в начале забега (после GameState.obnulenie)
var start_coins: 			int = 0

const ENEMY_COLLISION_BITS := 4 | 64
const BASE_IMMUNE_TIME := 0.3

var hp_bonus: 				int = 0
var speed_bonus: 			int = 0
var luck_bonus: 				int = 0
var magic_bonus: 			int = 0
var damage_bonus: 			int = 0
var accuracy_bonus: 			int = 0
var range_bonus: 			int = 0
var fire_rate_bonus:			int = 0

var crit_chance_bonus: 		float = 0.0
var immune_time_bonus: 		float = 0.0
## -1 = без капа; иначе макс. суммарный урон за один удар (Magic Seal)
var incoming_damage_cap: 	int = -1
## Sacrosanct: доля бонуса к base_damage при HP > 75% (0.2 = +20%)
var sacrosanct_power: 		float = 0.0
## Accelerator: доп. урон = power * (move_speed / 100)
var accelerator_power: 		float = 0.0
## Crown: +N к base_damage за каждый подобранный предмет
var crown_damage_per_item: 	float = 0.0
var pass_through_enemies: 	bool = false
var _revive_pass_through: 	bool = false
var _base_collision_mask: 	int = 0
var ez_retaliation_count: 	int = 0
var force_shield_max: 		int = 0
var force_shield_charges: 	int = 0
## База 1; миникарта в HUD при minimap > 1 (StarMap даёт +1)
var minimap: 				int = 1
var revival_count: 			int = 0
## Очередь возрождений: {pass_through: bool, immune_time: float}
var _revival_charges: Array = []
## Undead и др.: множитель итогового max HP (стакается умножением).
var max_hp_mult: 			float = 1.0
## Necronomicon: стаки; красные ≤ max_hp / 2^stacks (для max_hp<=0 — no-op).
var necronomicon_stacks: 	int = 0
var penetration_bonus: 		int = 0
var hack_bonus: 				int = 0
var ricochet_bonus: 			int = 0
## Siege Hammer: добавка к base_crit_bonus снаряда
var siege_hammer_power: 		float = 0.0
## Critical Flower: множитель силы крита от crit chance
var critical_flower_power: 	float = 0.0
## Math Circle: угол синус-поворота в радианах (стакается); range_mult только для дальнобойных
var math_circle_amplitude: 	float = 0.0
var math_circle_range_mult: 	float = 1.0
## Star Fruit: сколько раз применить сплит (×5 лучей, ×0.5 урон за стак)
var star_fruit_stacks: 		int = 0
## Ball Lightning: +0.10 к шансу первого прока Lightning за стак
var ball_lightning_proc_bonus: float = 0.0
## Saw Mask: кат-сцена / без головы / блок Head до конца забега
var saw_mask_active: 		bool = false
var attack_locked: 			bool = false

const SAW_MASK_SHOT_SCALE := 1.5
const SAW_MASK_EXTRA_CHANCE := 0.33
const SAW_MASK_EXTRA_DMG_DIV := 4.0
const SAW_MASK_EXTRA_SIZE_DIV := 3.0
const SAW_MASK_EXTRA_RANGE_DIV := 2.0
const SAW_MASK_EXTRA_SPREAD_DEG := 18.0

## Режим бога: все статы на максимум (10), бонусы = 15
@export var god_mode: bool = false

@export_range(1.0, 10.0, 1.0) var hit_points_level: 	float = 2.0
@export_range(1.0, 10.0, 1.0) var move_speed_level: 	float = 1.0
@export_range(1.0, 10.0, 1.0) var luck_level: 		float = 1.0
@export_range(1.0, 10.0, 1.0) var magic_level: 		float = 1.0
@export_range(1.0, 10.0, 1.0) var damage_level: 		float = 1.0
@export_range(1.0, 10.0, 1.0) var spread_level: 		float = 1.0
@export_range(1.0, 10.0, 1.0) var range_level: 		float = 1.0
@export_range(1.0, 10.0, 1.0) var fire_rate_level: 	float = 3.0

@onready var max_hp: 		= int(ST.get_stat(self, "hp"))
@onready var move_speed: float	= ST.get_stat(self, "move_speed")
@onready var luck: float			= ST.get_stat(self, "luck")
@onready var magic: float		= ST.get_stat(self, "magic")
@onready var damage: float		= ST.get_stat(self, "damage")
@onready var spread: float		= ST.get_stat(self, "spread")
@onready var atk_range: float	= ST.get_stat(self, "range")
@onready var fire_rate:float		= ST.get_stat(self, "fire_rate")

var extra_fire_rate: float = 1.0
var EquipFireRateBoost: float = 1.0
var EquipMoveSpeedFlat: float = 0.0
## Множитель скорости от эквипа (White Boots и т.п.)
var EquipMoveSpeedMult: float = 1.0
## Шанс полностью избежать урона (0..1+)
var dodge_chance: float = 0.0
var boomerang_bonus: int = 0

var head_id: String
var chest_id: String
var boots_id: String
var ability_id: String = ""
var current_ability: BaseAbility = null
var is_dashing: bool = false
var _ability_shield_active: bool = false
## When true, the next steal-life marked shot that hits an enemy heals once.
var steal_life_heal_ready: bool = false
@export var start_weapon := true
@export var start_ability := true
const START_WEAPON_EQUIP := preload("uid://bwiytmmsxjtk5")
const START_ABILITY_EQUIP := preload("res://game/objects/Equipment/Ability/equip/Dash_equip.tscn")
const PROJECTILE_COLLISION_BIT := 2

signal stats_changed(move_speed_level, luck_level, damage_level, spread_level,\
 range_level, hit_points_level, fire_rate_level, magic_level)
signal bonuses_changed(hp_bonus, speed_bonus, luck_bonus, magic_bonus,\
 damage_bonus, accuracy_bonus, range_bonus, fire_rate_bonus)
signal hp_visual_changed(hp_array: Array)

var input_vector = Vector2(0, 0)
var now_move_direction := Vector2.ZERO
var last_move_dir := 1

var animated_speed := 1.0

func _init() -> void:
	start_coins = 3


func _enter_tree() -> void:
	# До @onready-статов, чтобы get_stat сразу видел макс. уровни/бонусы
	if god_mode:
		_apply_god_mode()

func _apply_god_mode() -> void:
	hit_points_level = 10.0
	move_speed_level = 10.0
	luck_level = 10.0
	magic_level = 10.0
	damage_level = 10.0
	spread_level = 10.0
	range_level = 10.0
	fire_rate_level = 10.0
	hp_bonus = 20
	speed_bonus = 20
	luck_bonus = 20
	magic_bonus = 20
	damage_bonus = 20
	accuracy_bonus = 20
	range_bonus = 20
	fire_rate_bonus = 20

func _ready() -> void:
	_base_collision_mask = collision_mask
	_apply_selected_skin()
	$AnimatedSprite2D.play()
	_emit_stats_changed()	 # Вызвать это когда меняем стат
	update_equipment_visuals()
	if not StatsManager.stat_changed.is_connected(_on_stat_changed):
		StatsManager.stat_changed.connect(_on_stat_changed)
	if start_coins > 0:
		GameState.add_coins(start_coins)
	if start_weapon:
		call_deferred("_equip_start_weapon")
	if start_ability:
		call_deferred("_equip_start_ability")


func _apply_selected_skin() -> void:
	var skin: CharacterSkin = DungeonManager.selected_skin
	if skin == null:
		return
	apply_character_skin(skin)


func apply_character_skin(skin: CharacterSkin) -> void:
	if skin == null:
		return
	var body := skin.get_body_frames()
	var shot := skin.get_shot_frames()
	var body_sprite: AnimatedSprite2D = $AnimatedSprite2D
	var shot_sprite: AnimatedSprite2D = $AnimatedShot
	if body != null and body.get_animation_names().size() > 0:
		var anim := body_sprite.animation
		var frame := body_sprite.frame
		var playing := body_sprite.is_playing()
		body_sprite.sprite_frames = body.duplicate(true)
		if body_sprite.sprite_frames.has_animation(anim):
			body_sprite.animation = anim
			body_sprite.frame = mini(frame, maxi(body_sprite.sprite_frames.get_frame_count(anim) - 1, 0))
		elif body_sprite.sprite_frames.get_animation_names().size() > 0:
			body_sprite.animation = body_sprite.sprite_frames.get_animation_names()[0]
		if playing:
			body_sprite.play()
	if shot != null and shot.get_animation_names().size() > 0:
		var shot_anim := shot_sprite.animation
		shot_sprite.sprite_frames = shot.duplicate(true)
		if shot_sprite.sprite_frames.has_animation(shot_anim):
			shot_sprite.animation = shot_anim
		elif shot_sprite.sprite_frames.get_animation_names().size() > 0:
			shot_sprite.animation = shot_sprite.sprite_frames.get_animation_names()[0]

func _equip_start_weapon() -> void:
	var equip: BaseShot_equip = START_WEAPON_EQUIP.instantiate()
	equip.apply_equip(self)

func _get_start_ability_scene() -> PackedScene:
	return START_ABILITY_EQUIP


func _equip_start_ability() -> void:
	var equip: BaseAbility_equip = _get_start_ability_scene().instantiate()
	equip.apply_equip(self)
	equip.queue_free()

func _try_use_ability() -> void:
	if current_ability == null:
		return
	current_ability.try_activate()

func _input(_event: InputEvent) -> void:
	if victory_controls:
		return
	if Input.is_action_just_pressed("Ability"):
		_try_use_ability()
	#if Input.is_action_just_pressed("button_K"):
		#take_damage(1)
	#if Input.is_action_just_pressed("button_L"):
		#heal(1)
	#if Input.is_action_just_pressed("o"):
	#	ItemManager.spawn("treasure", [0,1,4], self.global_position)
	#if Input.is_action_just_pressed("i"):
	#	ItemManager.spawn("treasure", [4], self.global_position)


@export var on_ice: bool = true
var movement_locked: bool = false
## Только WASD; стрельба/абилки остаются (WeakSkull boss mind-control).
var walk_input_locked: bool = false
## Победа: только движение и стрельба (абилка/взаимодействие выключены).
var victory_controls: bool = false

func set_movement_locked(locked: bool) -> void:
	movement_locked = locked
	if locked:
		velocity = Vector2.ZERO

func set_walk_input_locked(locked: bool) -> void:
	walk_input_locked = locked
	if locked:
		velocity = Vector2.ZERO

func set_victory_controls(enabled: bool) -> void:
	victory_controls = enabled
	var ic := get_node_or_null("InteractingComponents")
	if ic:
		ic.can_interact = not enabled
		if enabled and ic.interact_label:
			ic.interact_label.hide()

func _process(delta: float) -> void: 
	total_time_alive += delta
	total_distance_travelled += now_move_direction.length() * delta
	#ходьба
	'''
	velocity = Vector2(Input.get_axis('move_left', 'move_right'),
		Input.get_axis('move_up', 'move_down')).normalized() * move_speed
	'''
	
	var ability_moved := false
	if current_ability:
		ability_moved = current_ability.process_movement(delta)

	if not ability_moved:
		var dir := Vector2(
			Input.get_axis("move_left", "move_right"),
			Input.get_axis("move_up", "move_down")
		).normalized()
		if movement_locked or walk_input_locked:
			dir = Vector2.ZERO

		var target := dir * move_speed
		
		if on_ice:
			velocity = velocity.move_toward(target, delta * move_speed)
			if dir == Vector2.ZERO:
				velocity = velocity.move_toward(Vector2.ZERO, delta * move_speed)
		else:
			velocity = target

	move_and_slide()
	now_move_direction = get_real_velocity()
	_update_walking_sfx()
	
# =========================
# BODY ANIMATION
	if velocity.length() < 1:
		if last_move_dir > 0:
			flip_body(velocity.x < 0)
			play_body("afk_default")
		else:
			flip_body(velocity.x < 0)
			play_body("afk_up")
	else:
		if abs(velocity.x) < abs(velocity.y):
			if velocity.y < 0:
				play_body("walk_up")
			else:
				play_body("walk_down")
			last_move_dir = velocity.y
		else:
			play_body("walk_h")
			flip_body(velocity.x < 0)
# =========================
# HEAD ANIMATION
	shot_direction = Input.get_vector(
		"fire_left",
		"fire_right",
		"fire_up",
		"fire_down"
	)
	shooting = shot_direction != Vector2.ZERO
	# Если стреляем — смотрим туда
	if shooting:
		if abs(shot_direction.x) > abs(shot_direction.y):
			if shot_direction.x < 0:
				play_head("left")
			else:
				play_head("right")
		else:
			if shot_direction.y < 0:
				play_head("up")
			else:
				play_head("down")
	# Если НЕ стреляем — смотрим по движению
	else:
		if velocity.length() < 1:
			if last_move_dir > 0:
				play_head("down")
			else:
				play_head("up")
		else:
			if abs(velocity.x) >= abs(velocity.y):
				if velocity.x < 0:
					play_head("left")
				else:
					play_head("right")
			else:
				if velocity.y < 0:
					play_head("up")
				else:
					play_head("down")
	
	# Анимации стрельбы
	shot_direction = Input.get_vector("fire_left", "fire_right", "fire_up", "fire_down")
	shooting = shot_direction != Vector2.ZERO
	if shooting:
		var anim_dir = "left" if shot_direction.x < 0 else "right" if shot_direction.x > 0\
		 else "up" if shot_direction.y < 0 else "down"
		play_head(anim_dir)
	
	if _process_attacks(delta):
		animated_speed = GameState.animated_world_speed
		$AnimatedSprite2D.speed_scale = animated_speed
		$Chest.speed_scale = animated_speed
		$Boots.speed_scale = animated_speed

func play_body(anim: String):
	for p in body_parts:
		p.play(anim)
func flip_body(state: bool):
	for p in body_parts:
		p.flip_h = state
func play_head(anim: String):
	for p in head_parts:
		p.play(anim)

func update_equipment_visuals():
	for p in body_parts:
		p.frame = 0
	# HEAD
	if saw_mask_active:
		# После кат-сцены: Head (шлем) и AnimatedShot (голова) скрыты
		head_sprite.visible = false
		$AnimatedShot.visible = false
	elif head_id != "":
		head_sprite.sprite_frames = EquipManager.equip_visuals[head_id]
		head_sprite.visible = true
	else:
		head_sprite.visible = false
	# CHEST
	if chest_id != "":
		chest_sprite.sprite_frames = EquipManager.equip_visuals[chest_id]
		chest_sprite.visible = true
	else:
		chest_sprite.visible = false
	# BOOTS
	if boots_id != "":
		boots_sprite.sprite_frames = EquipManager.equip_visuals[boots_id]
		boots_sprite.visible = true
	else:
		boots_sprite.visible = false


func apply_saw_mask_behead_visuals() -> void:
	saw_mask_active = true
	GameState.SawMask = true
	head_sprite.visible = false
	$AnimatedShot.visible = false



# ЗДОРОВЬЕ
const LOW_HP_FULL_HEART := 2 # целое сердце (две половинки)
const LOW_HP_HALF_HEART := 1 # полсердца

func take_damage(phy_damage: int = 0,
				mag_damage: int = 0, clr_damage: int = 0, attacker: Node = null) -> void:
	#return
	if invulnerable or is_dashing:
		return

	var incoming_check := phy_damage + mag_damage + clr_damage
	if incoming_check > 0 and dodge_chance > 0.0 and randf() < clampf(dodge_chance, 0.0, 1.0):
		_start_invulnerability()
		return
	
	if incoming_damage_cap >= 0:
		var capped := _cap_incoming_damage(phy_damage, mag_damage, clr_damage, incoming_damage_cap)
		phy_damage = capped[0]
		mag_damage = capped[1]
		clr_damage = capped[2]
	
	var incoming := phy_damage + mag_damage + clr_damage
	if incoming <= 0 and attacker == null:
		return
	
	if attacker:
		_retaliate_ez(attacker)
	
	if incoming <= 0:
		return
	
	if force_shield_charges > 0:
		force_shield_charges -= 1
		SoundManager.play_hit()
		_start_invulnerability()
		return
	
	SoundManager.play_hit()
	
	if phy_damage:
		var remaining := phy_damage
		for d in ["black", "blue"]:
			if remaining <= 0:
				break
			var used :int = min(remaining, hp_list[d])
			hp_list[d] -= used
			remaining -= used
		
		for t in ["green", "red"]:
			if remaining <= 0:
				break
			var used :int = min(remaining, hp_list[t])
			hp_list[t] -= used
			remaining -= used
		if hp_list["red"] + hp_list["green"] + hp_list["blue"] + hp_list["black"] <= 0: 
			print('die')
			die()
			return
	if mag_damage:
		var remaining := mag_damage
		for t in ["green", "red"]:
			if remaining <= 0:
				break
			var used :int = min(remaining, hp_list[t])
			hp_list[t] -= used
			remaining -= used
		if hp_list["red"] + hp_list["green"] <= 0: 
			print('die')
			die()
			return
	if clr_damage:
		var remaining := clr_damage
		for d in ["blue"]:
			if remaining <= 0:
				break
			var used: int = min(remaining, hp_list[d])
			hp_list[d] -= used
			remaining -= used
		for t in ["red"]:
			if remaining <= 0:
				break
			var used :int = min(remaining, hp_list[t])
			hp_list[t] -= used
			remaining -= used
		if hp_list["red"] <= 0: 
			print('die')
			die()
			return
	

	_update_heartbeat_sfx()
	_start_invulnerability()

func _start_invulnerability() -> void:
	invulnerable = true
	imuneTimer.wait_time = BASE_IMMUNE_TIME + immune_time_bonus
	imuneTimer.start()
	_set_invuln_visual(true)
	_emit_hp_visual_changed()


func begin_ability_shield(_duration: float) -> void:
	_ability_shield_active = true
	invulnerable = true
	_set_invuln_visual(true)


func end_ability_shield() -> void:
	if not _ability_shield_active:
		return
	_ability_shield_active = false
	if imuneTimer.time_left > 0.0:
		invulnerable = true
		_set_invuln_visual(true)
		return
	invulnerable = false
	_set_invuln_visual(false)

func _cap_incoming_damage(phy: int, mag: int, clr: int, cap: int) -> Array[int]:
	var total := phy + mag + clr
	if total <= cap:
		return [phy, mag, clr]
	var remaining := cap
	var new_phy := mini(phy, remaining)
	remaining -= new_phy
	var new_mag := mini(mag, remaining)
	remaining -= new_mag
	var new_clr := mini(clr, remaining)
	return [new_phy, new_mag, new_clr]

func _retaliate_ez(attacker: Node) -> void:
	if ez_retaliation_count <= 0:
		return
	var target: Node = attacker
	if not target.has_method("hit"):
		var owner = target.get("owner_enemy")
		if owner is Node:
			target = owner
	if not target.has_method("hit"):
		return
	for _i in ez_retaliation_count:
		var info := DamageInfo.new()
		info.damage = damage
		info.source = self
		info.hit_position = global_position
		if target is Node2D:
			info.direction = (target.global_position - global_position).normalized()
		DamageDealer.deal_damage(self, target, info)

func recharge_force_shield() -> void:
	for i in range(force_shield_max):
		if randi()%2 <1:
			force_shield_charges +=1


func heal(red: int = 0, green: int = 0, blue: int = 0, black: int = 0) -> void:
	var before := _total_hp_units()
	hp_list["blue"] += blue
	hp_list["black"] += black
	
	if red != 0:
		_add_live_hp("red", red)
	if green != 0:
		_add_live_hp("green", green)
	
	if _total_hp_units() > before:
		SoundManager.play_heal()
	_update_heartbeat_sfx()
	_emit_hp_visual_changed()

func _add_live_hp(typ: String, amount: int) -> void:
	var live_total : int = hp_list["red"] + hp_list["green"]
	var free_slots : int = max_hp - live_total
	if free_slots <= 0:
		return
	var add :int = min(amount, free_slots)
	if typ == "red" and necronomicon_stacks > 0 and max_hp > 0:
		var red_cap: int = _necronomicon_red_cap()
		add = mini(add, maxi(0, red_cap - hp_list["red"]))
		if add <= 0:
			return
	hp_list[typ] += add


func _necronomicon_red_cap() -> int:
	if necronomicon_stacks <= 0 or max_hp <= 0:
		return max_hp
	return max_hp >> mini(necronomicon_stacks, 30)


func clamp_necronomicon_red() -> void:
	if necronomicon_stacks <= 0 or max_hp <= 0:
		return
	var red_cap: int = _necronomicon_red_cap()
	if hp_list["red"] > red_cap:
		hp_list["red"] = red_cap


func trim_live_hp_to_max() -> void:
	if max_hp <= 0:
		return
	var live: int = hp_list["red"] + hp_list["green"]
	while live > max_hp:
		if hp_list["green"] > 0:
			hp_list["green"] -= 1
		elif hp_list["red"] > 0:
			hp_list["red"] -= 1
		else:
			break
		live -= 1
	clamp_necronomicon_red()

func die() -> void:
	SoundManager.stop_all_sfx()
	if try_revive():
		return
	# SoundManager.play_death()
	var hud := get_tree().get_first_node_in_group("HUD")
	if hud:
		hud.show_death_menu(total_time_alive, total_distance_travelled, total_kills)
	get_tree().paused = true
	AchievementManager.unlock_achievement('First time')


func add_revival(pass_through: bool = false, immune_time: float = 2.0, hp_bonus_cost: int = 0) -> void:
	_revival_charges.append({
		"pass_through": pass_through,
		"immune_time": immune_time,
		"hp_bonus_cost": hp_bonus_cost,
	})
	revival_count = _revival_charges.size()


func consume_revival_charge() -> bool:
	if _revival_charges.is_empty():
		revival_count = 0
		return false
	_revival_charges.pop_back()
	revival_count = _revival_charges.size()
	return true


func try_revive() -> bool:
	if _revival_charges.is_empty():
		revival_count = 0
		return false
	var charge: Dictionary = _revival_charges.pop_front()
	revival_count = _revival_charges.size()

	hp_bonus -= int(charge.get("hp_bonus_cost", 0))
	max_hp = int(StatManager.get_stat(self, "hp"))
	hp_list["red"] = mini(1, maxi(max_hp, 0))
	hp_list["green"] = 0
	hp_list["blue"] = 0
	hp_list["black"] = 0

	if revival_count <= 0 and chest_id == "Lion_Shield":
		_break_lion_shield()

	SoundManager.play_revive()
	SoundManager.duck_music_for_revive()

	attack_locked = true
	get_tree().create_timer(1.0).timeout.connect(_on_revive_attack_unlock)

	var immune_time: float = float(charge.get("immune_time", 2.0))
	invulnerable = true
	imuneTimer.wait_time = immune_time
	imuneTimer.start()
	_set_invuln_visual(true)

	_revive_pass_through = bool(charge.get("pass_through", false))
	_update_enemy_collision()
	_update_heartbeat_sfx()
	_emit_stats_changed()
	return true


func _break_lion_shield() -> void:
	chest_id = ""
	update_equipment_visuals()
	var hud := get_tree().get_first_node_in_group("HUD")
	if hud and hud.ChestSlot:
		hud.ChestSlot.set_icon(null)
		hud.ChestSlot.set_tooltip("")
	SoundManager.play_breaking()


func _on_revive_attack_unlock() -> void:
	attack_locked = false


func _set_invuln_visual(active: bool) -> void:
	var a := 0.4 if active else 1.0
	for p in body_parts:
		p.modulate.a = a
	for p in head_parts:
		p.modulate.a = a


func _total_hp_units() -> int:
	return hp_list["red"] + hp_list["green"] + hp_list["blue"] + hp_list["black"]


func _live_hp_units() -> int:
	return hp_list["red"] + hp_list["green"]


func _update_heartbeat_sfx() -> void:
	var live := _live_hp_units()
	var threshold := LOW_HP_HALF_HEART if max_hp <= 4 else LOW_HP_FULL_HEART
	if live > 0 and live <= threshold:
		SoundManager.start_heartbeat()
	else:
		SoundManager.stop_heartbeat()


func _update_walking_sfx() -> void:
	if movement_locked or velocity.length() < 1.0:
		SoundManager.stop_walking()
	else:
		SoundManager.start_walking()

func _on_immune_timer_timeout() -> void:
	if _ability_shield_active:
		invulnerable = true
		_set_invuln_visual(true)
		return
	invulnerable = false
	_set_invuln_visual(false)
	if _revive_pass_through:
		_revive_pass_through = false
		_update_enemy_collision()


func _emit_hp_visual_changed() -> void:
	hp_visual_changed.emit(_build_hp_array()) #для худа

func _build_hp_array() -> Array:
	var hp_array: Array = []
	
	var live_types: Array[String] = ["green", "red"]

	for t in live_types:
		var halves_for_type: int = hp_list.get(t, 0)
		if halves_for_type <= 0:
			continue
		
		for i in range(halves_for_type):
			hp_array.append({"type": _heart_type_to_int(t),})
	
	while hp_array.size() < max_hp:
		hp_array.append({ "type": 0 })
	
	for t in ["blue", "black"]:
		for i in range(hp_list.get(t, 0)):
			hp_array.append({"type": _heart_type_to_int(t),})
	
	# 4) Сортировка по типам: 1, 2, 5, 0, 3, 4
	var order := {1: 0, 2: 1, 5: 2, 0: 3, 3: 4, 4: 5}
	hp_array.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var at: int = order.get(a["type"], 999)
			var bt: int = order.get(b["type"], 999)
			return at < bt )
	
	# Теперь одним проходом назначаем side, чередуя 0/1 по всему итоговому массиву
	for i in range(hp_array.size()):
		var h: Dictionary = hp_array[i]
		h["side"] = i % 2 
		hp_array[i] = h
	
	return hp_array

func _heart_type_to_int(t: String) -> int:
	match t:
		"red":   return 1
		"green": return 2
		"blue":  return 3
		"black": return 4
		_:   return 0


# Стрельба
var shot_direction := Vector2(0,0)
var shot_angle: float
const MAX_ATTACKS_PER_FRAME := 128
var _attack_cooldown := 0.0
var _attack_was_held := false
var shooting: bool = false
@export var shot_scene: PackedScene
var shot_id: String = ''

var shot_enchantment: EnchantmentResource

func fire (shot_dir: Vector2) -> void:
	if not shot_scene:
		return

	var shot = shot_scene.instantiate()
	shot.position = global_position + Vector2(0, -15)

	var angle := shot_dir.angle()
	var effective_spread := spread
	if not shot.use_spread:
		effective_spread = maxf(0.0, spread - 56.0)
	if effective_spread > 0.0 and not GameState.Surestrike:
		angle += deg_to_rad(randf_range(-effective_spread / 2, effective_spread / 2))
	var final_dir := Vector2.RIGHT.rotated(angle)

	shot.direction = final_dir + now_move_direction.normalized()/3

	shot.damage = StatManager.get_stat(self, "damage")
	shot.atk_range = atk_range
	shot.speed = 300 * (1 + (move_speed_level + fire_rate_level - 8)* 0.05)
	apply_shot_item_bonuses(shot)

	steal_life_heal_ready = false
	if current_ability and current_ability.has_method("consume_for_next_shot"):
		if current_ability.consume_for_next_shot():
			shot.steal_life = true
			steal_life_heal_ready = true

	if shot_enchantment:
		shot.enchantment = shot_enchantment.duplicate(true)
	if GameState.WildBoots:
		var magic := StatManager.get_stat(self, "magic")
		var chance := lerpf(0.2, 0.4, clampf(magic / 4.0, 0.0, 1.0))
		if randf() < chance:
			shot.extra_enchantment = EquipManager.roll_guaranteed_enchantment()
	shot.star_fruit_stacks_to_apply = star_fruit_stacks
	get_tree().current_scene.add_child(shot)
	_finalize_spawned_shot(shot)

	extra_fire_rate = shot.extra_reload
	var cloak_fx := get_node_or_null("Accelerator_Cloak")
	if cloak_fx and cloak_fx.has_method("update_boost"):
		cloak_fx.update_boost()
	fire_rate = ST.get_stat(self, "fire_rate")


func _finalize_spawned_shot(shot: Node) -> void:
	_on_shot_spawned_equips()
	_apply_saw_mask_shot_effects(shot)


func _on_shot_spawned_equips() -> void:
	var white_boots := get_node_or_null("White_Boots")
	if white_boots and white_boots.has_method("on_shot"):
		white_boots.on_shot()


func _apply_saw_mask_shot_effects(shot: Node) -> void:
	if not GameState.SawMask or shot == null or not is_instance_valid(shot):
		return
	if shot.get_meta("saw_mask_extra", false):
		var s := SAW_MASK_SHOT_SCALE / SAW_MASK_EXTRA_SIZE_DIV
		shot.scale *= Vector2(s, s)
		return
	shot.scale *= Vector2(SAW_MASK_SHOT_SCALE, SAW_MASK_SHOT_SCALE)
	# +3 доп. снаряда только для tear, не для gun/melee
	if not (shot is BaseShot) or shot.fire_sfx_kind != BaseShot.FireSfxKind.TEAR:
		return
	if randf() >= SAW_MASK_EXTRA_CHANCE:
		return
	call_deferred("_spawn_saw_mask_extras", shot)



func _spawn_saw_mask_extras(source: Node) -> void:
	if source == null or not is_instance_valid(source) or not shot_scene:
		return
	if attack_locked or movement_locked:
		return
	var base_angle: float = source.direction.angle()
	for i in range(3):
		var offset := (float(i) - 1.0) * SAW_MASK_EXTRA_SPREAD_DEG
		_spawn_saw_mask_extra_shot(source, base_angle + deg_to_rad(offset))


func _spawn_saw_mask_extra_shot(source: Node, angle: float) -> void:
	var shot = shot_scene.instantiate()
	shot.set_meta("saw_mask_extra", true)
	shot.position = global_position + Vector2(0, -15)
	shot.direction = Vector2.RIGHT.rotated(angle)
	shot.damage = maxi(1, int(round(float(source.damage) / SAW_MASK_EXTRA_DMG_DIV)))
	shot.atk_range = float(source.atk_range) / SAW_MASK_EXTRA_RANGE_DIV

	shot.speed = source.speed
	shot.boomerang_power = source.boomerang_power
	shot.boomerang_first_leg_mult = source.boomerang_first_leg_mult
	shot.hack = source.hack
	shot.ricochet = source.ricochet
	shot.penetration = source.penetration
	shot.aoe_radius = source.aoe_radius
	shot.use_spread = source.use_spread
	shot.pellet_count = 1
	shot.spread_angle = source.spread_angle
	apply_shot_item_bonuses(shot)
	if shot_enchantment:
		shot.enchantment = shot_enchantment.duplicate(true)
	shot.star_fruit_stacks_to_apply = 0
	shot._star_fruit_applied = true
	get_tree().current_scene.add_child(shot)
	_finalize_spawned_shot(shot)


## Вызывает BaseShot после дроби: каждый стак — ×5 направлений и ×0.5 урона.
func apply_star_fruit_to_shot(shot: Node, stacks: int) -> void:
	if stacks <= 0 or shot == null or not is_instance_valid(shot):
		return
	var batch: Array = [shot]
	for _i in range(stacks):
		var next_batch: Array = []
		for s in batch:
			if s != null and is_instance_valid(s):
				next_batch.append_array(_fan_shot_into_star(s))
		batch = next_batch


func _fan_shot_into_star(shot: Node) -> Array:
	var base_angle: float = shot.direction.angle()
	shot.damage = int(round(float(shot.damage) * 0.5))
	shot.direction = Vector2.RIGHT.rotated(base_angle)
	_retarget_shot_after_star_redirect(shot)
	var result: Array = [shot]
	var parent: Node = shot.get_parent()
	if parent == null:
		parent = get_tree().current_scene
	for i in range(1, 5):
		var dir := Vector2.RIGHT.rotated(base_angle + TAU * float(i) / 5.0)
		var clone: Node = _clone_shot_for_star_fruit(shot, dir, parent)
		result.append(clone)
	return result


func _retarget_shot_after_star_redirect(shot: Node) -> void:
	if shot is SwordShot:
		(shot as SwordShot)._fire_direction = shot.direction.normalized()
	if shot.has_method("_retarget_sine_base"):
		shot._retarget_sine_base()
	if shot.has_method("_sync_facing_after_redirect"):
		shot._sync_facing_after_redirect()


## Свежий instantiate. self_* / extra_reload НЕ копируем до add_child —
## иначе BaseGun._ready (*= 1.5) и аналоги удваивают множители.
## _spread_shot_done остаётся false — клоны фрукта тоже получают SpreadShot / полёт.
func _clone_shot_for_star_fruit(shot: Node, dir: Vector2, parent: Node) -> Node:
	var clone: Node = shot_scene.instantiate()
	clone.direction = dir
	clone.damage = shot.damage
	clone.speed = shot.speed
	clone.atk_range = shot.atk_range
	clone.boomerang_power = shot.boomerang_power
	clone.boomerang_first_leg_mult = shot.boomerang_first_leg_mult
	clone.hack = shot.hack
	clone.ricochet = shot.ricochet
	clone.penetration = shot.penetration
	clone.aoe_radius = shot.aoe_radius
	clone.use_spread = shot.use_spread
	clone.pellet_count = 1
	clone.spread_angle = shot.spread_angle
	clone.enchantment = shot.enchantment
	clone.extra_enchantment = shot.extra_enchantment
	clone.base_crit_bonus = shot.base_crit_bonus
	clone.crit_spread_offset = shot.crit_spread_offset
	clone.critical_flower_power = shot.critical_flower_power
	clone.sine_amplitude = shot.sine_amplitude
	clone.sine_frequency = shot.sine_frequency
	clone.sine_use_cos = (randi() % 2 == 0) if shot.sine_amplitude > 0.0 else shot.sine_use_cos
	clone.steal_life = false
	# Только анти-дробь оружия (pellet_count); НЕ трогаем SpreadShot-флаг.
	clone.spawned_spread = true
	clone._spread_shot_done = false
	clone.star_fruit_stacks_to_apply = 0
	clone._star_fruit_applied = true
	# Сразу локальная позиция у родителя — без кадра в (0,0) и «телепорта».
	if parent is Node2D:
		clone.position = (parent as Node2D).to_local(shot.global_position)
	clone.visible = false
	parent.add_child(clone)
	clone.global_position = shot.global_position
	clone.visible = true
	# После _ready оружия — точные финальные множители оригинала (без второго *=).
	clone.extra_reload = shot.extra_reload
	clone.self_damage_multiplier = shot.self_damage_multiplier
	clone.self_speed_multiplier = shot.self_speed_multiplier
	clone.self_range_multiplier = shot.self_range_multiplier
	clone.speed = shot.speed
	clone.damage = shot.damage
	clone.atk_range = shot.atk_range
	# Ещё раз боевые статы — _ready мог сбросить boomerang и т.п. у части оружий.
	clone.boomerang_power = shot.boomerang_power
	clone.boomerang_first_leg_mult = shot.boomerang_first_leg_mult
	clone.hack = shot.hack
	clone.ricochet = shot.ricochet
	clone.penetration = shot.penetration
	clone.aoe_radius = shot.aoe_radius
	if clone.has_method("_init_boomerang") and clone.boomerang_power > 0:
		clone._init_boomerang()
	_finalize_spawned_shot(clone)
	_retarget_shot_after_star_redirect(clone)
	return clone

func apply_shot_item_bonuses(shot: Node) -> void:
	if shot == null:
		return
	shot.boomerang_power += boomerang_bonus
	shot.penetration += penetration_bonus
	shot.hack += hack_bonus
	shot.ricochet += ricochet_bonus
	if siege_hammer_power > 0.0:
		shot.base_crit_bonus += siege_hammer_power
	if critical_flower_power > 0.0:
		shot.critical_flower_power = critical_flower_power
	if math_circle_amplitude > 0.0 and shot.has_method("_uses_melee_ricochet") and not shot._uses_melee_ricochet():
		shot.sine_amplitude = math_circle_amplitude
		shot.sine_use_cos = randi() % 2 == 0
		shot.self_range_multiplier *= math_circle_range_mult

func _process_attacks(delta: float) -> bool:
	var attack_held := shooting and not movement_locked and not attack_locked and shot_scene != null
	_attack_cooldown -= delta
	# Время без стрельбы может закончить перезарядку, но не копит залпы.
	if not attack_held or not _attack_was_held:
		_attack_cooldown = maxf(_attack_cooldown, 0.0)
	_attack_was_held = attack_held
	if not attack_held:
		return false

	var attacks := 0
	while _attack_cooldown <= 0.0 and attacks < MAX_ATTACKS_PER_FRAME:
		fire(shot_direction)
		# fire() пересчитывает задержку с учётом оружия и снаряжения.
		_attack_cooldown += maxf(fire_rate, 0.000001)
		attacks += 1
		if movement_locked or attack_locked or shot_scene == null:
			_attack_was_held = false
			_attack_cooldown = maxf(_attack_cooldown, 0.0)
			break
	return attacks > 0

# Сигнал изменения статов
func _emit_stats_changed() -> void: 
	clamp_necronomicon_red()
	_emit_hp_visual_changed()
	emit_signal("stats_changed", move_speed_level, luck_level, damage_level,\
	 spread_level, range_level, hit_points_level, fire_rate_level, magic_level)
	_emit_bonuses_changed()
	CharacterMedalsManager.try_unlock_john_from_player(self)

func _emit_bonuses_changed() -> void:
	emit_signal("bonuses_changed", hp_bonus, speed_bonus, luck_bonus, magic_bonus,\
	 damage_bonus, accuracy_bonus, range_bonus, fire_rate_bonus)


func _update_enemy_collision() -> void:
	var mask := _base_collision_mask
	if pass_through_enemies or is_dashing or _revive_pass_through:
		mask = mask & ~ENEMY_COLLISION_BITS
	if is_dashing:
		mask = mask & ~PROJECTILE_COLLISION_BIT
	collision_mask = mask



# камера
func set_room(room_root: Node2D) -> void:
	var bounds_node := room_root.get_node_or_null("CameraBounds")
	if bounds_node == null:
		return
	var rect := _rect_from_bounds(bounds_node)
	_apply_camera_limits(rect)

func _rect_from_bounds(bounds_area: Area2D) -> Rect2:
	var shape_node: CollisionShape2D = bounds_area.get_node("CollisionShape2D")
	var rect_shape := shape_node.shape as RectangleShape2D
	var center := bounds_area.global_position
	var size := rect_shape.size

	return Rect2(center - size * 0.5, size)

func _apply_camera_limits(rect: Rect2) -> void:
	var cam: Camera2D = $Camera2D
	cam.limit_left = 	int(rect.get_center().x - rect.size.x/2)
	cam.limit_top = 		int(rect.get_center().y - rect.size.y/2)
	cam.limit_right = 	int(rect.get_center().x + rect.size.x/2)
	cam.limit_bottom = 	int(rect.get_center().y + rect.size.y/2)
	cam.limit_smoothed = true



# cтаты и ачивки
var total_distance_travelled: float = 0.0
var total_time_alive: float = 0.0
var total_kills: int = 0


func _on_stat_changed(stat_name: String, _new_value: float) -> void:
	if stat_name == "kills":
		total_kills += 1

@onready var imuneTimer = $immune_Timer
var invulnerable: bool = false


func update_level_buffs() -> void:
	on_ice = GameState.level_bufs[4][1]


# --- переход между этажами через люк ---
const HATCH_APPROACH_HEIGHT := 80.0
const HATCH_DESCEND_DEPTH := 25.0
const HATCH_APPROACH_TIME := 0.45
const HATCH_DESCEND_TIME := 1.25
const HATCH_ENTER_DROP := 100.0
const HATCH_ENTER_TIME := 1.5
const HATCH_SPIN_TURNS := 2.0

var _saved_collision_mask: int = 0
var _floor_transition_tween: Tween = null
var floor_transition_active: bool = false


func begin_floor_transition() -> void:
	floor_transition_active = true
	set_movement_locked(true)
	_saved_collision_mask = collision_mask
	# Layer оставляем: двери/Area2D смотрят на layer игрока.
	# Mask=0 — чтобы во время анимации люка не упираться в стены.
	set_collision_mask(0)


func end_floor_transition() -> void:
	if _floor_transition_tween and _floor_transition_tween.is_valid():
		_floor_transition_tween.kill()
	rotation = 0.0
	set_collision_mask(_saved_collision_mask)
	_update_enemy_collision()
	set_movement_locked(false)
	floor_transition_active = false
	if current_ability:
		current_ability.notify_floor_advanced()
	# Solaris живёт в current_scene — после смены этажа пересоздаём/подтягиваем.
	if shot_id == "Solaris":
		SolarisShot.ensure_for_player(self)


func play_hatch_exit(hatch_center: Vector2) -> void:
	begin_floor_transition()
	var above := hatch_center + Vector2(0, -HATCH_APPROACH_HEIGHT)
	var inside := hatch_center + Vector2(0, HATCH_DESCEND_DEPTH)

	if _floor_transition_tween and _floor_transition_tween.is_valid():
		_floor_transition_tween.kill()

	_floor_transition_tween = create_tween()
	_floor_transition_tween.tween_property(
		self, "global_position", above, HATCH_APPROACH_TIME
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await _floor_transition_tween.finished

	var spin_from := rotation
	_floor_transition_tween = create_tween()
	_floor_transition_tween.set_parallel(true)
	_floor_transition_tween.tween_property(
		self, "global_position", inside, HATCH_DESCEND_TIME
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_floor_transition_tween.tween_property(
		self, "rotation", spin_from + TAU * HATCH_SPIN_TURNS, HATCH_DESCEND_TIME
	)
	await _floor_transition_tween.finished


func play_hatch_enter(land_pos: Vector2) -> void:
	global_position = land_pos + Vector2(0, -HATCH_ENTER_DROP)
	rotation = 0.0

	var spin_from := rotation
	if _floor_transition_tween and _floor_transition_tween.is_valid():
		_floor_transition_tween.kill()

	_floor_transition_tween = create_tween()
	_floor_transition_tween.set_parallel(true)
	_floor_transition_tween.tween_property(
		self, "global_position", land_pos, HATCH_ENTER_TIME
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_floor_transition_tween.tween_property(
		self, "rotation", spin_from + TAU * HATCH_SPIN_TURNS, HATCH_ENTER_TIME
	)
	await _floor_transition_tween.finished
	end_floor_transition()
