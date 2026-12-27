extends HBoxContainer

const TRADES := preload("res://game/presets/secret_floor_trades.gd")

@export var buff_icon: Texture2D
@export var debuff_icon: Texture2D


func _ready() -> void:
	_connect_hover($Buffs)
	_connect_hover($Debuffs)


func refresh(state: RefCounted) -> void:
	set_lines([TRADES.status_lines(state, true), TRADES.status_lines(state, false)])


var _lines := [PackedStringArray(), PackedStringArray()]


func snapshot() -> Array:
	return _lines


func set_lines(lines: Array) -> void:
	_lines = lines
	_set_badge($Buffs, "Buffs", "+", buff_icon, lines[0])
	_set_badge($Debuffs, "Debuffs", "−", debuff_icon, lines[1])


func _set_badge(badge: Button, title: String, symbol: String, texture: Texture2D,
		lines: PackedStringArray) -> void:
	badge.visible = not lines.is_empty()
	badge.icon = texture
	badge.text = symbol if texture == null else ""
	var label := badge.get_node("HoverPanel/Label") as Label
	label.text = title + "\n• " + "\n• ".join(lines)


func _connect_hover(badge: Button) -> void:
	var panel := badge.get_node("HoverPanel") as PanelContainer
	badge.mouse_entered.connect(panel.show)
	badge.mouse_exited.connect(panel.hide)
	badge.visibility_changed.connect(func() -> void:
		if not badge.is_visible_in_tree():
			panel.hide()
	)
