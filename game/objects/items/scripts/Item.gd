extends Area2D
class_name Item
var GS = GameState

@onready var interactable: Area2D = $Interactable
@export var item_icon: Texture2D: set = _set_item_icon  # иконка для инвентаря
var where := 'nowhere'
var player : CharacterBody2D

@export var item_name: String = "" 								# имя при подборе
@export var item_tooltip: String = 	"this is test item" 				# текст для инвентаря
@export var item_tooltip2: String = 	"item test is this secret text" 	# текст для инвентаря продвинутый
@export var item_id: String = 'hpup'
@export var cost: int = 0

@export var effect_power: float = 1
@export var pickup_effect: EffectDefinition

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
	var shown: int = int(round((_base_cost + GS.cost_plus) * GS.cost_multiplier))
	if _base_cost < 1:
		interactable.interact_name = item_name
	else:
		interactable.interact_name = "%s by %s coins" % [item_name, shown]


func _final_price() -> int:
	return int(round((_base_cost + GS.cost_plus) * GS.cost_multiplier))


func _start_idle_float() -> void:
	PickupIdleFloat.begin(self)

func _on_interact():
	player = get_tree().get_first_node_in_group("player")
	if not player:
		print('предмет не видит игрока')
		return
	
	var price := _final_price()
	if GameState.coins >= price and player:
		GameState.add_coins(-price)
		
		apply_effect()
		
		match where:
			'shop':
				StatsManager.add_statistic_progress('shop_loyalty', 1)
				SoundManager.play_buy()
			'armory', 'armor':
				StatsManager.add_statistic_progress('armory_loyalty', 1)
				SoundManager.play_buy()
		StatsManager.add_statistic_progress('items_equipped', 1)
		if AchivStatsRegistry.ITEM_PICKUP_STATS.has(item_id):
			StatsManager.add_statistic_progress(AchivStatsRegistry.ITEM_PICKUP_STATS[item_id], 1)
		var tier := ItemManager.get_item_tier(item_id)
		if tier == 2:
			StatsManager.add_statistic_progress("tier2_items_picked", 1)
		elif tier == 3:
			StatsManager.add_statistic_progress("tier3_items_picked", 1)
		
		# hud
		var hud = get_tree().get_first_node_in_group("HUD")
		hud.add_item(item_icon, item_tooltip, item_tooltip2, item_id)
		ItemManager.mark_picked(item_id, scene_file_path)
		if player.crown_damage_per_item > 0.0:
			player.base_damage += player.crown_damage_per_item
			player.damage = StatManager.get_stat(player, "damage")
			player._emit_stats_changed()
		queue_free()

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
