extends CharacterBody2D
class_name Jonny

const NEW_YEAR_SKIN := preload("res://game/player/skins/jonny_new_year.tres")

var inventory := preload("res://game/player/player_inventory.gd").new()
var modifiers := preload("res://game/combat/player_modifiers.gd").new()
var hud: Node
enum LifeState { ALIVE, DOWNED, SPECTATING, DEAD }
var life_state := LifeState.ALIVE
var _downed_body: CharacterBody2D
var _alive_layer: int
var guest_skin: CharacterSkin
var away := false
var _guest_coins := 0
var wallet: int:
	get:
		return GameState.coins if self == DungeonManager.host_player else _guest_coins
var ritual: Node2D
var _paying_ritual := false


func pay_ritual_cost() -> void:
	_paying_ritual = true
	take_damage(0, 1)
	_paying_ritual = false


func change_coins(amount: int, spending := true) -> void:
	amount = maxi(-wallet, amount)
	if self == DungeonManager.host_player:
		GameState.add_coins(amount, spending)
	else:
		_guest_coins += amount
		if spending and amount < 0:
			GameState.coins_spent.emit(-amount)


func revive_ally() -> void:
	if not is_downed() and life_state != LifeState.SPECTATING:
		return
	if is_instance_valid(_downed_body):
		global_position = _downed_body.global_position
		_downed_body.queue_free()
	_downed_body = null
	life_state = LifeState.ALIVE
	hp_list = {"red": 1, "green": 0, "blue": 0, "black": 0}
	if player_name == "Jo":
		hp_list.red = 0
		hp_list.black = 1
	elif player_name == "Joaquin":
		hp_list.red = 0
		if not get("_phase_ascended"):
			call("_enter_ascended_phase")
	modulate = Color.WHITE
	visible = not away
	$Shadow.show()
	attack_locked = false
	collision_layer = 0 if away else _alive_layer
	_saved_collision_mask = _base_collision_mask
	_update_enemy_collision()
	$InteractingComponents.process_mode = PROCESS_MODE_INHERIT
	$InteractingComponents.show()
	$InteractingComponents.reset_interaction_state()
	if current_ability:
		current_ability.process_mode = PROCESS_MODE_INHERIT
	if shot_id == "Solaris":
		SolarisShot.ensure_for_player(self)
	invulnerable = true
	imuneTimer.start(2.0)
	_set_invuln_visual(true)
	_emit_hp_visual_changed()
	_update_heartbeat_sfx()


func is_alive() -> bool:
	return life_state == LifeState.ALIVE and not away


func is_downed() -> bool:
	return life_state == LifeState.DOWNED


func movement_input() -> Vector2:
	if movement_locked or walk_input_locked:
		return Vector2.ZERO
	return raw_movement_input()


func raw_movement_input() -> Vector2:
	if Coop.playing:
		return Coop.axis(self, false)
	if self != DungeonManager.local_player:
		return Vector2.ZERO
	return Vector2(DebugMenu.gameplay_axis("move_left", "move_right"),
		DebugMenu.gameplay_axis("move_up", "move_down")).normalized()


func aim_input() -> Vector2:
	if Coop.playing:
		return Coop.axis(self, true)
	if self != DungeonManager.local_player:
		return Vector2.ZERO
	return Vector2(DebugMenu.gameplay_axis("fire_left", "fire_right"),
		DebugMenu.gameplay_axis("fire_up", "fire_down")).normalized()


func _become_downed() -> void:
	life_state = LifeState.DOWNED
	if self == DungeonManager.local_player:
		SoundManager.stop_heartbeat()
		SoundManager.stop_walking()
	attack_locked = true
	combat_room_revision += 1
	velocity = Vector2.ZERO
	shooting = false
	set_movement_locked(false)
	set_walk_input_locked(false)
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	$InteractingComponents/InteractRange.set_deferred("monitoring", false)
	$InteractingComponents.process_mode = Node.PROCESS_MODE_DISABLED
	$InteractingComponents.hide()
	if current_ability:
		current_ability.process_mode = Node.PROCESS_MODE_DISABLED
	SolarisShot.remove_for_player(self)
	var orbit := get_node_or_null("SatelliteOrbit")
	if orbit:
		orbit.clear_all()
	play_body("afk_default")
	play_head("down")
	_create_body.call_deferred()


func _create_body() -> void:
	if not is_downed() or not is_inside_tree():
		return
	_downed_body = preload("res://game/player/downed_body.gd").new()
	get_parent().add_child(_downed_body)
	_downed_body.global_position = global_position
	_downed_body.setup(self)
	hide()


func start_spectating() -> void:
	if not is_downed():
		return
	life_state = LifeState.SPECTATING
	if is_instance_valid(_downed_body):
		_downed_body.queue_free()
	_downed_body = null
	$Shadow.hide()
	modulate = Color(0.5, 0.76, 1.0, 0.55)
	visible = not away


