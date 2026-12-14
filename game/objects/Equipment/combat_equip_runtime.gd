class_name CombatEquipRuntime
extends RefCounted

const WAVE_SCRIPT := preload("res://game/combat/combat_effects/gravity_boot_wave.gd")
var _mind_flay_elapsed := 0.0
var _chest_elapsed := 0.0
var _last_chest := ""


func advance(player: Node2D, delta: float) -> void:
	_update_mind_flay(player, delta)
	_update_chest(player, delta)


func _update_mind_flay(player: Node2D, delta: float) -> void:
	if player.head_id != "Mind_Flay":
		_mind_flay_elapsed = 0.0
		return
	var magic_ratio := clampf(StatManager.get_stat(player, "magic") / 4.0, 0.0, 1.0)
	var interval := lerpf(4.0, 1.0, magic_ratio)
	_mind_flay_elapsed += delta
	if _mind_flay_elapsed < interval:
		return
	_mind_flay_elapsed -= interval
	var parent := player.get_tree().current_scene
	if parent == null:
		return
	var wave := WAVE_SCRIPT.new()
	wave.max_radius = lerpf(150.0, 300.0, magic_ratio)
	wave.damage = roundi(lerpf(40.0, 25.0, magic_ratio) * player.get_outgoing_damage_multiplier())
	wave.slow_duration = 0.0
	wave.knockback_distance = 12.0
	wave.wave_color = Color("#d386f5")
	wave.position = parent.to_local(player.global_position) if parent is Node2D else player.global_position
	parent.add_child(wave)


func _update_chest(player: Node2D, delta: float) -> void:
	var chest: String = player.chest_id
	if chest != _last_chest:
		_last_chest = chest
		_chest_elapsed = 0.0
	match chest:
		"Still_Shield":
			if player.now_move_direction.length_squared() > 1.0 or player.hp_list["black"] > 0:
				_chest_elapsed = 0.0
				return
		"Steel_Heart":
			if player.max_hp <= 0:
				_chest_elapsed = 0.0
				return
		_:
			return
	_chest_elapsed += delta
	if _chest_elapsed < 3.0:
		return
	_chest_elapsed -= 3.0
	if chest == "Still_Shield":
		player.heal(0, 0, 0, 1)
	else:
		player.convert_health_to_steel()
