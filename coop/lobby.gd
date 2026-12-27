extends CanvasLayer

const FONT := preload("res://Fonts/JonnyAdventureFont2.ttf")
const INK := Color("332455")
const GOLD := Color("fbd537")
const AMBER := Color("e57d20")
var address := LineEdit.new()
var status := Label.new()
var players := HBoxContainer.new()
var portraits := []
var names := []
var box := VBoxContainer.new()
var join_button: Button
var character: Button
var level: Button
var confirm: Button
var launch: Button
var restore: Button
var back: Button


func _ready() -> void:
	hide()
	layer = 30
	var bg := ColorRect.new()
	bg.color = Color("fff536")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	center.add_child(box)
	box.custom_minimum_size.x = 550
	box.add_theme_constant_override("separation", 10)
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 32
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_color("font_disabled_color", "Button", Color("9b732c"))
	theme.set_stylebox("normal", "Button", _style(GOLD, AMBER))
	theme.set_stylebox("disabled", "Button", _style(Color("f3d94b"), Color("d6af36")))
	theme.set_stylebox("hover", "Button", _style(INK, AMBER))
	theme.set_stylebox("pressed", "Button", _style(AMBER, INK))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	box.theme = theme
	var title := Label.new()
	title.text = "Jonny Adventure   /   CO-OP"
	title.add_theme_font_size_override("font_size", 48)
	for label in [title, status]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(label)
	box.add_child(players)
	for i in 2:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		players.add_child(column)
		var portrait := TextureRect.new()
		portrait.custom_minimum_size.y = 90
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		column.add_child(portrait)
		portraits.append(portrait)
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)
		names.append(label)
	address.placeholder_text = "Host IP   /   127.0.0.1"
	address.add_theme_stylebox_override("normal", _style(INK, AMBER))
	address.add_theme_stylebox_override("focus", _style(INK, AMBER))
	address.custom_minimum_size.y = 54
	address.max_length = 45
	address.text_submitted.connect(func(_value): _join())
	box.add_child(address)
	join_button = _button("JOIN", _join)
	character = _button("Choose character & skin", _choose)
	level = _button("", func():
		Coop.change_level(Coop.DIFFICULTIES[(Coop.DIFFICULTIES.find(Coop.difficulty) + 1) % 3]))
	restore = _button("", Coop.toggle_resume)
	confirm = _button("", _confirm)
	launch = _button("START GAME", Coop.start)
	back = _button("Back", _back)
	Coop.changed.connect(refresh)
	if not Coop.status.is_empty():
		var notice := Label.new()
		notice.theme = theme
		notice.text = Coop.status
		notice.position = Vector2(30, 60)
		notice.modulate = INK
		get_parent().get_node("start_menu").add_child(notice)


func _style(bg: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(4)
	style.content_margin_left = 12
	return style


func _button(text: String, fn: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 50
	button.pressed.connect(fn)
	box.add_child(button)
	return button


func open(as_host: bool) -> void:
	get_parent().get_node("start_menu").hide()
	var menu := get_parent().get_node("Char_select_menu")
	menu.update_character_unlocks()
	Coop.configure(menu.characters)
	Coop.status = ""
	show()
	if as_host:
		Coop.host()
	else:
		address.text = Coop.address
	refresh()
	if not as_host:
		address.grab_focus()


func _join() -> void:
	if not Coop.transport:
		Coop.join(address.text.strip_edges())
		refresh()


func _choose() -> void:
	hide()
	get_parent().get_node("Char_select_menu").show()


func _confirm() -> void:
	var slot: Array = Coop.roster[0 if Coop.hosting else 1]
	Coop.select(slot[0], slot[1], not slot[2])


func _back() -> void:
	Coop.leave()
	hide()
	get_parent().get_node("start_menu").show()


func refresh() -> void:
	status.text = Coop.status
	var joined := not Coop.roster.is_empty()
	address.visible = not joined
	join_button.visible = not joined
	join_button.disabled = Coop.transport != null
	for control in [players, character, level, confirm, launch, restore]:
		control.visible = joined
	if not joined:
		return
	for i in Coop.roster.size():
		var slot: Array = Coop.roster[i]
		names[i].text = "P%d   %s\n%s" % [i + 1, slot[0] if slot[0] else "...", "READY" if slot[2] else "..."]
		portraits[i].texture = null
		for entry in get_parent().get_node("Char_select_menu").characters:
			if entry.id == slot[0]:
				portraits[i].texture = entry.portrait_selected if slot[2] else entry.portrait
	level.text = "Difficulty:  " + Coop.difficulty.to_upper()
	level.disabled = not Coop.hosting or Coop.resume
	confirm.text = "Cancel ready" if Coop.roster[0 if Coop.hosting else 1][2] else "Ready"
	confirm.disabled = not Coop.partner
	character.disabled = Coop.resume
	launch.visible = Coop.hosting
	launch.disabled = not (Coop.roster[0][2] and Coop.roster[1][2])
	restore.visible = Coop.hosting and not Coop.checkpoint.is_empty()
	restore.disabled = not Coop.partner
	restore.text = "New run" if Coop.resume else "Continue • Floor %s" % Coop.checkpoint.get("floor", "")
