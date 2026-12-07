class_name WeaponAttack
extends RefCounted

## Один взмах или выстрел вместе со всеми его производными снарядами.
var _killed_enemies: Dictionary[int, bool] = {}


func record_kill(enemy_id: int) -> void:
	if _killed_enemies.has(enemy_id):
		return
	_killed_enemies[enemy_id] = true
	AchievementManager.record_weapon_attack_kills(_killed_enemies.size())