func _fly_as_ghost(delta: float) -> void:
	if floor_transition_active or not is_instance_valid(_boot_room):
		return
	var bounds := _boot_room.get_node_or_null("CameraBounds") as Area2D
	if bounds == null:
		return
	var rect := _rect_from_bounds(bounds).grow(-16.0)
	var next := global_position + movement_input() * base_move_speed * delta
	global_position = next.clamp(rect.position, rect.end)

signal alchemists_glasses_changed

var _alchemists_glasses := false
var AlchemistsGlasses: bool:
	get:
		return _alchemists_glasses
	set(value):
		_alchemists_glasses = value
		alchemists_glasses_changed.emit()
var Surestrike := false # убирает разброс выстрела, не меняя стат точности
var SpreadShot := false # через 50 дистанции снаряд рассыпается на 6 уменьшенных
var SatelliteOrbit := false # снаряды занимают слоты и летят по кругу вокруг игрока
var satellite_bonus_slots: int = 0 # satellitebuff: +2 за штуку
var WildBoots := false # шанс доп. случайного зачарования на выстрел
var LuckyHead := false # за этаж: +1 luck_level и enemy_hp_multiplier *= 0.97
var LuckyGoldShield := false # вход в комнату не STANDARD и не START: +1 монета
var SawMask := false # saw_mask: без головы, блок Head, усиленные выстрелы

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

@onready var hp_list := _get_starting_health(int(ST.get_stat(self, "hp")))

var base_max_hp: 			int  = 3    #6
var base_move_speed:			float = 240.0
var base_luck: 				float = 0.2
var base_magic: 				float = 0.0
var base_damage: 			float = 25.0
var base_spread: 			float = 14.0
var base_range: 				float = 150.0
var base_fire_rate: 			float = 0.45
## Монеты в начале забега (после GameState.obnulenie)
var start_coins: 			int = 0

const ENEMY_COLLISION_BITS := 4 | 64
const GAP_COLLISION_BIT := 1 << 7
const LANDING_TERRAIN_BITS := 16 | 32 | GAP_COLLISION_BIT
const BASE_IMMUNE_TIME := 0.3
const MIN_SIZE_PERCENT := 40
const MAX_SIZE_PERCENT := 130

var _base_scale := Vector2.ONE
## Сохраняем весь бонус, даже если размер вышел за пределы модели.
var size_bonus_percent := 0:
	set(value):
		size_bonus_percent = value
		scale = _base_scale * (clampi(100 + value, MIN_SIZE_PERCENT, MAX_SIZE_PERCENT) / 100.0)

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
var effects := EffectContainer.new()
## Ball Lightning: +0.10 к шансу первого прока Lightning за стак
var ball_lightning_proc_bonus: float = 0.0
## Saw Mask: кат-сцена / без головы / блок Head до конца забега
var saw_mask_active: 		bool = false
var attack_locked: 			bool = false
var restoring_checkpoint := false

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

var head_id: String
var chest_id: String
var boots_id: String
var _boot_effects := BootCombatEffects.new()
var _combat_equip := CombatEquipRuntime.new()
var contract := preload("res://game/objects/Equipment/Chest/pacifist_contract.gd").Trial.new()
var cult := preload("res://game/objects/Equipment/head/one_bullet_cult.gd").Volley.new()
var trigger := preload("res://game/objects/Equipment/head/reverse_trigger.gd").Trigger.new()
var steel_health_converted := 0
var promotion_used := false
var promoted_equipment: Dictionary = {}
const DOUBLE_SHOTS := preload("res://game/objects/Equipment/boots/double_shots.gd")
const TUMBLE_BOOTS := preload("res://game/objects/Equipment/boots/tumble_when_firing.gd")
const FINISHER_BOOTS := preload("res://game/objects/Equipment/boots/finisher_boots.gd")
const COIN_BOOTS := preload("res://game/objects/Equipment/boots/coin_boots.gd")
const HEALING_CROWN := preload("res://game/objects/Equipment/head/healing_crown.gd")
const REFLECT_DAMAGE := preload("res://game/objects/Equipment/head/reflect_damage.gd")
const SECRET_CHORD := preload("res://game/objects/Equipment/head/secret_chord.gd")
const EMPOWERS_SHOT := preload("res://game/objects/Equipment/head/empowers_shot.gd")
const ECHO_ATTACKS := preload("res://game/objects/Equipment/head/echo_attacks.gd")
const ECHO_CRYSTALS := preload("res://game/objects/Equipment/Chest/echo_crystals.gd")
const STEEL_HEART := preload("res://game/objects/Equipment/Chest/steel_heart.gd")
const WILD_BOOTS := preload("res://game/objects/Equipment/boots/wild_boots.gd")
var _empowered_shot_count := 0
var _room_shot_taken := false
var _boot_room: Node2D
var combat_room_revision := 0
var _tumble_motion := Vector2.ZERO
var ability_id: String = ""
var current_ability: BaseAbility = null
var is_dashing: bool = false
var _ability_shield_active: bool = false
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


func _exit_tree() -> void:
	DungeonManager.unregister_player(self)


