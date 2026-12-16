extends Base_equip

const WAVE := preload("res://game/combat/combat_effects/gravity_boot_wave.gd")

static func interval(copies: int) -> float:
	return 6.25 / copies

static func launch(player: Node2D) -> void:
	var parent := player.get_tree().current_scene
	if parent == null:
		return
	var wave := WAVE.new()
	var magic := clampf(StatManager.get_stat(player, "magic") / 4.0, 0.0, 1.0)
	wave.max_radius = lerpf(300.0, 600.0, magic)
	wave.damage = roundi(lerpf(0.0, 50.0, magic) * player.get_outgoing_damage_multiplier())
	wave.position = parent.to_local(player.global_position) if parent is Node2D else player.global_position
	parent.add_child(wave)
