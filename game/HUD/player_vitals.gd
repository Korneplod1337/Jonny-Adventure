extends VBoxContainer

const HEART := preload("res://game/HUD/HeartIcon.tscn")
const TYPES := [&"empty", &"red", &"green", &"blue", &"black", &"special"]
@onready var hearts_row: HBoxContainer = $HpContainersRow
var _hp := PackedByteArray()
var _coins := -1


static func heart_types(slots: Array) -> PackedByteArray:
	var result := PackedByteArray()
	for slot in slots:
		result.append(slot.type)
	return result


func set_health(types: PackedByteArray) -> void:
	if types == _hp:
		return
	_hp = types
	while hearts_row.get_child_count() > types.size():
		hearts_row.get_child(-1).free()
	for i in types.size():
		if i >= hearts_row.get_child_count():
			hearts_row.add_child(HEART.instantiate())
		var sprite: AnimatedSprite2D = hearts_row.get_child(i).get_node("AnimatedSprite2D")
		sprite.animation = TYPES[types[i]] if types[i] < TYPES.size() else &"empty"
		# Jonny._format_hp_array alternates halves across health and shields.
		sprite.frame = i % 2


func highlight_coins() -> void:
	if _coins >= 0:
		set_coins(_coins, true)


func set_coins(amount: int, highlight := false) -> void:
	if amount == _coins and not highlight:
		return
	_coins = amount
	$CoinsContainer/CoinsLabel.text = str(amount)
	$CoinsContainer/MoneyTimer.start()
	$CoinsContainer/CoinsIcon.show()
	$CoinsContainer/CoinsIcon2.hide()


func _dim_coins() -> void:
	$CoinsContainer/CoinsIcon.hide()
	$CoinsContainer/CoinsIcon2.show()
