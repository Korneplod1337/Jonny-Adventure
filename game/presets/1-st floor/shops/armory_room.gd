extends "res://game/presets/RoomScript.gd"


@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
var loyality = StatsManager.get_stat_display("armory_loyalty")["value"]
var stock_price_multiplier := 1.0
enum DanceDiscount { NONE, EASY, FULL }
var _dance_discount := DanceDiscount.NONE
var _stock_tables: Array[Node] = []

func _ready() -> void:
	var dungeon := get_tree().current_scene
	stock_price_multiplier = DialogDB.Story.stock_multiplier("pepyaka", dungeon)
	print('armory loyality = ', loyality)
	# Initial rooms load before both players restore their gear or equip starting abilities.
	if is_instance_valid(DungeonManager.host_player) and not DungeonManager.host_player.is_inside_tree():
		dungeon.floor_generated.connect(tabels_spawn, CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	else:
		tabels_spawn()
	call_deferred("init_room")
	animated_sprite_2d.animation_finished.connect(_on_sprite_animation_finished)

func tabels_spawn():
	var TableScene = preload("uid://pk82t1kne84x")
	
	var table1 = TableScene.instantiate()
	table1.position = self.position + Vector2(100, 0)
	table1.cost = 3
	table1.loyal_cost = 2
	table1.tier = [1] as Array
	table1.room = 'armory'
	table1.pool = 'armory'
	_add_stock_table(table1)
	
	if loyality > 10:
		var table2 = TableScene.instantiate()
		table2.position = self.position + Vector2(200, 0)
		table2.cost = 10
		table2.loyal_cost = 5
		table2.tier = [1, 2] as Array
		table2.room = 'armory'
		table2.pool = 'armory'
		_add_stock_table(table2)
	
	if loyality > 20:
		var table3 = TableScene.instantiate()
		table3.position = self.position + Vector2(300, 0)
		table3.cost = 13
		table3.loyal_cost = 10
		table3.tier = [1,2] as Array
		table3.room = 'armory'
		table3.pool = 'armory'
		_add_stock_table(table3)
	
	# Reloading the floor where Pepyaka made the promise is still the same visit.
	if GameState.is_dialog_event_completed("pepyaka_special_table") \
			and GameState.trader_story.get("pepyaka_table_promised_at") != DialogDB.Story.visit_id(get_tree().current_scene):
		var table4 = TableScene.instantiate()
		table4.position = self.position + Vector2(0, 0)
		table4.cost = 3
		table4.loyal_cost = 0
		table4.tier = [0] as Array
		table4.room = 'armory'
		table4.pool = 'armory'
		_add_stock_table(table4)
	
	if loyality > 60:
		var table5 = TableScene.instantiate()
		table5.position = self.position + Vector2(400, 0)
		table5.cost = 20
		table5.loyal_cost = 15
		table5.tier = [1,2,3] as Array
		table5.room = 'armory'
		table5.pool = 'armory'
		_add_stock_table(table5)

	if loyality > 80:
		var table6 = TableScene.instantiate()
		table6.position = self.position + Vector2(500, 0)
		table6.cost = 30
		table6.loyal_cost = 25
		table6.tier = [2,3] as Array
		table6.room = 'armory'
		table6.pool = 'armory'
		_add_stock_table(table6)


func _add_stock_table(table: Node) -> void:
	table.armory = self
	_stock_tables.append(table)
	get_tree().current_scene.add_child(table)


func set_stock_price_multiplier(multiplier: float) -> void:
	stock_price_multiplier = multiplier
	GameState.notify_prices_changed()


func apply_dance_discount(price: int) -> int:
	match _dance_discount:
		DanceDiscount.EASY: return maxi(0, price - 2)
		DanceDiscount.FULL: return floori(price * 0.25)
	return price


func reward_dance_win(full: bool) -> void:
	_dance_discount = DanceDiscount.FULL if full else DanceDiscount.EASY
	if full:
		# Shelves spawn stock under the dungeon. Dropped weapons have no price source.
		for pickup in get_tree().current_scene.get_children():
			if pickup is BaseShot_equip and not pickup.is_queued_for_deletion() \
					and pickup.has_meta(GameState.ARMORY_PRICE_SOURCE) \
					and pickup.get_meta(GameState.ARMORY_PRICE_SOURCE) == self:
				pickup.enchant_stock()
	GameState.notify_prices_changed()


var enteredFlag = true
func bounds_body_entered(body: Node2D) -> void:
	if enteredFlag and body.is_in_group('player'):
		print(body, 'entered in armory= ', enteredFlag)
		animated_sprite_2d.animation = 'default'
		animated_sprite_2d.play()
		StatsManager.add_statistic_progress('visited_shops', 1)
		enteredFlag = false
		_prepare_first_visit.call_deferred()


func _prepare_first_visit() -> void:
	# Gear may have changed on the way here. Never refresh the shelves on re-entry.
	for table in _stock_tables:
		if is_instance_valid(table) and not table.is_queued_for_deletion():
			table.reroll_equipped_stock()
	_stock_tables.clear()
	for child in get_parent().get_children():
		_connect_item_signals(child)

func _connect_item_signals(node):
	if node.has_signal("equip_taken"):
		node.equip_taken.connect(_equip_taken_anim)

func _equip_taken_anim():
	animated_sprite_2d.play('buy')
	SoundManager.play_buy()

func _on_sprite_animation_finished()-> void:
	animated_sprite_2d.play('default')
