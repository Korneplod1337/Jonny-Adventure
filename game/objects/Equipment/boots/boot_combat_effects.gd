class_name BootCombatEffects
extends RefCounted

const GRAVITY := preload("res://game/objects/Equipment/boots/gravity_orb.gd")
const DECAY := preload("res://game/objects/Equipment/boots/decay_boots.gd")

var _gravity_elapsed := 0.0
var _decay_elapsed := 0.0
var _decay_remainders: Dictionary = {}


func advance(player: Node2D, room: Node2D, delta: float) -> void:
	var gravity: int = player.equipment_copies("Gravity_Orb")
	if gravity > 0:
		_gravity_elapsed += delta
		var interval := GRAVITY.interval(gravity)
		if _gravity_elapsed >= interval:
			_gravity_elapsed -= interval
			GRAVITY.launch(player)
	else:
		_gravity_elapsed = 0.0
	var decay: int = player.equipment_copies("Decay_Boots")
	if decay > 0:
		_decay_elapsed += delta
		if _decay_elapsed >= DECAY.INTERVAL:
			_decay_elapsed -= DECAY.INTERVAL
			_decay_room(player, room, DECAY.damage_ratio(decay))
	else:
		_decay_elapsed = 0.0
		_decay_remainders.clear()


func _decay_room(player: Node2D, room: Node2D, ratio: float) -> void:
	if not is_instance_valid(room):
		return
	var remainders := {}
	for enemy in player.get_tree().get_nodes_in_group("Enemy"):
		if enemy.is_in_group("training_target") or not "current_hp" in enemy \
				or enemy.get("is_dead") == true or not room.is_ancestor_of(enemy):
			continue
		var id := enemy.get_instance_id()
		var damage: float = float(enemy.current_hp) * ratio * player.get_outgoing_damage_multiplier() \
			+ float(_decay_remainders.get(id, 0.0))
		var whole := floori(damage)
		remainders[id] = damage - whole
		if whole > 0:
			enemy.hit(whole, true)
	_decay_remainders = remainders