func _enter_tree() -> void:
	DungeonManager.register_player(self)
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
	_alive_layer = collision_layer
	if DungeonManager.party_run or Coop.playing:
		ritual = preload("res://coop/ritual.gd").new()
		add_child(ritual)
	$Camera2D.enabled = self == DungeonManager.local_player
	_base_scale = scale
	effects.player_stats_changed.connect(_refresh_effect_stats)
	_base_collision_mask = collision_mask
	_apply_selected_skin()
	$AnimatedSprite2D.play()
	_emit_stats_changed()	 # Вызвать это когда меняем стат
	update_equipment_visuals()
	if not StatsManager.stat_changed.is_connected(_on_stat_changed):
		StatsManager.stat_changed.connect(_on_stat_changed)
	if restoring_checkpoint:
		return
	if start_coins > 0:
		change_coins(start_coins)
	if start_weapon:
		call_deferred("_equip_start_weapon")
	if start_ability:
		call_deferred("_equip_start_ability")


func capture_character_checkpoint() -> Dictionary:
	return {}


func restore_character_checkpoint(_state: Dictionary) -> void:
	pass


func _apply_selected_skin() -> void:
	var skin: CharacterSkin = DungeonManager.selected_skin if self == DungeonManager.local_player else guest_skin
	if NewYearMode.enabled and player_name == "Jonny" \
			and (skin == null or skin.id == CharacterMedalsManager.DEFAULT_SKIN_ID):
		skin = NEW_YEAR_SKIN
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
	var equip: BaseShot_equip = _get_start_weapon_scene().instantiate()
	equip.apply_equip(self)
	equip.queue_free()


func _get_start_weapon_scene() -> PackedScene:
	return START_WEAPON_EQUIP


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
	if Coop.playing and Coop.input_blocked(self):
		return
	if self != DungeonManager.local_player or not is_alive():
		return
	if victory_controls or DialogDB.is_minigame_open or DebugMenu.blocks_gameplay_input():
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
var _hard_locked: bool = false
## Обездвижен капканом: движение и способности заблокированы, стрельба разрешена.
var trapped: bool = false
var movement_locked: bool:
	get:
		return _hard_locked or trapped
## Только WASD; стрельба/абилки остаются (WeakSkull boss mind-control).
var walk_input_locked: bool = false
## Победа: только движение и стрельба (абилка/взаимодействие выключены).
var victory_controls: bool = false

func _cancel_lockable_motion() -> void:
	if current_ability and is_dashing:
		current_ability.cancel_movement()
	velocity = Vector2.ZERO

func set_movement_locked(locked: bool) -> void:
	_hard_locked = locked
	if locked:
		_cancel_lockable_motion()

func set_trapped(locked: bool) -> void:
	trapped = locked
	if locked:
		_cancel_lockable_motion()

func is_shooting_blocked() -> bool:
	return attack_locked or _hard_locked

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
	if not is_alive():
		if life_state == LifeState.SPECTATING:
			_fly_as_ghost(delta)
		return
	effects.advance(delta)
	total_time_alive += delta
	if DialogDB.is_minigame_open:
		return
	if not movement_locked and not victory_controls:
		contract.advance(delta)
		_boot_effects.advance(self, _boot_room if is_instance_valid(_boot_room) else null, delta)
	
	var ability_moved := false
	if current_ability:
		ability_moved = current_ability.process_movement(delta)

	if not ability_moved:
		var dir := movement_input()

		var target := dir * move_speed
		
		if on_ice:
			velocity = velocity.move_toward(target, delta * move_speed)
			if dir == Vector2.ZERO:
				velocity = velocity.move_toward(Vector2.ZERO, delta * move_speed)
		else:
			velocity = target

	var drifting := not ability_moved and not movement_locked and not walk_input_locked \
		and not victory_controls and not floor_transition_active and equipment_copies("Curse_Gravity_Boots") > 0
	if drifting:
		_combat_equip.drift.steer(self)
	if not floor_transition_active:
		_update_enemy_collision()
	move_and_slide()
	if drifting:
		_combat_equip.drift.rebound(self, delta)
	if not _tumble_motion.is_zero_approx():
		if TUMBLE_BOOTS.is_active(self) and not movement_locked and not walk_input_locked and not ability_moved:
			var start := global_position
			move_and_collide(_tumble_motion)
			total_distance_travelled += start.distance_to(global_position)
		_tumble_motion = Vector2.ZERO
	if ability_moved:
		current_ability.finish_movement_step()
	if not floor_transition_active:
		total_distance_travelled += get_position_delta().length()
	now_move_direction = get_real_velocity()
	if not movement_locked and not victory_controls:
		_combat_equip.advance(self, delta)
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
	# Read fire direction manually and normalize so diagonal pressing always works
	shot_direction = aim_input()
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
	SawMask = true
	head_sprite.visible = false
	$AnimatedShot.visible = false



# ЗДОРОВЬЕ
const LOW_HP_FULL_HEART := 2 # целое сердце (две половинки)
const LOW_HP_HALF_HEART := 1 # полсердца

