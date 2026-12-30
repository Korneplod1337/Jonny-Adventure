class_name CombatEquipRuntime
extends RefCounted

const MIND_FLAY := preload("res://game/objects/Equipment/head/mind_flay.gd")
const STILL_SHIELD := preload("res://game/objects/Equipment/Chest/still_shield.gd")
const STEEL_HEART := preload("res://game/objects/Equipment/Chest/steel_heart.gd")
const RUNE := preload("res://game/objects/Equipment/head/stillness_rune.gd")
const BANNER := preload("res://game/objects/Equipment/boots/war_banner.gd")
var rune := StationaryBonus.new()
var banner := StationaryBonus.new()
var drift := preload("res://game/objects/Equipment/boots/curse_gravity_boots.gd").Drift.new()
var _mind_flay_elapsed := 0.0
var _still_elapsed := 0.0
var _steel_elapsed := 0.0


class StationaryBonus:
	var elapsed := 0.0
	var active_copies := 0

	func update(player: Node, item: Script, copies: int, delta: float) -> void:
		if copies == 0:
			if elapsed > 0.0:
				reset(player, item.SOURCE)
			return
		elapsed += delta
		if elapsed + 0.000001 >= item.DELAY and copies != active_copies:
			item.activate(player, copies)
			active_copies = copies

	func reset(player: Node, source: StringName) -> void:
		elapsed = 0.0
		active_copies = 0
		player.effects.remove_source(source)

	func remove_copy(player: Node, item: Script, promoted: bool) -> void:
		if promoted:
			update(player, item, 1, 0.0)
		else:
			reset(player, item.SOURCE)


func reset_stillness(player: Node) -> void:
	rune.reset(player, RUNE.SOURCE)
	banner.reset(player, BANNER.SOURCE)
	_still_elapsed = 0.0


func advance(player: Node2D, delta: float) -> void:
	var still: bool = player.now_move_direction.length_squared() <= 1.0 and player.equipment_copies("Curse_Gravity_Boots") == 0
	rune.update(player, RUNE, player.equipment_copies("Stillness_Rune") if still else 0, delta)
	banner.update(player, BANNER, player.equipment_copies("War_Banner") if still else 0, delta)
	_update_mind_flay(player, delta)
	_update_chest(player, delta, still)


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


func _update_chest(player: Node2D, delta: float, stationary: bool) -> void:
	var still: int = player.equipment_copies("Still_Shield")
	if stationary and still > 0 and STILL_SHIELD.can_restore(player, still):
		_still_elapsed += delta
		if _still_elapsed + 0.000001 >= STILL_SHIELD.INTERVAL:
			_still_elapsed = maxf(0.0, _still_elapsed - STILL_SHIELD.INTERVAL)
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
