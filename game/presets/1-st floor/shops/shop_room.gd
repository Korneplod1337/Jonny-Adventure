extends "res://game/presets/RoomScript.gd"

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
var loyality = StatsManager.get_stat_display("shop_loyalty")["value"]
var stock_price_multiplier := 1.0
var _absent := false

func _ready() -> void:
	call_deferred("init_room")
	var world := get_tree().current_scene
	stock_price_multiplier = DialogDB.Story.stock_multiplier("sherochka", world)
	if DialogDB.Story.is_absent(world):
		_disable_trader()
		animated_sprite_2d.hide()
		# On the departure floor the stock stays free even after a reload.
		if stock_price_multiplier != 0.0:
			return
	tabels_spawn()
	animated_sprite_2d.animation_finished.connect(_on_sprite_animation_finished)


func set_stock_price_multiplier(multiplier: float) -> void:
	stock_price_multiplier = multiplier
	GameState.notify_prices_changed()


func _disable_trader() -> void:
	_absent = true
	$TraderDialog.disable_trader()
	$Sher_bounds/Sher_collision.set_deferred("disabled", true)


func leave_for_machine() -> void:
	_disable_trader()
	var tween := create_tween()
	tween.tween_property(animated_sprite_2d, "modulate:a", 0.0, 1.0)
	tween.tween_callback(animated_sprite_2d.hide)


func _add_stock_table(table: Node) -> void:
	table.shop = self
	get_tree().current_scene.add_child(table)


func tabels_spawn():
	var TableScene = preload("uid://pk82t1kne84x")
	
	var table1 = TableScene.instantiate()
	table1.position = self.position + Vector2(100, 0)
	table1.cost = 2
	table1.tier = [0] as Array[int]
	table1.pool = 'shop'
	_add_stock_table(table1)
	
	if loyality > 10:
		var table2 = TableScene.instantiate()
		table2.position = self.position + Vector2(200, 0)
		table2.cost = 3
		table2.tier = [0, 1] as Array[int]
		table2.pool = 'shop'
		_add_stock_table(table2)
	
	if loyality > 20:
		var table3 = TableScene.instantiate()
		table3.position = self.position + Vector2(300, 0)
		table3.cost = 5
		table3.tier = [0, 1, 2] as Array[int]
		table3.pool = 'shop'
		_add_stock_table(table3)
	
	if loyality > 40:
		var table4 = TableScene.instantiate()
		table4.position = self.position + Vector2(400, 0)
		table4.cost = 12
		table4.loyal_cost = 10
		table4.tier = [1, 2] as Array[int]
		table4.pool = 'shop'
		_add_stock_table(table4)
	
	if loyality > 60:
		var table5 = TableScene.instantiate()
		table5.position = self.position + Vector2(0, 0)
		table5.cost = 2
		table5.loyal_cost = 0
		table5.tier = [0] as Array[int]
		table5.pool = 'shop'
		_add_stock_table(table5)

	if loyality > 80:
		var table6 = TableScene.instantiate()
		table6.position = self.position + Vector2(500, 0)
		table6.cost = 18
		table6.loyal_cost = 15
		table6.tier = [2, 3] as Array[int]
		table6.pool = 'shop'
		_add_stock_table(table6)

var enteredFlag = true
func bounds_body_entered(body: Node2D) -> void:
	if enteredFlag and body.is_in_group('player'):
		print(body, 'entered in shop= ', enteredFlag)
		if not _absent:
			animated_sprite_2d.play()
		StatsManager.add_statistic_progress('visited_shops', 1)
		enteredFlag = false

func _on_sprite_animation_finished()-> void:
	if loyality >= 100:
		animated_sprite_2d.animation = 'love'