func take_damage(phy_damage: int = 0,
				mag_damage: int = 0, clr_damage: int = 0, attacker: Node = null) -> void:
	if not is_alive() or DebugMenu.invulnerable or invulnerable or is_dashing:
		return

	var incoming_check := phy_damage + mag_damage + clr_damage
	# Контакт с врагом может повторяться каждый физический кадр.
	if attacker and incoming_check > 0:
		_retaliate_ez(attacker)

	if not _paying_ritual and incoming_check > 0 and dodge_chance > 0.0 and randf() < clampf(dodge_chance, 0.0, 1.0):
		_start_invulnerability()
		return
	
	var damage_cap := get_incoming_damage_cap()
	if not _paying_ritual and damage_cap >= 0:
		var capped := _cap_incoming_damage(phy_damage, mag_damage, clr_damage, damage_cap)
		phy_damage = capped[0]
		mag_damage = capped[1]
		clr_damage = capped[2]
	
	var incoming := phy_damage + mag_damage + clr_damage
	if incoming <= 0:
		return
	
	if not _paying_ritual and force_shield_charges > 0:
		force_shield_charges -= 1
		SoundManager.play_hit()
		_start_invulnerability()
		return
	
	SoundManager.play_hit()
	
	var hp_before := _total_hp_units()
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
			_report_hp_loss(hp_before)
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
			_report_hp_loss(hp_before)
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
			_report_hp_loss(hp_before)
			die()
			return
	

	_report_hp_loss(hp_before)
	_update_heartbeat_sfx()
	_start_invulnerability()


func _report_hp_loss(before: int) -> void:
	var dungeon := get_tree().current_scene
	if _total_hp_units() < before and dungeon != null and dungeon.has_method("record_actual_hp_loss"):
		dungeon.record_actual_hp_loss()


func equipment_copies(id: String) -> int:
	return int(id in [head_id, chest_id, boots_id]) + promoted_equipment.values().count(id)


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

func get_incoming_damage_cap() -> int:
	var cap := incoming_damage_cap
	if equipment_copies("armory_plate") > 0:
		cap = 1 if cap < 0 else mini(cap, 1)
	return cap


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
	var count := ez_retaliation_count + REFLECT_DAMAGE.retaliation(self)
	if count <= 0:
		return
	var target: Node = attacker
	if not target.has_method("hit"):
		var owner = target.get("owner_enemy")
		if owner is Node:
			target = owner
	if not target.has_method("hit"):
		return
	for _i in count:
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
	if not is_alive():
		return
	var crown_multiplier := HEALING_CROWN.multiplier(self)
	if crown_multiplier > 1:
		if red > 0:
			red *= crown_multiplier
		if green > 0:
			green *= crown_multiplier
		if blue > 0:
			blue *= crown_multiplier
		if black > 0:
			black *= crown_multiplier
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
	if max_hp <= 0 and steel_health_converted == 0:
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


func get_outgoing_damage_multiplier() -> float:
	return STEEL_HEART.damage_multiplier(self)


func convert_health_to_steel() -> void:
	if max_hp <= 0:
		return
	steel_health_converted += 1
	max_hp = int(ST.get_stat(self, "hp"))
	trim_live_hp_to_max()
	hp_list["black"] += 1
	damage = ST.get_stat(self, "damage")
	_update_heartbeat_sfx()
	_emit_stats_changed()

func die() -> void:
	if not is_alive():
		return
	if try_revive():
		return
	if ritual:
		ritual.cancel()
	_emit_hp_visual_changed()
	for actor in DungeonManager.members:
		if actor != self and actor.is_alive():
			_become_downed()
			return
	for actor in DungeonManager.members:
		if actor.ritual:
			actor.ritual.cancel()
		actor.life_state = LifeState.DEAD
	SoundManager.stop_all_sfx()
	RunSave.clear_checkpoint()
	# SoundManager.play_death()
	var viewer := DungeonManager.local_player
	if viewer and viewer.hud:
		viewer.hud.show_death_menu(viewer.total_time_alive, viewer.total_distance_travelled, viewer.total_kills)
	get_tree().paused = true
	AchievementManager.unlock_achievement('First time')


func add_revival(pass_through: bool = false, immune_time: float = 2.0, hp_bonus_cost: int = 0,
		source: String = "") -> void:
	if not source.is_empty() and _revival_charges.any(
		func(charge: Dictionary) -> bool: return charge.get("source", "") == source
	):
		return
	_revival_charges.append({
		"pass_through": pass_through,
		"immune_time": immune_time,
		"hp_bonus_cost": hp_bonus_cost,
	})
	if not source.is_empty():
		_revival_charges.back()["source"] = source
	revival_count = _revival_charges.size()


func remove_revival_charge(source: String) -> void:
	for index in _revival_charges.size():
		if _revival_charges[index].get("source", "") == source:
			_revival_charges.remove_at(index)
			revival_count = _revival_charges.size()
			return


