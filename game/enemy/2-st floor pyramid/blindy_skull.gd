extends EnemyRanger

enum Phase { IDLE, ATTACK, RECOVERY, MOVE }

const DIRECTION_COUNT := 16
const WAIT_CHANCE := 0.25
const RELEASE_FRAME := 2

@export_group("Hard Stats")
@export var hard_base_hp := 70
@export var hard_move_speed := 135.0
@export var hard_projectile_speed := 300.0
@export var hard_projectile_range := 450.0

@export_group("Movement")
@export var move_duration := 0.6

var phase := Phase.IDLE
var _volley_size := 3
var _move_direction := Vector2.ZERO
var _move_time_left := 0.0


func _ready() -> void:
	super._ready()
	sprite.frame_changed.connect(_on_sprite_frame_changed)
	sprite.play(&"idle")


func _apply_level_buffs() -> void:
	base_hp = _scale_hp(hard_base_hp, -10, -20)
	_apply_cooldown_buff()
	_volley_size = int(_apply_difficulty_offset(3, -1, -1))
	move_duration = _apply_difficulty_offset(move_duration, 0.0, 0.2)
	move_speed = _scale_move_speed(hard_move_speed, -15.0, -30.0)
	projectile_damage = _scale_damage(hard_projectile_damage, 0, 0)
	projectile_speed = _apply_difficulty_offset(hard_projectile_speed, -25.0, -50.0)
	projectile_range = _apply_difficulty_offset(hard_projectile_range, -25.0, -50.0)
	super._apply_level_buffs()
	if GameState.has_level_buf("Deathly"):
		projectile_damage *= 2


func _on_field_view_area_body_entered(body: Node2D) -> void:
	if not is_dead and not active and body.is_in_group("player"):
		player_in_vision = true
		active = true
		_start_pause(Phase.IDLE)


func _on_field_view_area_body_exited(body: Node2D) -> void:
	if _another_player_visible(body):
		return
	super._on_field_view_area_body_exited(body)
	if not is_dead and body.is_in_group("player"):
		_start_pause(Phase.IDLE)


func enemy_action() -> void:
	if not active or is_dead:
		return
	match phase:
		Phase.IDLE:
			var roll := randf()
			if roll < WAIT_CHANCE:
				_start_pause(Phase.IDLE)
			elif roll < WAIT_CHANCE + (1.0 - WAIT_CHANCE) * 0.5:
				phase = Phase.ATTACK
				sprite.play(&"attack")
			else:
				_start_move()
		Phase.RECOVERY:
			_start_move()


func _start_pause(next_phase: Phase) -> void:
	phase = next_phase
	velocity = Vector2.ZERO
	sprite.flip_h = false
	sprite.play(&"idle")
	if active:
		cooldown_timer.start()


func _start_move() -> void:
	phase = Phase.MOVE
	_move_time_left = move_duration
	_move_direction = _get_direction(randi_range(0, DIRECTION_COUNT - 1))
	sprite.flip_h = _move_direction.x < -0.01
	sprite.play(&"move")


func _custom_physics(delta: float) -> void:
	if phase != Phase.MOVE:
		return
	velocity = _move_direction * move_speed
	var collision := move_and_collide(velocity * minf(delta, _move_time_left))
	_move_time_left -= delta
	if collision != null or _move_time_left <= 0.0:
		_start_pause(Phase.IDLE)


func _get_direction(index: int) -> Vector2:
	return Vector2.from_angle(TAU * float(index) / DIRECTION_COUNT)


func _on_sprite_frame_changed() -> void:
	if not active or is_dead or phase != Phase.ATTACK \
		or sprite.animation != &"attack" or sprite.frame != RELEASE_FRAME:
		return
	var indices := range(DIRECTION_COUNT)
	indices.shuffle()
	for index in _volley_size:
		shoot_projectile(_get_direction(indices[index]))
	sprite.flip_h = false


func _on_sprite_animation_finished() -> void:
	if phase == Phase.ATTACK and not is_dead and sprite.animation == &"attack":
		_start_pause(Phase.RECOVERY)
	else:
		super._on_sprite_animation_finished()
