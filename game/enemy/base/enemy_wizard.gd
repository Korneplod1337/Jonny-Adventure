extends BaseEnemy
class_name EnemyWizard

enum Phase { IDLE, WALK, PREPARE, ATTACK, REST }

@export_group("Hard Stats")
@export var hard_base_hp := 120
@export var hard_move_speed := 100.0
@export var hard_damage := 1

@export_group("Wizard")
@export_range(0.1, 10.0) var walk_time_min := 2.0
@export_range(0.1, 10.0) var walk_time_max := 3.0
@export_range(0.1, 10.0) var prepare_time := 1.0
@export_range(0.1, 10.0) var attack_time := 3.0
@export_range(0.0, 720.0, 1.0, "suffix:°/s") var staff_turn_speed := 90.0
@export_range(0.1, 5.0) var fade_time := 1.0

@onready var staff: Sprite2D = $Staff
@onready var gem: Marker2D = $Staff/Gem

var phase := Phase.IDLE
var _phase_left := 0.0
var _walk_direction := Vector2.ZERO


func _ready() -> void:
	super._ready()
	_enter_idle()


func _apply_level_buffs() -> void:
	base_hp = _scale_hp(hard_base_hp, -20, -40)
	move_speed = _scale_move_speed(hard_move_speed, -10.0, -20.0)
	damage = _scale_damage(hard_damage, 0, 0)
	_apply_cooldown_buff()
	super._apply_level_buffs()


func _on_blind_timer_timeout() -> void:
	if not is_dead and player_in_vision:
		active = true
		_start_walk()


func _on_field_view_area_body_exited(body: Node2D) -> void:
	super._on_field_view_area_body_exited(body)
	if not active and not is_dead:
		_enter_idle()


func _enter_idle() -> void:
	phase = Phase.IDLE
	_phase_left = 0.0
	velocity = Vector2.ZERO
	staff.hide()
	sprite.flip_h = false
	sprite.play(&"idle")


func _start_walk() -> void:
	phase = Phase.WALK
	_phase_left = randf_range(walk_time_min, walk_time_max)
	_pick_walk_direction()


func _pick_walk_direction() -> void:
	# Проверяем путь всей формой тела, в том числе у углов и пропастей.
	var start := randf() * TAU
	for i in 12:
		var direction := Vector2.from_angle(start + i * TAU / 12.0)
		if not test_move(global_transform, direction * 24.0):
			_walk_direction = direction
			sprite.flip_h = direction.x < 0.0
			sprite.play(&"walk")
			return
	_walk_direction = Vector2.ZERO
	sprite.play(&"idle")


func _custom_physics(delta: float) -> void:
	if phase != Phase.WALK:
		velocity = Vector2.ZERO
		return
	var lookahead := _walk_direction * (8.0 + move_speed * delta)
	if _walk_direction.is_zero_approx() or test_move(global_transform, lookahead):
		_pick_walk_direction()
	velocity = _walk_direction * move_speed
	move_and_slide()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_dead or not active:
		return
	if not is_instance_valid(player):
		if phase != Phase.IDLE:
			_enter_idle()
		return

	if phase == Phase.PREPARE or phase == Phase.ATTACK:
		_aim_staff(delta)
	_phase_left -= delta
	if _phase_left > 0.000001:
		if phase == Phase.ATTACK:
			_continue_attack(delta)
		return

	match phase:
		Phase.IDLE, Phase.REST:
			_start_walk()
		Phase.WALK:
			phase = Phase.PREPARE
			_phase_left = prepare_time
			velocity = Vector2.ZERO
			sprite.flip_h = false
			sprite.play(&"prepare", 1.0 / prepare_time)
			staff.rotation = 0.0
			staff.show()
		Phase.PREPARE:
			phase = Phase.ATTACK
			_phase_left = attack_time
			sprite.pause()
			sprite.frame = sprite.sprite_frames.get_frame_count(&"prepare") - 1
			_begin_attack()
		Phase.ATTACK:
			_enter_idle()
			phase = Phase.REST
			_phase_left = cooldown_time


func _aim_staff(delta: float) -> void:
	var target := player.global_position - staff.global_position
	if not target.is_zero_approx():
		# Наклон уже нарисован на текстуре, а начало координат — в центре посоха.
		var desired := target.angle() - gem.position.angle()
		staff.global_rotation = rotate_toward(staff.global_rotation, desired, deg_to_rad(staff_turn_speed) * delta)


func _begin_attack() -> void:
	pass


func _continue_attack(_delta: float) -> void:
	pass


func _play_death_animation() -> void:
	sprite.pause()
	damage_flash_token += 1
	sprite.modulate.a = 1.0
	$FieldViewArea.set_deferred("monitoring", false)
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, fade_time)
	fade.tween_callback(_finish_death)