func try_revive() -> bool:
	if _revival_charges.is_empty():
		revival_count = 0
		return false
	var charge: Dictionary = _revival_charges.pop_front()
	revival_count = _revival_charges.size()

	var hp_bonus_cost := int(charge.get("hp_bonus_cost", 0))
	hp_bonus -= hp_bonus_cost
	inventory.note_item_revival_spent(int(charge.get("item_pickup_serial", -1)), hp_bonus_cost)
	max_hp = int(StatManager.get_stat(self, "hp"))
	hp_list["red"] = mini(1, maxi(max_hp, 0))
	hp_list["green"] = 0
	hp_list["blue"] = 0
	hp_list["black"] = 0

	if charge.get("source", "") == "Lion_Shield" and chest_id == "Lion_Shield":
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


func _break_lion_shield(play_sound := true) -> void:
	chest_id = ""
	update_equipment_visuals()
	if hud and hud.ChestSlot:
		hud.ChestSlot.set_icon(null)
		hud.ChestSlot.set_tooltip("")
	if play_sound:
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
	if self != DungeonManager.local_player:
		return
	var live := _live_hp_units()
	var threshold := LOW_HP_HALF_HEART if max_hp <= 4 else LOW_HP_FULL_HEART
	if live > 0 and live <= threshold:
		SoundManager.start_heartbeat()
	else:
		SoundManager.stop_heartbeat()


func _update_walking_sfx() -> void:
	if self != DungeonManager.local_player:
		return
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
	return _format_hp_array(hp_list, max_hp)


func _get_starting_health(capacity: int) -> Dictionary:
	return {"red": capacity, "green": 0, "blue": 0, "black": 2}


func get_starting_health_icons() -> Array:
	var capacity := int(ST.get_stat(self, "hp"))
	return _format_hp_array(_get_starting_health(capacity), capacity)


func _format_hp_array(health: Dictionary, capacity: int) -> Array:
	var hp_array: Array = []
	
	var live_types: Array[String] = ["green", "red"]

	for t in live_types:
		var halves_for_type: int = health.get(t, 0)
		if halves_for_type <= 0:
			continue
		
		for i in range(halves_for_type):
			hp_array.append({"type": _heart_type_to_int(t),})
	
	while hp_array.size() < capacity:
		hp_array.append({ "type": 0 })
	
	for t in ["blue", "black"]:
		for i in range(health.get(t, 0)):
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
## Время на нажатие второй стрелки перед первым выстрелом.
@export_range(0.0, 0.1, 0.005, "suffix:s") var opening_shot_window := 0.05
var _attack_cooldown := 0.0
var _attack_was_held := false
var _opening_shot_elapsed := 0.0
var _opening_shot_direction := Vector2.ZERO
var shooting: bool = false
@export var shot_scene: PackedScene
var shot_id: String = ''

var shot_enchantment: EnchantmentResource

func fire(shot_dir: Vector2) -> void:
	if not is_alive() or not shot_scene:
		return
	var shot := _spawn_weapon_shot(shot_dir, true)
	if shot != null:
		_update_weapon_reload(shot.extra_reload)


func charged_shot_angles() -> Array[float]:
	return [0.0]


func charged_reload(shot: BaseShot) -> float:
	return shot.extra_reload


func _spawn_weapon_shot(shot_dir: Vector2, consume_ability: bool, angle_offset := 0.0,
		heal_charge: StealLifeAbility.HealCharge = null, weapon_attack: WeaponAttack = null,
		burst_pellet := false) -> BaseShot:
	var single := equipment_copies("One_Bullet_Cult") > 0
	if single and cult.occupied():
		return null
	if shot_id == "Solaris" and not single:
		return SolarisShot.ensure_for_player(self)
	var parent := get_tree().current_scene
	var shot: BaseShot = shot_scene.instantiate()
	shot.player = self
	shot.weapon_attack = weapon_attack if weapon_attack != null else begin_weapon_attack()
	shot.position = ShotFactory.local_position(parent, global_position + ShotFactory.MUZZLE_OFFSET)

	var angle := shot_dir.angle() + angle_offset
	var effective_spread := spread
	if not shot.use_spread:
		effective_spread = maxf(0.0, spread - 56.0)
	if effective_spread > 0.0 and not Surestrike:
		angle += deg_to_rad(randf_range(-effective_spread / 2, effective_spread / 2))
	var final_dir := Vector2.RIGHT.rotated(angle)

	shot.direction = final_dir + now_move_direction.normalized()/3

	shot.damage = roundi(_get_shot_damage(shot) * shot.weapon_attack.damage_multiplier)
	shot.atk_range = atk_range
	shot.speed = 300 * (1 + (ST.get_level(self, &"move_speed_level") + ST.get_level(self, &"fire_rate_level") - 8) * 0.05)
	var launch_speed := shot.speed
	shot.bind_owner_effects(effects)
	shot.prepare_launch()
	if single:
		shot = cult.convert(shot, launch_speed)
	elif burst_pellet:
		shot.pellet_count = 1

	if consume_ability:
		heal_charge = take_weapon_heal_charge()
	shot.steal_life_charge = heal_charge

	if shot_enchantment:
		shot.enchantment = shot_enchantment.duplicate(true)
	var enchantments := WILD_BOOTS.roll_enchantments(self)
	if not enchantments.is_empty():
		shot.extra_enchantment = enchantments[0]
		shot.additional_enchantments.assign(enchantments.slice(1))
	if not single and not burst_pellet:
		for delay in DOUBLE_SHOTS.delays(self):
			_schedule_double_shot(parent, shot, delay)
	ShotFactory.spawn(parent, shot, _finalize_spawned_shot)
	if not single:
		_queue_crystal_echo(shot)
	return shot


