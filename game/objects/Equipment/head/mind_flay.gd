extends Base_equip

const WAVE := preload("res://game/combat/combat_effects/gravity_boot_wave.gd")

static func interval(magic: float, copies: int) -> float:
	return lerpf(4.0, 1.0, magic) / copies

static func launch(player: Node2D, magic: float) -> void:
	var parent := player.get_tree().current_scene
	if parent == null:
		return
	var wave := WAVE.new()
	wave.max_radius = lerpf(150.0, 300.0, magic)
	wave.damage = roundi(lerpf(40.0, 25.0, magic) * player.get_outgoing_damage_multiplier())
	wave.slow_duration = 0.0
	wave.knockback_distance = 20.0
	wave.wave_color = Color("#d386f5")
	wave.position = parent.to_local(player.global_position) if parent is Node2D else player.global_position
	parent.add_child(wave)
