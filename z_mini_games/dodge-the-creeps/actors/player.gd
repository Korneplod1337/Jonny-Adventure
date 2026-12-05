extends Area2D
signal hit
signal heal

@export var speed := 400
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var hit_cooldown: Timer = $inTimer
var _active := false
var _life_material := ShaderMaterial.new()

func _ready() -> void:
	_life_material.shader = preload("extra_lives.gdshader")
	sprite.material = _life_material
	hide()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if DebugMenu.blocks_gameplay_input():
		sprite.stop()
		return
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	position += direction * speed * delta
	position = position.clamp(Vector2.ZERO, get_viewport_rect().size)

	if direction == Vector2.ZERO:
		sprite.stop()
	else:
		sprite.play()
	if direction.x != 0.0:
		sprite.animation = &"walk"
		sprite.flip_v = false
		sprite.flip_h = direction.x < 0.0
	elif direction.y != 0.0:
		sprite.animation = &"up"
		sprite.flip_v = direction.y > 0.0


func _on_body_entered(body: Node2D) -> void:
	if not _active or body.is_queued_for_deletion():
		return
	match body.get("type"):
		"enemy":
			if hit_cooldown.is_stopped():
				hit_cooldown.start()
				hit.emit()
		"heal":
			body.queue_free()
			heal.emit()


func _on_hit_cooldown_timeout() -> void:
	for body in get_overlapping_bodies():
		if body.get("type") == "enemy" and not body.is_queued_for_deletion():
			_on_body_entered(body)
			return


func set_extra_lives(count: int) -> void:
	var strength := minf(1.0, 0.2 + (count - 1) * 0.1) if count > 0 else 0.0
	_life_material.set_shader_parameter("strength", strength)


func stop() -> void:
	_active = false
	hit_cooldown.stop()
	sprite.stop()
	set_physics_process(false)


func start(pos: Vector2) -> void:
	position = pos
	reset_physics_interpolation()
	_active = true
	show()
	hit_cooldown.stop()
	set_physics_process(true)