func begin_weapon_attack() -> WeaponAttack:
	contract.fired()
	var attack := WeaponAttack.new()
	attack.shooter = self
	attack.weapon_id = shot_id
	var shot_taken := _room_shot_taken
	if is_instance_valid(_boot_room):
		var key := StringName("player_fired_weapon_%d" % get_instance_id())
		shot_taken = _boot_room.has_meta(key)
		_boot_room.set_meta(key, true)
	var chord_copies := equipment_copies("Secret_Chord")
	if chord_copies > 0 and not shot_taken:
		SECRET_CHORD.empower_first(attack, chord_copies)
	_room_shot_taken = true
	var empowers := equipment_copies("Empowers_Shot")
	if empowers > 0:
		_empowered_shot_count = (_empowered_shot_count + 1) % EMPOWERS_SHOT.PERIOD
		if _empowered_shot_count == 0:
			attack.damage_multiplier = EMPOWERS_SHOT.multiplier(empowers)
	return attack


func _queue_crystal_echo(shot: BaseShot) -> void:
	ECHO_CRYSTALS.on_shot(self, shot)


func finish_weapon_repeat(attack: WeaponAttack) -> void:
	attack.pending_repeats -= 1
	if attack.pending_repeats == 0:
		var ready_echoes := attack.crystal_echoes.duplicate()
		attack.crystal_echoes.clear()
		for echo in ready_echoes:
			echo.call_deferred(attack)


func spawn_hit_echo(target: Node2D, amount: float, attack: WeaponAttack, shot: Node) -> void:
	if equipment_copies("One_Bullet_Cult") > 0:
		return
	ECHO_ATTACKS.on_hit(self, target, amount, attack, shot)


func _schedule_double_shot(parent: Node, shot: BaseShot, delay: float) -> void:
	shot.weapon_attack.pending_repeats += 1
	var shot_effects := EffectContainer.new()
	shot_effects.inherit_projectile_effects(shot.effects, false, true)
	var launch := {
		"scene": shot_scene,
		"room_revision": combat_room_revision,
		"spec": ShotSpec.new(shot),
		"position": shot.position,
		"direction": shot.direction,
		"pellet_count": shot.pellet_count,
		"star_fruit": shot.star_fruit_stacks_to_apply,
		"attack": shot.weapon_attack,
		"heal": shot.steal_life_charge,
		"effects": shot_effects,
		"additional_enchantments": shot.additional_enchantments.duplicate(),
	}
	get_tree().create_timer(delay, false).timeout.connect(
		func() -> void:
			_spawn_double_shot(parent, launch.room_revision, launch)
			finish_weapon_repeat(launch.attack)
	)


func _spawn_double_shot(parent: Node, room_revision: int, launch: Dictionary) -> void:
	if equipment_copies("One_Bullet_Cult") > 0:
		return
	if not is_instance_valid(parent) or parent != get_tree().current_scene \
			or room_revision != combat_room_revision or floor_transition_active:
		return
	var shot: BaseShot = launch.scene.instantiate()
	shot.setup_from_spec(launch.spec)
	shot.player = self
	shot.position = launch.position
	shot.direction = launch.direction
	shot.pellet_count = launch.pellet_count
	shot.star_fruit_stacks_to_apply = launch.star_fruit
	shot.weapon_attack = launch.attack
	shot.steal_life_charge = launch.heal
	shot.effects = launch.effects
	shot.additional_enchantments.assign(launch.additional_enchantments)
	ShotFactory.spawn(parent, shot, _finalize_spawned_shot)
	_queue_crystal_echo(shot)


func get_boot_execution_bonus() -> float:
	return FINISHER_BOOTS.threshold(self)


func on_weapon_damage_dealt(target: Node) -> void:
	if TUMBLE_BOOTS.is_active(self):
		_tumble_motion += TUMBLE_BOOTS.displacement(self)
	COIN_BOOTS.on_hit(self, target)


func _update_weapon_reload(reload_multiplier: float) -> void:
	extra_fire_rate = reload_multiplier
	var cloak_fx := get_node_or_null("Accelerator_Cloak")
	if cloak_fx and cloak_fx.has_method("update_boost"):
		cloak_fx.update_boost()
	fire_rate = ST.get_stat(self, "fire_rate")


func _get_shot_damage(_shot: BaseShot) -> int:
	return int(StatManager.get_stat(self, "damage"))


func take_weapon_heal_charge() -> StealLifeAbility.HealCharge:
	var ability := current_ability as StealLifeAbility
	if ability == null:
		return null
	return ability.consume_for_next_shot()


