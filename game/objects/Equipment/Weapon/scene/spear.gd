extends SwordShot
class_name SpearShot

func _configure_weapon() -> void:
	super()
	extra_reload = 0.9
	self_damage_multiplier = 0.95

func _on_frame_changed() -> void:
	var frame = anim_sprite.frame
	match frame:
		0:
			col_shape.position = Vector2(42+42, 0)
		1: 
			col_shape.position = Vector2(46+42, 0)
		2: 
			col_shape.position = Vector2(50+42, 0)
		3: 
			col_shape.position = Vector2(52+42, 0)
		4: 
			col_shape.position = Vector2(54+42, 0)
		5: 
			col_shape.position = Vector2(48+42, 0)
		6: 
			col_shape.position = Vector2(42+42, 0)


func _on_body_entered(body: Node) -> void:
	if exploded:
		return
	if body.is_in_group("player"):
		return
	if _ricochet_overlap_id != 0 and body.get_instance_id() == _ricochet_overlap_id:
		return
	if body.has_method("hit"):
		if not _is_ricochet_ignored(body):
			_deal_hit(body, _get_final_damage(body))
		_try_ricochet(body)
	else:
		_try_ricochet(body)
	if echo_damage < 0.0:
		StatsManager.add_statistic_progress('bad_spear_kills', 1)
