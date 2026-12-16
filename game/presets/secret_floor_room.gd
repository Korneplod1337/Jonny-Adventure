extends "res://game/presets/RoomScript_enemy.gd"

const TREASURE := preload("res://game/objects/chests/Chest_treasure.tscn")
const TABLE := preload("res://game/objects/chests/shop_table.tscn")
const INTERACTABLE := preload("res://game/interact_tools/Ineractable.tscn")
const TRADES := preload("res://game/presets/secret_floor_trades.gd")

var dungeon: Node
@export_enum("Start", "Boss", "Shop") var room_index := 0
@export var keres := false
@export var wall_hp := 250.0
@export var buff_icons: Dictionary[String, Texture2D] = {}
@export var promotion_icon: Texture2D
@export var merchant_frames: SpriteFrames
@onready var merchant := get_node_or_null("Merchant") as AnimatedSprite2D


func _shape(parent: Node2D, center: Vector2, size: Vector2) -> void:
	var shape := CollisionShape2D.new()
	if parent.name == "CameraBounds":
		shape.name = "CollisionShape2D"
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	shape.shape = rectangle
	shape.position = center
	parent.add_child(shape)


func init_room() -> void:
	spawn_clear_reward = false
	if dungeon == null:
		return
	match room_index:
		0:
			if keres:
				_hidden_alcove(-1)
				_hidden_alcove(1)
		1:
			cache_active_doors()
			if dungeon.extra_floor.cleared:
				for child in get_children():
					if child.is_in_group("Enemy"):
						child.queue_free()
				_room_clear_emitted = true
				super.show_doors()
				return
			hide_doors()
			connect_enemies()
			if enemy_count == 0:
				show_doors()
		2:
			_build_shop()


func show_doors() -> void:
	super.show_doors()
	if room_index != 1 or dungeon.extra_floor.cleared:
		return
	dungeon.extra_floor.cleared = true
	if keres:
		for i in 4:
			var chest := CHEST_BIG.instantiate()
			chest.position = Vector2(150 * (i - 1.5), -70)
			dungeon.mark_secret_reward(chest)
			add_child.call_deferred(chest)
		for i in 2:
			ItemManager.spawn_secret_item(ItemManager.pick_secret_item(0, "heal"), global_position + Vector2(-70 + 140 * i, 75))
	else:
		for i in 2:
			var chest := TREASURE.instantiate()
			chest.guaranteed_loot_tier = 3
			chest.position = Vector2(-130 + 260 * i, 0)
			dungeon.mark_secret_reward(chest)
			add_child.call_deferred(chest)
	var shop: Node = dungeon.rooms[Vector2(2, 0)].scene
	shop.call_deferred("unlock_shop")
	dungeon.save_secret_checkpoint()


func _hidden_alcove(side: int) -> void:
	var alcove := get_node("UpperAlcove" if side < 0 else "LowerAlcove")
	if side in dungeon.extra_floor.walls:
		alcove.queue_free()
		return
	var darkness := alcove.get_node("Darkness") as CanvasItem
	var wall := alcove.get_node("Wall")
	# The wall's _ready() has already initialized its current HP.
	wall.max_hp = wall_hp
	wall.current_hp = wall_hp
	wall.destroyed.connect(func() -> void:
		dungeon.extra_floor.walls.append(side)
		alcove.get_node("WallArt").hide()
		var tween := create_tween()
		tween.tween_property(darkness, "modulate:a", 0.0, 4.0)
		tween.tween_callback(darkness.queue_free)
		for marker in [alcove.get_node("RewardLeft"), alcove.get_node("RewardRight")]:
			ItemManager.spawn_secret_item("lvlup", marker.global_position)
		dungeon.save_secret_checkpoint()
	)


func _build_shop() -> void:
	if merchant_frames != null:
		merchant.sprite_frames = merchant_frames
	merchant.animation_finished.connect(func(): merchant.play("idle"))
	merchant.play("idle")
	if dungeon.extra_floor.cleared:
		unlock_shop()


