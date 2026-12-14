## Tattered Trade — снижает цены товаров на этаже при касте в магазине или оружейной.
## При касте в банке снижает цену вклада. CD: этаж.
class_name TatteredTradeAbility
extends BaseAbility

const DISCOUNT := 1


func _init() -> void:
	ability_id = "TatteredTrade"
	cooldown_type = CooldownType.FLOOR


func activate() -> bool:
	var dungeon = player.get_tree().current_scene
	if dungeon == null or not ("rooms" in dungeon) or not ("current_room_pos" in dungeon):
		return true
	if not dungeon.rooms.has(dungeon.current_room_pos):
		return true
	var room = dungeon.rooms[dungeon.current_room_pos]
	match room.type:
		dungeon.RoomType.SHOP, dungeon.RoomType.ARMORY:
			_discount_stock(dungeon)
		dungeon.RoomType.BANK:
			room.scene.discount_deposit(_get_discount())
	return true


func _discount_stock(dungeon: Node) -> void:
	# Shop tables spawn their merchandise directly under the dungeon.
	for pickup in dungeon.get_children():
		var is_shop_item: bool = pickup is Item and pickup.where in ["shop", "armory", "armor"]
		if not (is_shop_item or pickup.has_meta(GameState.ARMORY_PRICE_SOURCE)):
			continue
		if pickup.cost > 0 and not pickup.is_queued_for_deletion():
			pickup.cost = maxi(0, pickup.cost - _get_discount())
			pickup.refresh_price_label()


func _get_discount() -> int:
	return 2 if is_fortified() else DISCOUNT
