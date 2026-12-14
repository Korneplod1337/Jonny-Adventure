class_name BootCombatEffects
extends RefCounted

const GRAVITY := "Gravity_Orb"
const TUMBLE := "Tumble_When_Firing"
const EXECUTION := "Finisher_Boots"
const DECAY := "Decay_Boots"
const RANGE_RUNNER := "Range_Runner"
const COINS := "Coin_Boots"
const DOUBLE := "Double_Shots"
const DOUBLE_DELAY := 0.1
const TUMBLE_DISTANCE := 20.0
const GRAVITY_INTERVAL := 6.25
const DECAY_INTERVAL := 1.0
const DECAY_RATIO := 0.03
const WAVE_SCRIPT := preload("res://game/combat/combat_effects/gravity_boot_wave.gd")

var _previous_boots := ""
var _remaining := 0.0
var _decay_remainders: Dictionary = {}


static func coin_chance(luck: float) -> float:
	var luck_ratio := clampf(inverse_lerp(0.1, 2.0, luck), 0.0, 1.0)
	return lerpf(0.10, 0.14, luck_ratio)


func advance(player: Node2D, room: Node2D, delta: float) -> void:
	var boots: String = player.boots_id
	if boots != _previous_boots:
		_previous_boots = boots
		_remaining = GRAVITY_INTERVAL if boots == GRAVITY else DECAY_INTERVAL
		_decay_remainders.clear()
	if boots != GRAVITY and boots != DECAY:
		return
	_remaining -= delta
	if _remaining > 0.0:
		return
	if boots == GRAVITY:
		_remaining += GRAVITY_INTERVAL
		var parent := player.get_tree().current_scene
		if parent == null:
			return
		var wave := WAVE_SCRIPT.new()
		var magic_ratio := clampf(StatManager.get_stat(player, "magic") / 4.0, 0.0, 1.0)
		wave.max_radius = lerpf(300.0, 600.0, magic_ratio)
		wave.damage = roundi(lerpf(0.0, 50.0, magic_ratio) * player.get_outgoing_damage_multiplier())
		wave.position = parent.to_local(player.global_position) if parent is Node2D else player.global_position
		parent.add_child(wave)
	else:
		_remaining += DECAY_INTERVAL
		_decay_room(player, room)


func _decay_room(player: Node2D, room: Node2D) -> void:
	if not is_instance_valid(room):
		return
	var remainders := {}
	for enemy in player.get_tree().get_nodes_in_group("Enemy"):
		if enemy.is_in_group("training_target") or not "current_hp" in enemy \
				or enemy.get("is_dead") == true or not room.is_ancestor_of(enemy):
			continue
		var id := enemy.get_instance_id()
		# HP is integer in the combat system; carry the unspent fraction.
		var damage: float = float(enemy.current_hp) * DECAY_RATIO * player.get_outgoing_damage_multiplier() \
			+ float(_decay_remainders.get(id, 0.0))
		var whole := floori(damage)
		remainders[id] = damage - whole
		if whole > 0:
			enemy.hit(whole, true)
	_decay_remainders = remainders
