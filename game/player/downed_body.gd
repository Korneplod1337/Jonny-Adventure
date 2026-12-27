extends CharacterBody2D

## Separate from the actor: it can be pushed and shot, but cannot activate
## doors, pick up loot, attract enemies or count towards room clearance.
const COIN := preload("res://game/objects/coins/Coin.tscn")
var fallen: CharacterBody2D
var hits_left := 2
var _last_attack: WeaponAttack


func setup(actor: CharacterBody2D) -> void:
	fallen = actor
	collision_layer = 64
	collision_mask = 16 | 32 | 128
	z_index = -9 # BG_floor is at -10.
	var collider := CollisionShape2D.new()
	var shape := CapsuleShape2D.new()
	shape.radius = 17
	shape.height = 72
	collider.shape = shape
	collider.rotation = PI / 2
	add_child(collider)
	var pivot := Node2D.new()
	pivot.scale = actor.scale
	add_child(pivot)
	for sprite in actor.get_children():
		if sprite not in actor.body_parts and sprite not in actor.head_parts:
			continue
		var copy := sprite.duplicate(0) as AnimatedSprite2D
		pivot.add_child(copy)
		copy.pause()
		copy.frame = sprite.frame
		copy.z_index = 0
	var fall := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(pivot, "rotation", PI / 2, 0.26)
	fall.tween_property(pivot, "position:x", -18.0 * actor.scale.y, 0.26)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(fallen) or not fallen.is_downed():
		queue_free()
		return
	for actor in DungeonManager.members:
		if not actor.is_alive():
			continue
		var offset := global_position - actor.global_position
		if offset.length_squared() < 34.0 * 34.0:
			var normal := offset.normalized()
			velocity += normal * maxf(0, actor.velocity.dot(normal)) * 12.0 * delta
	velocity = velocity.limit_length(300.0).move_toward(Vector2.ZERO, 500.0 * delta)
	move_and_slide()
	fallen.global_position = global_position


func hit_by_attack(attack: WeaponAttack, direction: Vector2) -> void:
	if attack == null or attack == _last_attack or not is_instance_valid(attack.shooter):
		return
	if hits_left <= 0 or not is_instance_valid(fallen) or not fallen.is_downed():
		return
	_last_attack = attack
	velocity += direction.normalized() * 100.0
	hits_left -= 1
	if hits_left > 0:
		return
	var coin := COIN.instantiate()
	coin.position = position
	get_parent().call_deferred("add_child", coin)
	fallen.global_position = global_position
	fallen.start_spectating()
