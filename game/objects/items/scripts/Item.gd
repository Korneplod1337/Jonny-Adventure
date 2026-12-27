extends Area2D
class_name Item
var GS = GameState
const PICKUP_EFFECTS := preload("res://game/objects/items/scripts/item_pickup_effects.gd")

@onready var interactable: Area2D = $Interactable
@export var item_icon: Texture2D: set = _set_item_icon  # иконка для инвентаря
var where := 'nowhere'
var shop_room: Node
var loot_tier := -1
var player : CharacterBody2D

@export var item_name: String = "" 								# имя при подборе
@export var item_tooltip: String = 	"this is test item" 				# текст для инвентаря
@export var item_tooltip2: String = 	"item test is this secret text" 	# текст для инвентаря продвинутый
@export var item_id: String = 'hpup'
@export var cost: int = 0

@export var effect_power: float = 1
@export var pickup_effect: EffectDefinition

func _enter_tree() -> void:
	# Survives subclasses that override _ready without super().
	call_deferred("_start_idle_float")


func _ready() -> void:
	interactable.interact = _on_interact
	refresh_price_label()
	if not GameState.prices_changed.is_connected(refresh_price_label):
		GameState.prices_changed.connect(refresh_price_label)


func _exit_tree() -> void:
	if GameState.prices_changed.is_connected(refresh_price_label):
		GameState.prices_changed.disconnect(refresh_price_label)


func refresh_price_label() -> void:
	var shown := _final_price()
	if shown == 0:
		interactable.interact_name = item_name
	else:
		interactable.interact_name = "%s by %s coins" % [item_name, shown]


func _final_price() -> int:
	if cost <= 0:
		return 0
	if has_meta(GS.ARMORY_PRICE_SOURCE):
		return GS.armory_price(self, (cost + GS.cost_plus) * GS.cost_multiplier)
	var mult: float = shop_room.stock_price_multiplier if is_instance_valid(shop_room) else 1.0
	return GS.final_coin_price(roundi((cost + GS.cost_plus) * GS.cost_multiplier * mult))


func _start_idle_float() -> void:
	PickupIdleFloat.begin(self)

func _on_interact(actor: Node):
	if is_queued_for_deletion() or not actor.is_alive():
		return
	player = actor
	if not player:
		print('предмет не видит игрока')
		return
	
	var price := _final_price()
	if player.wallet >= price and can_collect():
		var before := {} if GameState.in_tutorial else PICKUP_EFFECTS.capture(player)
		player.change_coins(-price)
		
		apply_effect()
		
		match where:
			'shop':
				StatsManager.add_statistic_progress('shop_loyalty', price)
				SoundManager.play_buy()
			'armory', 'armor':
				StatsManager.add_statistic_progress('armory_loyalty', price)
				SoundManager.play_buy()
		StatsManager.add_statistic_progress('items_equipped', 1)
		if AchivStatsRegistry.ITEM_PICKUP_STATS.has(item_id):
			StatsManager.add_statistic_progress(AchivStatsRegistry.ITEM_PICKUP_STATS[item_id], 1)
		var tier := get_loot_tier()
		if tier == 2:
			StatsManager.add_statistic_progress("tier2_items_picked", 1)
		elif tier == 3:
			StatsManager.add_statistic_progress("tier3_items_picked", 1)
		
		# hud
		var hud = player.hud
		player.inventory.add_item(item_icon, item_tooltip, item_tooltip2, item_id, scene_file_path)
		player.inventory.mark_picked(item_id, scene_file_path)
		if player.crown_damage_per_item > 0.0:
			player.base_damage += player.crown_damage_per_item
			player.damage = StatManager.get_stat(player, "damage")
			player._emit_stats_changed()
		if not before.is_empty():
			player.inventory.record_inventory_pickup(self, before)
		on_collected(hud)
		queue_free()
		if is_in_group("secret_floor_reward"):
			get_tree().current_scene.save_secret_checkpoint()

func can_collect() -> bool:
	return not is_queued_for_deletion() and not player.inventory.reroll_active and DungeonManager.can_receive(player, item_id)


func get_loot_tier() -> int:
	if loot_tier >= 0:
		return loot_tier
	var registered := ItemManager.get_item_tier(item_id)
	if registered >= 0:
		return registered
	var folder := scene_file_path.get_base_dir().get_file()
	return folder.trim_prefix("tier ").to_int() if folder.begins_with("tier ") else -1


func on_collected(_hud: Node) -> void:
	pass


func _set_item_icon(new_icon: Texture2D) -> void:
	item_icon = new_icon


func apply_effect() -> void:
	apply_item_effect()
	if pickup_effect != null:
		player.effects.add(pickup_effect, StringName(item_id))


func apply_item_effect() -> void:
	if pickup_effect != null:
		return
	StatManager.upgrade_stat(player, 'hp', 1) 
	player.heal(1)


func add_stat_effect(player_stats: Array[StatModifier], launch_stats: Array[StatModifier] = [],
		ranged_only_launch := false) -> void:
	var effect := EffectDefinition.new()
	effect.id = StringName(item_id)
	effect.player_stats = player_stats
	effect.launch_stats = launch_stats
	effect.ranged_only_launch = ranged_only_launch
	player.effects.add(effect)
