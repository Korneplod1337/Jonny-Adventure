extends Jonny

const START_HP := 2

signal ability_activated
signal defeated

var chase_active := true


func _init() -> void:
	base_max_hp = START_HP
	start_coins = 1


func _enter_tree() -> void:
	super._enter_tree()
	start_weapon = false
	start_ability = false
	shot_scene = null
	hit_points_level = 1.0
	move_speed_level = 1.0
	luck_level = 1.0
	magic_level = 1.0
	damage_level = 1.0
	spread_level = 1.0
	range_level = 1.0
	fire_rate_level = 1.0


func _ready() -> void:
	super._ready()
	# Keep movement on the physics clock so the renderer can interpolate it.
	set_process(false)


func _apply_selected_skin() -> void:
	pass


func _get_starting_health(capacity: int) -> Dictionary:
	return {"red": capacity, "green": 0, "blue": 0, "black": 0}


func _build_hp_array() -> Array:
	# Black Deal also reduces max HP. Keep the empty heart visible through the ending.
	return _format_hp_array(hp_list, maxi(max_hp, START_HP))


func _physics_process(delta: float) -> void:
	if not chase_active:
		super._process(delta)


func _try_use_ability() -> void:
	if current_ability and current_ability.try_activate():
		ability_activated.emit()


func die() -> void:
	_emit_hp_visual_changed()
	defeated.emit()


func die_in_cutscene() -> void:
	for type in hp_list:
		hp_list[type] = 0
	die()


func play_final_fall() -> void:
	set_physics_process(false)
	play_body("afk_default")
	play_head("down")

	var fall_pivot := Node2D.new()
	add_child(fall_pivot)
	for sprite in get_children():
		if sprite in body_parts or sprite in head_parts:
			sprite.pause()
			sprite.reparent(fall_pivot)

	var fall := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(fall_pivot, "rotation", PI / 2.0, 0.26)
	await fall.finished
