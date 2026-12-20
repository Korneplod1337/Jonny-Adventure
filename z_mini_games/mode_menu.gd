extends Control
## Only replays use this menu. Quest launches bypass it entirely.

signal selected(mode: int)
signal back

enum ThemeId { DANCE, DODGE, HUNT }

const MODE_NAMES := ["Easy", "Normal", "Full"]
const INKS := [Color("100f25"), Color("152839"), Color("302619")]
const ACCENTS := [Color("58f5e1"), Color.WHITE, Color("ffce66")]

var _buttons: Array[Button] = []
var _last := 0


func setup(theme_id: ThemeId, unlocked: Array[int], face: Font) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dance := theme_id == ThemeId.DANCE
	var ink: Color = INKS[theme_id]
	var accent: Color = ACCENTS[theme_id]
	var radius: int = [0, 32, 6][theme_id]
	var top := 186 if dance else 245
	var width := 288 if dance else 304
	var height := 64
	var gap := 76 if dance else 84
	var font_size: int = [32, 26, 38][theme_id]
	for mode in MODE_NAMES.size():
		var button := Button.new()
		button.name = "Mode%d" % mode
		button.text = MODE_NAMES[mode]
		button.disabled = not unlocked.has(mode)
		button.position = Vector2(640 - width / 2, top + mode * gap)
		button.size = Vector2(width, height)
		button.add_theme_font_override("font", face)
		button.add_theme_font_size_override("font_size", font_size)
		var normal := _style(ink, ink.darkened(0.5), radius, 5)
		var hover := _style(accent, accent.darkened(0.4), radius, 5)
		button.add_theme_stylebox_override("normal", normal)
		button.add_theme_stylebox_override("disabled", _style(ink.lightened(0.12), ink, radius, 2))
		button.add_theme_stylebox_override("hover", hover)
		button.add_theme_stylebox_override("pressed", _style(accent, accent.darkened(0.4), radius, 1))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.add_theme_color_override("font_color", accent)
		for state in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, ink)
		button.add_theme_color_override("font_disabled_color", Color("aba8b1"))
		if button.disabled:
			button.focus_mode = FOCUS_NONE
			button.draw.connect(_lock.bind(button))
		else:
			button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
			button.mouse_entered.connect(button.grab_focus)
			button.focus_entered.connect(button.add_theme_stylebox_override.bind("normal", hover))
			button.focus_exited.connect(button.add_theme_stylebox_override.bind("normal", normal))
			button.pressed.connect(_choose.bind(mode))
		add_child(button)
		_buttons.append(button)
	_last = unlocked.max() if not unlocked.is_empty() else 0
	var exit := Button.new()
	exit.text = "Esc  -  Back"
	exit.flat = true
	exit.focus_mode = FOCUS_NONE
	exit.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	exit.add_theme_font_override("font", face)
	exit.add_theme_font_size_override("font_size", [32, 20, 30][theme_id])
	exit.add_theme_color_override("font_outline_color", ink)
	exit.add_theme_constant_override("outline_size", 6)
	exit.add_theme_color_override("font_hover_color", accent)
	exit.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	exit.position = Vector2(500, 616 if dance else 564)
	exit.size = Vector2(280, 56)
	exit.pressed.connect(func(): back.emit())
	add_child(exit)
	open()


func _style(fill: Color, edge: Color, radius: int, depth: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.border_width_bottom = depth
	style.set_corner_radius_all(radius)
	style.anti_aliasing = radius > 0
	style.expand_margin_top = depth - 5
	style.content_margin_top = 5 - depth
	return style


func _lock(button: Button) -> void:
	var pos := Vector2(button.size.x - 42, 21)
	var tint := button.get_theme_color("font_disabled_color")
	button.draw_rect(Rect2(pos + Vector2(3, 0), Vector2(12, 14)), tint, false, 3)
	button.draw_rect(Rect2(pos + Vector2(0, 8), Vector2(18, 13)), tint)


func open() -> void:
	show()
	if not _buttons[_last].disabled:
		_buttons[_last].grab_focus()


func _choose(mode: int) -> void:
	if not visible or _buttons[mode].disabled or DebugMenu.blocks_gameplay_input():
		return
	_last = mode
	hide()
	selected.emit(mode)
