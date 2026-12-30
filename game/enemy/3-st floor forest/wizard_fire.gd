extends EnemyWizard

const FireRow := preload("res://game/enemy/projectiles/wizard_fire_row.gd")

@export_group("Fire")
## Полный угол конуса.
@export_range(1.0, 180.0, 1.0, "degrees") var cone_angle := 35.0
@export_range(1.0, 1500.0, 1.0) var fire_range := 200.0
@export_range(1.0, 1500.0, 1.0) var fire_speed := 150.0
@export_range(0.02, 1.0, 0.01) var row_interval := 0.2
@export_range(8.0, 100.0, 1.0) var flame_spacing := 24.0
@export_range(0.1, 1.0, 0.05) var flame_hitbox_scale := 0.6

var _row_time_left := 0.0


func _begin_attack() -> void:
	_emit_row()
	_row_time_left = row_interval


func _continue_attack(delta: float) -> void:
	_row_time_left -= delta
	if _row_time_left <= 0.000001:
		_emit_row()
		_row_time_left += row_interval


func _emit_row() -> void:
	var row := FireRow.new()
	row.top_level = true
	row.position = gem.global_position
	row.direction = staff.global_position.direction_to(gem.global_position)
	row.spread = deg_to_rad(cone_angle)
	row.speed = fire_speed
	row.max_distance = fire_range
	row.spacing = flame_spacing
	row.hitbox_scale = flame_hitbox_scale
	row.damage = get_projectile_damage()
	row.caster = self
	# Ряд остаётся в комнате и после смерти мага.
	get_parent().add_child(row)
