extends StaticBody2D
const COIN_SCENE := preload("res://game/objects/coins/Coin.tscn")
var cost := 0
var loyal_cost := -1
var _stock: Node
var tier :Array = [0]
var pool := 'shop'
var room := 'shop'
var armory: Node
var shop: Node

func _ready() -> void:
	if GameState.has_level_buf("Midas"):
		_replace_with_coin()
		return
	if loyal_cost >= 0:
		if _has_loyalty_achievement():
			cost = loyal_cost
		else:
			AchievementManager.achievement_unlocked.connect(_on_achievement_unlocked)
	match room:
		'shop':
			_stock = ItemManager.spawn(pool, tier, self.global_position + Vector2(0, -25), cost, shop)
		'armory':
			_stock = EquipManager.spawn(pool, tier, self.global_position + Vector2(0, -25), cost, armory)
	# Fixed-price tables override potion and level-up surcharges applied in _ready().
	if loyal_cost >= 0 and is_instance_valid(_stock) and _stock.cost != cost:
		_stock.cost = cost
		_stock.refresh_price_label()


func reroll_equipped_stock() -> void:
	if not is_instance_valid(_stock) or _stock.is_queued_for_deletion() or _stock is Item:
		return
	if EquipManager.is_drop_blocked(_stock.equip_id):
		# The current price includes any loyalty and Tattered Trade discounts.
		var price: int = _stock.cost
		_stock.queue_free()
		_stock = EquipManager.spawn(pool, tier, global_position + Vector2(0, -25), price, armory)


func _has_loyalty_achievement() -> bool:
	return AchievementManager.is_unlocked("armory_loyality" if room == "armory" else "shop_loyality")


func _on_achievement_unlocked(_popup: String) -> void:
	if not _has_loyalty_achievement():
		return
	AchievementManager.achievement_unlocked.disconnect(_on_achievement_unlocked)
	var reduction := cost - loyal_cost
	cost = loyal_cost
	if is_instance_valid(_stock) and not _stock.is_queued_for_deletion():
		# Preserve any flat discount already applied by Tattered Trade.
		_stock.cost = maxi(0, _stock.cost - reduction)
		_stock.refresh_price_label()


func _replace_with_coin() -> void:
	var parent := get_parent()
	var coin := COIN_SCENE.instantiate()
	if parent:
		coin.position = position + Vector2(0, -20)
		parent.call_deferred("add_child", coin)
	else:
		coin.global_position = global_position + Vector2(0, -20)
		get_tree().current_scene.call_deferred("add_child", coin)
	queue_free()