func _finalize_spawned_shot(shot: Node) -> void:
	_on_shot_spawned_equips()
	_apply_saw_mask_shot_effects(shot)


func _on_shot_spawned_equips() -> void:
	var white_boots := get_node_or_null("White_Boots")
	if white_boots and white_boots.has_method("on_shot"):
		white_boots.on_shot()


func get_saw_mask_size_multiplier() -> float:
	return SAW_MASK_SHOT_SCALE if SawMask else 1.0


func _apply_saw_mask_shot_effects(shot: Node) -> void:
	if not SawMask or shot == null or not is_instance_valid(shot):
		return
	if shot.get_meta("saw_mask_extra", false):
		var s := get_saw_mask_size_multiplier() / SAW_MASK_EXTRA_SIZE_DIV
		shot.scale *= Vector2(s, s)
		return
	shot.scale *= get_saw_mask_size_multiplier()
	# +3 доп. снаряда только для tear, не для gun/melee
	if not (shot is BaseShot) or shot.fire_sfx_kind != BaseShot.FireSfxKind.TEAR or cult.occupied():
		return
	if randf() >= SAW_MASK_EXTRA_CHANCE:
		return
	call_deferred("_spawn_saw_mask_extras", shot)



func _spawn_saw_mask_extras(source: BaseShot) -> void:
	if not is_instance_valid(source):
		return
	if is_shooting_blocked():
		return
	var parent := source.get_parent()
	var spec := ShotSpec.new(source)
	spec.damage = maxi(1, roundi(float(spec.damage) / SAW_MASK_EXTRA_DMG_DIV))
	spec.atk_range /= SAW_MASK_EXTRA_RANGE_DIV
	var base_angle := source.direction.angle()
	for i in range(3):
		var offset := (float(i) - 1.0) * SAW_MASK_EXTRA_SPREAD_DEG
		var dir := Vector2.RIGHT.rotated(base_angle + deg_to_rad(offset))
		var shot := ShotFactory.create_child(source, spec, dir)
		shot.set_meta("saw_mask_extra", true)
		shot.position = ShotFactory.local_position(parent, global_position + ShotFactory.MUZZLE_OFFSET)
		shot.spawned_spread = false
		ShotFactory.spawn(parent, shot, _finalize_spawned_shot)


func apply_star_fruit_to_shot(shot: BaseShot, stacks: int) -> void:
	ShotFactory.spawn_star_fruit_rays(shot, stacks, _finalize_spawned_shot)

func _process_attacks(delta: float) -> bool:
	var can_attack := not is_shooting_blocked() and shot_scene != null \
		and not DebugMenu.blocks_gameplay_input()
	if cult.occupied():
		_attack_cooldown = 0.0
		_attack_was_held = false
		_opening_shot_direction = Vector2.ZERO
		if trigger.burst > 0:
			trigger.reset(self)
		return false
	if equipment_copies("Reverse_Trigger") > 0:
		_opening_shot_direction = Vector2.ZERO
		_attack_was_held = false
		_attack_cooldown = 0.0
		if not can_attack:
			if shooting:
				trigger.hold_locked(self, delta)
			return false
		return trigger.advance(self, delta, shooting)
	var attack_held := shooting and can_attack
	var attack_started := attack_held and not _attack_was_held
	_attack_cooldown -= delta
	# Время без стрельбы может закончить перезарядку, но не копит залпы.
	if not attack_held or attack_started:
		_attack_cooldown = maxf(_attack_cooldown, 0.0)
	_attack_was_held = attack_held
	if not can_attack:
		_opening_shot_direction = Vector2.ZERO
		return false

	var direction := shot_direction
	var diagonal := direction.x != 0.0 and direction.y != 0.0
	if _opening_shot_direction != Vector2.ZERO:
		_opening_shot_elapsed += delta
		if attack_held:
			_opening_shot_direction = direction
		_attack_cooldown = maxf(_attack_cooldown, 0.0)
		if not diagonal and _opening_shot_elapsed < opening_shot_window:
			return false
		# При коротком нажатии направление сохраняется до конца окна.
		direction = _opening_shot_direction
		_opening_shot_direction = Vector2.ZERO
	elif attack_started and not diagonal and opening_shot_window > 0.0:
		_opening_shot_elapsed = 0.0
		_opening_shot_direction = direction
		return false
	elif not attack_held:
		return false

	var attacks := 0
	while _attack_cooldown <= 0.0 and attacks < MAX_ATTACKS_PER_FRAME:
		fire(direction)
		# fire() пересчитывает задержку с учётом оружия и снаряжения.
		_attack_cooldown += maxf(fire_rate, 0.000001)
		attacks += 1
		if not attack_held or is_shooting_blocked() or shot_scene == null:
			_attack_was_held = false
			_attack_cooldown = maxf(_attack_cooldown, 0.0)
			break
	return attacks > 0

