extends Node2D

var direction := Vector2.RIGHT
var damage := 0.0
var speed := 300.0
var remaining := 180.0
var attack: WeaponAttack
var collision_mask := 4 | 16 | 32 | 64
var pulse_radius := 0.0
var pulse_delay := 0.2
var pulse_is_valid: Callable
var visual_size := 1.0


func _ready() -> void:
	z_index = 11
	rotation = direction.angle()
	if pulse_radius > 0.0:
		set_physics_process(false)
		modulate.a = 0.0
		ShotFactory.fade_crystal(self, ShotFactory.CRYSTAL_OPACITY, pulse_delay).finished.connect(
			set_physics_process.bind(true)
		)


func _draw() -> void:
	if pulse_radius > 0.0 and get_child_count() == 0:
		draw_arc(Vector2.ZERO, pulse_radius, 0.0, TAU, 48, Color("#81c5ff"), 3.0, true)
	elif get_child_count() == 0:
		draw_circle(Vector2.ZERO, 12.0 * visual_size, Color("#81c5ff"), true, -1.0, true)
		draw_circle(Vector2(2.0, -2.0) * visual_size, 5.0 * visual_size, Color("#d0ecff"), true, -1.0, true)


func _physics_process(delta: float) -> void:
	if pulse_radius > 0.0:
		_process_pulse()
		return
	var distance := minf(remaining, speed * delta)
	var destination := global_position + direction * distance
	var ray := PhysicsRayQueryParameters2D.create(global_position, destination, collision_mask)
	ray.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		_damage_target(hit.collider as Node)
		queue_free()
		return
	global_position = destination
	remaining -= distance
	if remaining <= 0.0:
		queue_free()


func _process_pulse() -> void:
	set_physics_process(false)
	if pulse_is_valid.is_valid() and pulse_is_valid.call():
		var shape := CircleShape2D.new()
		shape.radius = pulse_radius
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = shape
		query.transform = Transform2D(0.0, global_position)
		query.collision_mask = collision_mask
		var hit_targets := {}
		for hit in get_world_2d().direct_space_state.intersect_shape(query, 64):
			var target := hit.collider as Node
			if not hit_targets.has(target):
				hit_targets[target] = true
				_damage_target(target)
	ShotFactory.fade_crystal(self, 0.0).finished.connect(queue_free)


func _damage_target(target: Node) -> void:
	if target != null:
		DamageDealer.deal_echo_damage(target, damage, attack)
