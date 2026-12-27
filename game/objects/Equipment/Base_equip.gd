class_name Base_equip
extends Area2D
var GS = GameState

@onready var interactable: Area2D = $Interactable

@export_enum('chest', 'boots', 'head') var type: String
@export var equip_icon: Texture2D: set = _set_equip_icon  # иконка для инвентаря
@export var equip_id: String = 'test_chest'

signal equip_taken
@export var equip_tooltip: String = "test_chest1" # текст для инвентаря
@export var interact_name: String = "test_chest2"
var cost: int = 0
var _base_cost: int = 0

func _enter_tree() -> void:
	# Survives subclasses that override _ready without super().
	call_deferred("_start_idle_float")


func _ready() -> void:
	interactable.interact = _on_interact
	_base_cost = cost
	refresh_price_label()
	if not GameState.prices_changed.is_connected(refresh_price_label):
		GameState.prices_changed.connect(refresh_price_label)


func _exit_tree() -> void:
	if GameState.prices_changed.is_connected(refresh_price_label):
		GameState.prices_changed.disconnect(refresh_price_label)


func refresh_price_label() -> void:
	var enchant_text := ""
	var shown := _final_price()
	if shown == 0:
		interactable.interact_name = 'Take ' + enchant_text + interact_name
	else:
		interactable.interact_name = 'Take ' + enchant_text \
			+ interact_name + ' by %s coins' % shown


func _final_price() -> int:
	if has_meta(GS.ARMORY_PRICE_SOURCE):
		if cost <= 0:
			return 0
		return GS.armory_price(self, (cost + GS.cost_plus) * GS.cost_multiplier)
	if _base_cost <= 0:
		return 0
	return GS.final_coin_price(roundi((_base_cost + GS.cost_plus) * GS.cost_multiplier))


func _start_idle_float() -> void:
	PickupIdleFloat.begin(self, PickupIdleFloat.ShadowPlacement.BELOW)

func _on_interact(actor: Node):
	if is_queued_for_deletion() or not actor.is_alive() or not DungeonManager.can_receive(actor, equip_id):
		return
	var player = actor
	if not player: 
		print('эквип не видит игрока')
		return
	if type == "head" and (player.SawMask or player.get("saw_mask_active")):
		return
	var price := _final_price()
	if actor.wallet < price:
		return
	GS.pay_for_equipment(self, price, actor)
	var previous_id := str(player.get(type + "_id"))
	if not previous_id.is_empty():
		EquipManager.certain_spawn(previous_id, global_position, null, {}, previous_id != equip_id, player)
	if previous_id != equip_id:
		apply_equip(player)
	queue_free()
	if is_in_group("secret_floor_reward"):
		get_tree().current_scene.save_secret_checkpoint()


func apply_equip(player: Node) -> void:
	equipped_by = player
	var hud = player.hud
	var hud_slot: Node
	match type:
		'chest':
			player.chest_id = equip_id
			hud_slot = hud.ChestSlot if hud else null
		'boots':
			player.boots_id = equip_id
			hud_slot = hud.BootsSlot if hud else null
		'head':
			player.head_id = equip_id
			hud_slot = hud.HeadSlot if hud else null
		_:
			return
	player.update_equipment_visuals()
	equip_taken.emit()
	EquipManager.mark_picked(equip_id)
	if hud_slot:
		hud_slot.set_icon(equip_icon)
		hud_slot.set_tooltip(equip_tooltip)
	effect_on()
	player._refresh_effect_stats()

func _set_equip_icon(new_icon: Texture2D):
	equip_icon = new_icon

var equipped_by: Node


func get_player() -> Node:
	return equipped_by if is_instance_valid(equipped_by) else null


func effect_on() -> void:
	pass
	

func effect_off() -> void:
	pass


func promote_effect(_player: Node) -> void:
	pass


func install_stats(modifiers: Array[StatModifier]) -> void:
	var effect := EffectDefinition.new()
	effect.id = _stat_source()
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	effect.player_stats = modifiers
	get_player().effects.add(effect)


func _stat_source() -> StringName:
	return StringName("equip:" + equip_id)


func remove_stats() -> void:
	var player := get_player()
	if player != null:
		player.effects.remove_source(_stat_source())


func has_promoted_copy() -> bool:
	var player := get_player()
	return player != null and equip_id in player.promoted_equipment.values()
	
