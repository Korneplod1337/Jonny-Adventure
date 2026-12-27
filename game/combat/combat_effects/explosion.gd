extends Area2D
class_name CombatExplosion

@export var base_collision_radius: float = 15.0
@export var base_damage: float = 15.0
@export var magic_damage_per_point: float = 37.5

var radius: float = 40.0
var weapon_attack: WeaponAttack
## Если >= 0 — фиксированный урон, иначе считается от магии игрока.
var _fixed_damage: float = -1.0
var _damaged: Array[Node] = []

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func setup(explosion_radius: float, fixed_damage: float = -1.0) -> void:
	radius = explosion_radius
	_fixed_damage = fixed_damage


func _ready() -> void:
	var scale_factor := radius / base_collision_radius
	scale = Vector2.ONE * scale_factor

	_sprite.speed_scale = GameState.animated_world_speed
	_sprite.play("default")

	for body in get_overlapping_bodies():
		_damage_body(body)


func _on_body_entered(body: Node2D) -> void:
	_damage_body(body)


func _damage_body(body: Node) -> void:
	if body in _damaged or not _can_damage(body):
		return
	_damaged.append(body)

	var player := weapon_attack.shooter if weapon_attack else null
	var amount: float
	if _fixed_damage >= 0.0:
		amount = _fixed_damage
	else:
		var magic := StatManager.get_stat(player, "magic") if player else 0.0
		amount = base_damage + magic * magic_damage_per_point
	if (weapon_attack != null or _fixed_damage < 0.0) \
			and player != null and player.has_method("get_outgoing_damage_multiplier"):
		amount *= player.get_outgoing_damage_multiplier()
	DamageDealer.apply_damage(body, amount, true, weapon_attack)


func _can_damage(body: Node) -> bool:
	return body != null and body.has_method("hit") and not body.is_in_group("player")


func _on_animation_finished() -> void:
	queue_free()
