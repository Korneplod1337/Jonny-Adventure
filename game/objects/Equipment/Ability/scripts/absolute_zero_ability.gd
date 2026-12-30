extends BaseAbility

const MIST := preload("res://game/objects/Equipment/Ability/scripts/absolute_zero_mist.gd")
var _remaining := 0.0
var _lifetime := 3.0
var _mist: Node2D


func _init() -> void:
	ability_id = "AbsoluteZero"
	cooldown_time = 12.0
	fortified_cooldown_time = 8.0


func activate() -> bool:
	var fortified := is_fortified()
	_remaining = 5.0 if fortified else 4.0
	_lifetime = 4.0 if fortified else 3.0
	_leave_mist()
	return true


func _process(delta: float) -> void:
	super(delta)
	if _remaining <= 0.0 or not _is_equipped():
		return
	_remaining = maxf(0.0, _remaining - delta)
	if player.is_alive() and not player.movement_locked:
		_leave_mist()


func _leave_mist() -> void:
	if not is_instance_valid(_mist) or _mist.revision != player.combat_room_revision:
		_mist = MIST.new()
		_mist.setup(player, _lifetime)
		var room: Node = player.get_combat_room()
		(room if room else get_tree().current_scene).add_child(_mist)
	_mist.deposit(player.global_position + Vector2.DOWN * 12.0)