func unlock_shop() -> void:
	var exit := $SecretExit
	if exit.visible:
		return
	exit.show_hatch()
	if dungeon.extra_floor.shop_offers.is_empty():
		dungeon.extra_floor.shop_offers = TRADES.make_offers(keres,
			not dungeon.extra_floor.took_damage and not dungeon.player.promotion_used)
	for index in dungeon.extra_floor.shop_offers.size():
		var offer: Dictionary = dungeon.extra_floor.shop_offers[index]
		_add_table(index, offer)


func _add_table(index: int, offer: Dictionary) -> void:
	var table := TABLE.instantiate()
	table.name = "SecretTable%d" % index
	table.set_script(null)
	var marker := get_node("Tables/Table%d" % (index + 1)) as Marker2D
	marker.add_child(table)
	if index in dungeon.extra_floor.bought:
		return
	var area := INTERACTABLE.instantiate()
	_shape(area, Vector2(0, 8), Vector2(56, 58))
	if offer.is_empty():
		area.interact_name = "No eligible rewards"
		table.add_child(area)
		return
	var display := Node2D.new()
	display.name = "OfferDisplay"
	display.z_index = 2
	display.scale = Vector2.ONE / table.scale
	table.add_child(display)
	if offer.get("promotion", false):
		_preview(display, promotion_icon, Vector2(0, -25), "★")
	elif offer.has("buff"):
		_preview(display, buff_icons.get(offer.buff), Vector2(0, -25), "+")
	else:
		for i in offer.items.size():
			var row: int = i / 3
			var column: float = (i % 3) - (mini(offer.items.size() - row * 3, 3) - 1) / 2.0
			var preview := ItemManager.make_secret_item_preview(offer.items[i])
			if preview != null:
				preview.position = Vector2(column * 38.0, -25.0 - row * 32.0)
				display.add_child(preview)
				PickupIdleFloat.begin(preview, PickupIdleFloat.ShadowPlacement.BELOW)
	area.interact_name = TRADES.offer_label(offer, keres)
	area.interact = func() -> void:
		if not area.is_interactable:
			return
		var denial := TRADES.purchase_denial(dungeon, offer)
		if not denial.is_empty():
			_show_purchase_denial(area, denial, offer)
			return
		if not TRADES.buy(dungeon, offer, table.global_position):
			return
		area.is_interactable = false
		dungeon.extra_floor.bought.append(index)
		merchant.play("buy")
		display.queue_free()
		area.queue_free()
		dungeon.save_secret_checkpoint()
	table.add_child(area)


func _show_purchase_denial(area: Area2D, denial: String, offer: Dictionary) -> void:
	area.interact_name = denial
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(area):
		area.interact_name = TRADES.offer_label(offer, keres)


func _preview(display: Node2D, texture: Texture2D, point: Vector2, fallback := "") -> void:
	var preview := Node2D.new()
	preview.position = point
	if texture == null:
		# Render the temporary glyph as the visual child so it bobs with its shadow.
		var glyph := Node2D.new()
		glyph.name = "Sprite2D"
		var symbol := Label.new()
		symbol.text = fallback
		symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		symbol.position = Vector2(-9, -15)
		symbol.add_theme_color_override("font_color", Color("#fff2a1"))
		glyph.add_child(symbol)
		preview.add_child(glyph)
	else:
		var sprite := Sprite2D.new()
		sprite.name = "Sprite2D"
		sprite.texture = texture
		var dimensions := texture.get_size()
		sprite.scale *= 28.0 / maxf(dimensions.x, dimensions.y)
		preview.add_child(sprite)
	display.add_child(preview)
	PickupIdleFloat.begin(preview, PickupIdleFloat.ShadowPlacement.BELOW)


static func refresh_trade_effects(owner_dungeon: Node) -> void:
	TRADES.refresh_effects(owner_dungeon)
