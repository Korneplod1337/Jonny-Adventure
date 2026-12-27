extends Item

var skip_base_price := false
var rand: int = 0
var saved_stat := -1


func _ready() -> void:
	randomize_stat()
	if where == "shop" and not skip_base_price:
		cost += 2
	super()


func refresh_price_label() -> void:
	var shown := _final_price()
	if shown == 0:
		interactable.interact_name = "lvlup"
	else:
		interactable.interact_name = "Take lvlup by %s coins" % shown


func _on_interact(actor: Node) -> void:
	if is_queued_for_deletion() or not actor.is_alive():
		return
	player = actor
	if not player:
		print("предмет не видит игрока")
		return

	var price := _final_price()
	if player.wallet >= price and player:
		player.change_coins(-price)
		apply_item_effect()
		match where:
			"shop":
				StatsManager.add_statistic_progress("shop_loyalty", price)
				SoundManager.play_buy()
			"armory", "armor":
				StatsManager.add_statistic_progress("armory_loyalty", price)
				SoundManager.play_buy()
		StatsManager.add_statistic_progress("items_equipped", 1)
		if AchivStatsRegistry.ITEM_PICKUP_STATS.has(item_id):
			StatsManager.add_statistic_progress(AchivStatsRegistry.ITEM_PICKUP_STATS[item_id], 1)
		player.inventory.mark_picked(item_id)
		queue_free()
		if is_in_group("secret_floor_reward"):
			get_tree().current_scene.save_secret_checkpoint()


func apply_item_effect() -> void:
	match rand:
		0:
			StatManager.upgrade_stat(player, "hp", 1)
			player.heal(1)
		1:
			StatManager.upgrade_stat(player, "luck", 1)
		2:
			StatManager.upgrade_stat(player, "move_speed", 1)
		3:
			StatManager.upgrade_stat(player, "magic", 1)
		4:
			StatManager.upgrade_stat(player, "damage", 1)
		5:
			StatManager.upgrade_stat(player, "fire_rate", 1)
		6:
			StatManager.upgrade_stat(player, "spread", 1)
		7:
			StatManager.upgrade_stat(player, "range", 1)
		_:
			print("apply item effect error (lvlup)")


func randomize_stat() -> void:
	rand = saved_stat if saved_stat >= 0 else randi() % 8
	saved_stat = rand
	$AnimatedSprite2D.frame = rand
