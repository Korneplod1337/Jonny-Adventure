class_name CombatEquipRuntime
extends RefCounted

const MIND_FLAY := preload("res://game/objects/Equipment/head/mind_flay.gd")
const STILL_SHIELD := preload("res://game/objects/Equipment/Chest/still_shield.gd")
const STEEL_HEART := preload("res://game/objects/Equipment/Chest/steel_heart.gd")
var _mind_flay_elapsed := 0.0
var _still_elapsed := 0.0
var _steel_elapsed := 0.0


func advance(player: Node2D, delta: float) -> void:
	_update_mind_flay(player, delta)
	_update_chest(player, delta)


func _update_mind_flay(player: Node2D, delta: float) -> void:
	var copies: int = player.equipment_copies("Mind_Flay")
	if copies == 0:
		_mind_flay_elapsed = 0.0
		return
	var magic_ratio := clampf(StatManager.get_stat(player, "magic") / 4.0, 0.0, 1.0)
	var interval := MIND_FLAY.interval(magic_ratio, copies)
	_mind_flay_elapsed += delta
	if _mind_flay_elapsed < interval:
		return
	_mind_flay_elapsed -= interval
	MIND_FLAY.launch(player, magic_ratio)


func _update_chest(player: Node2D, delta: float) -> void:
	var still: int = player.equipment_copies("Still_Shield")
	if still > 0 and STILL_SHIELD.can_restore(player, still):
		_still_elapsed += delta
		if _still_elapsed >= STILL_SHIELD.INTERVAL:
			_still_elapsed -= STILL_SHIELD.INTERVAL
			player.heal(0, 0, 0, 1)
	else:
		_still_elapsed = 0.0
	var steel: int = player.equipment_copies("Steel_Heart")
	if steel > 0 and player.max_hp > 0:
		_steel_elapsed += delta
		if _steel_elapsed >= STEEL_HEART.INTERVAL:
			_steel_elapsed -= STEEL_HEART.INTERVAL
			for copy in steel:
				player.convert_health_to_steel()
	else:
		_steel_elapsed = 0.0