# Сигнал изменения статов
func _refresh_effect_stats() -> void:
	max_hp = int(ST.get_stat(self, "hp"))
	trim_live_hp_to_max()
	move_speed = ST.get_stat(self, "move_speed")
	luck = ST.get_stat(self, "luck")
	magic = ST.get_stat(self, "magic")
	damage = ST.get_stat(self, "damage")
	spread = ST.get_stat(self, "spread")
	atk_range = ST.get_stat(self, "range")
	var previous_interval := fire_rate
	fire_rate = ST.get_stat(self, "fire_rate")
	if previous_interval > 0.0 and not is_equal_approx(previous_interval, fire_rate):
		var interval_ratio := fire_rate / previous_interval
		if _attack_cooldown > 0.0:
			_attack_cooldown *= interval_ratio
		if shot_id == "Solaris":
			SolarisShot.scale_cooldown_for_player(self, interval_ratio)
	_emit_stats_changed()


func _emit_stats_changed() -> void: 
	clamp_necronomicon_red()
	_emit_hp_visual_changed()
	stats_changed.emit(
		ST.get_level(self, &"move_speed_level"), ST.get_level(self, &"luck_level"),
		ST.get_level(self, &"damage_level"), ST.get_level(self, &"spread_level"),
		ST.get_level(self, &"range_level"), ST.get_level(self, &"hit_points_level"),
		ST.get_level(self, &"fire_rate_level"), ST.get_level(self, &"magic_level")
	)
	_emit_bonuses_changed()
	CharacterMedalsManager.try_unlock_john_from_player(self)

func _emit_bonuses_changed() -> void:
	bonuses_changed.emit(
		ST.get_bonus(self, &"hp_bonus"), ST.get_bonus(self, &"speed_bonus"),
		ST.get_bonus(self, &"luck_bonus"), ST.get_bonus(self, &"magic_bonus"),
		ST.get_bonus(self, &"damage_bonus"), ST.get_bonus(self, &"accuracy_bonus"),
		ST.get_bonus(self, &"range_bonus"), ST.get_bonus(self, &"fire_rate_bonus")
	)


func _update_enemy_collision() -> void:
	if not is_alive():
		return
	var mask := FlightBoots.collision_mask_for(self, _base_collision_mask)
	if pass_through_enemies or is_dashing or _revive_pass_through:
		mask = mask & ~ENEMY_COLLISION_BITS
	if is_dashing:
		mask = mask & ~(PROJECTILE_COLLISION_BIT | GAP_COLLISION_BIT)
	if collision_mask != mask:
		collision_mask = mask


func finish_dash(start_position: Vector2) -> void:
	is_dashing = false
	_update_enemy_collision()
	if not is_inside_tree() or not (collision_mask & GAP_COLLISION_BIT):
		return

	var body_shape: CollisionShape2D = $CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = body_shape.shape
	query.transform = body_shape.global_transform
	query.collision_mask = GAP_COLLISION_BIT
	query.exclude = [get_rid()]
	var space := get_world_2d().direct_space_state
	if space.intersect_shape(query, 1).is_empty():
		return

	query.collision_mask = collision_mask & LANDING_TERRAIN_BITS
	query.margin = safe_margin * 0.5
	var shape_origin := query.transform.origin
	var max_distance := global_position.distance_to(start_position)
	var landing := _find_dash_landing(space, query, max_distance)
	global_position = start_position if landing == Vector2.INF else global_position + landing - shape_origin
	velocity = Vector2.ZERO
	reset_physics_interpolation()


func _find_dash_landing(space: PhysicsDirectSpaceState2D, query: PhysicsShapeQueryParameters2D,
		max_distance: float) -> Vector2:
	const RING_STEP := 4.0
	const DIRECTIONS := 48
	var origin := query.transform.origin
	# Check the closest ring first and use the whole collider, including wall clearance.
	for ring in range(1, ceili(max_distance / RING_STEP) + 2):
		var radius := ring * RING_STEP
		var best_distance := INF
		var best_position := Vector2.INF
		for index in DIRECTIONS:
			var direction := Vector2.from_angle(TAU * index / DIRECTIONS)
			query.transform.origin = origin + direction * radius
			if not space.intersect_shape(query, 1).is_empty():
				continue
			var near := radius - RING_STEP
			var far := radius
			for refinement in 5:
				var middle := (near + far) * 0.5
				query.transform.origin = origin + direction * middle
				if space.intersect_shape(query, 1).is_empty():
					far = middle
				else:
					near = middle
			if far < best_distance:
				best_distance = far
				best_position = origin + direction * far
		if best_position != Vector2.INF:
			return best_position
	return Vector2.INF


# камера
func get_combat_room() -> Node2D:
	return _boot_room if is_instance_valid(_boot_room) else null


func set_room(room_root: Node2D) -> void:
	if _boot_room != room_root:
		start_spectating()
		_combat_equip.reset_stillness(self)
		contract.enter(self, room_root)
		cult.clear()
		_room_shot_taken = false
		combat_room_revision += 1
	_boot_room = room_root
	_tumble_motion = Vector2.ZERO
	if room_root == null:
		return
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
	on_ice = GameState.has_level_buf("Ice")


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
	if not is_alive():
		set_collision_mask(0)
		set_movement_locked(false)
		floor_transition_active = false
		return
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
