class_name WeaponAttack
extends RefCounted

## Один взмах или выстрел вместе со всеми его производными снарядами.
var _killed_enemies: Dictionary[int, bool] = {}
var shooter: Node:
	get:
		# A projectile or a status effect may outlive its owner.
		return shooter if is_instance_valid(shooter) else null
var weapon_id := ""
var damage_multiplier := 1.0
var area_bonus := 0.0
var size_multiplier := 1.0
var pending_repeats := 0
var crystal_echoes: Array[Callable] = []


func record_kill(enemy_id: int) -> void:
	if _killed_enemies.has(enemy_id):
		return
	_killed_enemies[enemy_id] = true
	if weapon_id == "Nunchucks":
		StatsManager.add_statistic_progress("nunchucks_kills", 1)
	AchievementManager.record_weapon_attack_kills(_killed_enemies.size())
