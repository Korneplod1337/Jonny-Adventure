extends "shared/battle.gd"

const LEVELS := [preload("level_1.tres"), preload("level_2.tres"), preload("level_3.tres")]
const DEFAULT_SKIN := preload("res://game/player/skins/jonny_default.tres")
const WINTER_SKIN := preload("res://game/player/skins/jonny_new_year.tres")
const ARMORY := "res://image/rooms/1-st floor/armory_anim"

## While these are empty, use the level 1 song to test the other mechanics.
@export var level_2_chart: Chart
@export var level_3_chart: Chart
@export_range(0.0, 1.0, 0.05) var background_dim := 0.6
var _first_chart: Chart


func _ready() -> void:
	_first_chart = chart
	var character := DungeonManager.selected_character
	if character.is_empty():
		character = "Jonny"
	var skin := DungeonManager.selected_skin
	if character == "Jonny" and NewYearMode.enabled and (not skin or skin.id == "default"):
		skin = WINTER_SKIN
	if not skin:
		var path := "res://game/player/skins/%s_default.tres" % character.to_lower()
		skin = load(path) if ResourceLoader.exists(path) else DEFAULT_SKIN
	player = _from_skin(skin)
	rival = Dancer.new()
	for i in range(1, 9):
		rival.idle.append(load(ARMORY + "_alt%d.png" % i))
	# Lane order: left, down, up, right.
	for i in [3, 15, 9, 7]:
		rival.poses.append(load(ARMORY + "%d.png" % i))
	super()


func _from_skin(skin: CharacterSkin) -> Dancer:
	var dancer := Dancer.new()
	dancer.zoom = 5
	dancer.mirror_left = true
	var body := skin.get_body_frames()
	var head := skin.get_shot_frames()
	dancer.fps = body.get_animation_speed(&"afk_default")
	for i in body.get_frame_count(&"afk_default"):
		dancer.idle.append(body.get_frame_texture(&"afk_default", i))
	dancer.poses = [
		body.get_frame_texture(&"walk_h", 2), body.get_frame_texture(&"walk_down", 1),
		body.get_frame_texture(&"walk_down", 0), body.get_frame_texture(&"walk_h", 1)
	]
	for direction in [&"left", &"down", &"down", &"right"]:
		dancer.heads.append(head.get_frame_texture(direction, 0))
	return dancer


func start(mode: int) -> void:
	settings = LEVELS[mode]
	chart = [_first_chart, level_2_chart, level_3_chart][mode]
	if not chart:
		chart = _first_chart
	title = ModeMenu.MODE_NAMES[mode]
	super(mode)


func _stage() -> void:
	super()
	if not background:
		return
	# Keep the fireflies on the same pixel grid and palette as the village.
	for i in 6:
		var right := game.player_turn if game else i % 2 == 0
		var x := 133 if right else 27
		var phase := i * 7.3
		var px := x + (i * 13 % 44) - 22 + roundi(2 * sin(_clock + phase))
		var py := 59 - int(fposmod(_clock * 2 + i * 17, 38))
		if sin(_clock * 2 + phase) > 0:
			draw_rect(Rect2(px * 8, py * 8, 8, 8), Color("ffdf80"))
	draw_rect(Rect2(0, 0, 1280, 720), Color(INK, background_dim))


func _input(event: InputEvent) -> void:
	if DebugMenu.blocks_gameplay_input():
		return
	if get_tree().current_scene == self and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_1, KEY_2, KEY_3]:
			start(event.keycode - KEY_1)
			return
	super(event)
