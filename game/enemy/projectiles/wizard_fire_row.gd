extends Node2D

const FLAME := preload("res://game/enemy/projectiles/WizardFlame.tscn")
const SlowProjectiles := preload("res://game/objects/Equipment/Chest/slow_enemy_projectiles.gd")
const SOLID_MASK := RoomNavigationBaker.WALL_LAYER_MASK | RoomNavigationBaker.OBSTACLE_LAYER_MASK

var direction: Vector2
var spread: float
var speed: float
var max_distance: float
var spacing: float
var hitbox_scale: float
var damage: Vector3i
var caster: Node

var _distance := 0.0
var _sections := 1
var _rays: Dictionary[Area2D, Vector2] = {}


func _ready() -> void:
	_add_flame(direction)


func _physics_process(delta: float) -> void:
	if _distance >= max_distance:
		queue_free()
		return
	var nearest := DungeonManager.nearest_alive(global_position + direction * _distance)
	_distance = minf(max_distance, _distance + speed * SlowProjectiles.speed_multiplier(nearest) * delta)

	# По мере расширения дуги заполняем промежутки, не меняя курс старых огоньков.
	if _distance * spread / _sections >= spacing * 1.5:
		var half := spread * 0.5
		if _sections == 1:
			_add_flame(direction.rotated(-half))
			_add_flame(direction.rotated(half))
		else:
			for i in _sections:
				var angle := -half + spread * (i + 0.5) / _sections
				_add_flame(direction.rotated(angle))
		_sections *= 2
	for flame in _rays:
		flame.position = _rays[flame] * _distance


func _add_flame(ray: Vector2) -> void:
	var offset := ray * _distance
	if _distance > 0.0:
		# Новые огоньки не должны появляться за уже пройденной стеной.
		var query := PhysicsRayQueryParameters2D.create(global_position, global_position + offset, SOLID_MASK)
		query.hit_from_inside = true
		if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
			return
	var flame := FLAME.instantiate() as Area2D
	flame.position = offset
	flame.get_node("CollisionShape2D").scale = Vector2.ONE * hitbox_scale
	flame.body_entered.connect(_on_flame_hit.bind(flame))
	_rays[flame] = ray
	add_child(flame)
	var fire := flame.get_node("AnimatedSprite2D") as AnimatedSprite2D
	fire.rotation = Vector2.UP.angle_to(ray)
	fire.speed_scale = GameState.animated_world_speed
	fire.frame = randi_range(0, fire.sprite_frames.get_frame_count(&"default") - 1)


func _on_flame_hit(body: Node2D, flame: Area2D) -> void:
	if not _rays.erase(flame):
		return
	flame.queue_free()
	if body.is_in_group("player"):
		var attacker := caster if is_instance_valid(caster) else self
		body.take_damage(damage.x, damage.y, damage.z, attacker)
