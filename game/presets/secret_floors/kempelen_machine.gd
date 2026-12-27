extends Node2D

enum Condition { NORMAL, DAMAGED, CRITICAL, BROKEN }
const PRICES := [0, 2, 4, 6]

var _condition := Condition.NORMAL
var _loaded: PackedScene
var _item_name := ""
var _tier := 0
var _payments := 0
var _returned: Array[String] = []

@onready var _reset: Area2D = $Reset
@onready var _slot: Area2D = $Slot
@onready var _lever: Area2D = $Lever


func _ready() -> void:
	_reset.interact = _reset_machine
	_slot.interact = _insert_or_pay
	_lever.interact = _pull_lever
	_refresh()


func _refresh() -> void:
	$Body.frame = _condition
	$ItemIcon.visible = _loaded != null
	_slot.is_interactable = _condition != Condition.BROKEN
	_reset.is_interactable = _loaded != null
	_lever.is_interactable = _loaded != null
	_slot.interact_name = "Insert random item" if not _loaded else \
		"Duplicate %s — %d coins (x%d)" % [_item_name, PRICES[_tier], _payments]


func _candidates(actor: Node) -> Array[int]:
	var fresh: Array[int] = []
	var repeats: Array[int] = []
	var last: Array[int] = []
	# Index each copy, including unique items. Some shops sell tier-0 heals as tier 1.
	for i in actor.inventory.inventory_pickups.size():
		var entry: Dictionary = actor.inventory.inventory_pickups[i]
		if entry.id in ItemManager.PERMANENT_ITEMS or entry.id in ItemManager.CARD_IDS \
				or entry.tier < 1 or entry.tier > 3 \
				or entry.scene.get_base_dir().get_file() == "tier 0":
			continue
		if entry.id not in _returned:
			fresh.append(i)
		elif entry.id != _returned.back():
			repeats.append(i)
		else:
			last.append(i)
	if not fresh.is_empty():
		return fresh
	return repeats if not repeats.is_empty() else last


func _insert_or_pay(actor: Node) -> void:
	if not _slot.is_interactable or actor.inventory.reroll_active:
		return
	if _loaded:
		var price: int = PRICES[_tier]
		if actor.wallet < price:
			_feedback("Not enough coins — %d coins (x%d)" % [price, _payments])
			return
		actor.change_coins(-price)
		_payments += 1
		SoundManager.play_buy()
		_refresh()
		return

	var choices := _candidates(actor)
	if choices.is_empty():
		_feedback("No eligible items")
		return
	var index: int = choices.pick_random()
	var entry: Dictionary = actor.inventory.inventory_pickups[index]
	var scene := ItemManager.get_item_scene(entry.id, entry.scene)
	if scene == null:
		return
	var dungeon := get_tree().current_scene
	if actor.inventory.remove_item_copy(entry.id) == null:
		return
	actor.inventory.remove_inventory_pickup_at(actor, index)
	var item := scene.instantiate() as Item
	_loaded = scene
	_tier = entry.tier
	_item_name = item.item_name
	$ItemIcon.texture = item.item_icon
	_returned.append(entry.id)
	item.free()
	dungeon.refresh_minimap()
	_refresh()


func _feedback(text: String) -> void:
	_slot.interact_name = text
	$FeedbackTimer.start()


func _reset_machine(actor: Node) -> void:
	if not _reset.is_interactable or actor.inventory.reroll_active:
		return
	_condition += 1
	if _condition != Condition.BROKEN:
		_eject(1)
	_empty()


func _pull_lever(actor: Node) -> void:
	if not _lever.is_interactable or actor.inventory.reroll_active:
		return
	_condition = Condition.BROKEN
	_eject(_payments + 1)
	_empty()
	AchievementManager.unlock_achievement("von_kempelens_machine")


func _empty() -> void:
	_loaded = null
	_payments = 0
	$ItemIcon.texture = null
	_refresh()
	if _condition == Condition.BROKEN:
		SoundManager.play_breaking()


func _eject(count: int) -> void:
	for i in count:
		var item := _loaded.instantiate() as Item
		item.cost = 0
		item.loot_tier = _tier
		item.position = $Outlet.position
		add_child(item)
		item.interactable.is_interactable = false
		var landing: Vector2 = $Landing.position + Vector2(randf_range(-74, 74), randf_range(-24, 24))
		var flight := item.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		flight.tween_property(item, "position", landing, randf_range(0.23, 0.34))
		flight.tween_callback(item.interactable.set.bind("is_interactable", true))
