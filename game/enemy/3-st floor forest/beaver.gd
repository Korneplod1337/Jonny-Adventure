extends BaseEnemy

const RUN_DURATION := 1.0

@export_group("Hard Stats")
@export var hard_base_hp := 125
@export var hard_move_speed := 125.0
@export var hard_damage := 1

var _running := false


func _ready() -> void:
	super._ready()
	sprite.play(&"idle")


func _apply_level_buffs() -> void:
	base_hp = _scale_hp(hard_base_hp, -25, -50)
	move_speed = _scale_move_speed(hard_move_speed, -10.0, -25.0)
	damage = _scale_damage(hard_damage, 0, 0)
	_apply_cooldown_buff()
	super._apply_level_buffs()


func _on_blind_timer_timeout() -> void:
	super._on_blind_timer_timeout()
	if active and not is_dead:
		enemy_action()


func enemy_action() -> void:
	if not active or is_dead:
		return
	if _running:
		_enter_idle()
		cooldown_timer.start(cooldown_time)
	else:
		_running = true
		deals_melee_damage = true
		sprite.play(&"running")
		cooldown_timer.start(RUN_DURATION)


func _custom_physics(delta: float) -> void:
	if _running:
		_base_move_towards_player(delta)
	else:
		velocity = Vector2.ZERO


func _on_field_view_area_body_exited(body: Node2D) -> void:
	if _another_player_visible(body):
		return
	super._on_field_view_area_body_exited(body)
	if not is_dead and body.is_in_group("player"):
		_enter_idle()


func _enter_idle() -> void:
	_running = false
	deals_melee_damage = false
	velocity = Vector2.ZERO
	sprite.play(&"idle")
