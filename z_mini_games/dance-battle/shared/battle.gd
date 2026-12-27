extends Control

signal finished(won: bool)

const Round := preload("round.gd")
const Chart := preload("chart.gd")
const Difficulty := preload("difficulty.gd")
const Dancer := preload("dancer.gd")
const ModeMenu := preload("../../mode_menu.gd")
var RECORD_PATH := Coop.profile("user://dance_records.cfg")
const ACTIONS := [&"fire_left", &"fire_down", &"fire_up", &"fire_right"]
const DANCE_KEYS := [KEY_D, KEY_F, KEY_J, KEY_K]
const CYAN := Color("58f5e1")
const GOLD := Color("ffb456")
const PINK := Color("ff5777")
const INK := Color("100f25")
const WHITE := Color("fffaec")
const HIT := 555.0
const BASE_SPEED := 300.0 # Pixels per second at 1x.
const LANES := [496.0, 592.0, 688.0, 784.0]
const ARROW := [Vector2(0,-29), Vector2(29,0), Vector2(12,0), Vector2(12,24),
		Vector2(-12,24), Vector2(-12,0), Vector2(-29,0)]
const ANGLES := [-PI / 2, PI, 0, PI / 2]
const LOSS_TIME := 1.5
const VICTORY_FADE := 0.5
const VICTORY_LABELS := ["good", "nice", "PERFECT"]
const VICTORY_COLORS := [CYAN, Color("edaaff"), GOLD]

@export var chart: Chart
@export var settings: Difficulty
@export var background: Texture2D
@export var font: Font
@export var player: Dancer
@export var rival: Dancer
@export var player_name := "Jonny"
@export var rival_name := "RIVAL"
@export var title := "DANCE BATTLE"

var game: Round
var music := AudioStreamPlayer.new()
var _rng := RandomNumberGenerator.new()
var _flash := [0.0, 0.0, 0.0, 0.0]
var _flash_color := [CYAN, CYAN, CYAN, CYAN]
var _grade := -1
var _grade_time := 0.0
var _clock := 0.0
var _ending := 0.0
var _result := false
var _pulse := 0.0
var _shown_hp: float
var _speed: float
var _latency: float
var _mode := 0
var _menu: ModeMenu
var _best_combo := 0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Keep pixel font settings local to this game.
	var pixel_font := font.duplicate() as FontFile
	pixel_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	pixel_font.hinting = TextServer.HINTING_NONE
	pixel_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font = pixel_font
	add_child(music)
	var records := ConfigFile.new()
	if records.load(RECORD_PATH) == OK:
		_best_combo = maxi(0, int(records.get_value("player", "best_combo", 0)))
	if get_tree().current_scene == self:
		show_menu([0, 1, 2])


func show_menu(unlocked: Array[int]) -> void:
	_menu = ModeMenu.new()
	add_child(_menu)
	_menu.selected.connect(start)
	_menu.back.connect(cancel)
	_menu.setup(ModeMenu.ThemeId.DANCE, unlocked, font)


func _save_record() -> void:
	if not game or game.best_combo <= _best_combo:
		return
	var records := ConfigFile.new()
	records.set_value("player", "best_combo", game.best_combo)
	if records.save(RECORD_PATH) == OK:
		_best_combo = game.best_combo
	else:
		push_warning("Could not save dance combo.")


func _exit_tree() -> void:
	_save_record()
	music.stop()


func start(mode: int) -> void:
	_save_record()
	if _menu:
		_menu.hide()
	_mode = mode
	var problem := chart.validate(settings.rival_hp)
	if not problem.is_empty():
		push_error(problem)
		cancel.call_deferred()
		return
	game = Round.new(chart, settings, _rng)
	game.judged.connect(_judge)
	game.danced.connect(_dance)
	_grade = -1
	_grade_time = 0
	_flash.fill(0.0)
	_ending = 0
	_clock = 0
	_result = false
	_shown_hp = game.hp
	_speed = BASE_SPEED * settings.speed
	player.update(2.0)
	rival.update(2.0)
	music.stop()
	music.stream = chart.music
	music.pitch_scale = 1.0
	music.volume_db = -40.0
	_latency = AudioServer.get_output_latency()
	music.play(chart.intro_start)


func _dance(mask: int, opponent: bool) -> void:
	(rival if opponent else player).move(mask)


func _judge(grade: int, lane: int, opponent: bool) -> void:
	_flash[lane] = 0.24
	_flash_color[lane] = PINK if grade == Round.Grade.MISS else (GOLD if opponent else CYAN)
	if grade == Round.Grade.MISS:
		(rival if opponent else player).miss()
	if not opponent or grade == Round.Grade.MISS:
		_grade = grade
		_grade_time = 0.46


func _sync() -> void:
	if not music.playing:
		game.advance(chart.game_end)
		return
	var audible := music.get_playback_position() + AudioServer.get_time_since_last_mix() - _latency
	game.advance(audible)


func _process(delta: float) -> void:
	if _result or (not game and not _menu):
		return
	_clock += delta
	if not game:
		queue_redraw()
		return
	player.update(delta)
	rival.update(delta)
	for lane in 4:
		_flash[lane] = maxf(0, _flash[lane] - delta)
	_grade_time = maxf(0, _grade_time - delta)
	if not game.over:
		_sync()
		music.volume_linear = minf(1, (game.time - chart.intro_start) / 0.35)
		_pulse = pow(1.0 - fposmod((game.time - chart.beat_origin) * chart.bpm / 60.0, 1.0), 3)
	else:
		_ending += delta
		var progress := minf(1, _ending / maxf(0.01, chart.fade_out if game.won else LOSS_TIME))
		if not game.won:
			music.pitch_scale = maxf(0.05, pow(1.0 - progress, 1.6))
		music.volume_linear = (1.0 - progress) ** 2
		_pulse = 0
		if progress >= 1:
			music.stop()
			_save_record()
			_result = true
	_shown_hp = move_toward(_shown_hp, game.hp, delta * 14)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	var code: Key = event.keycode if event is InputEventKey and event.pressed else KEY_NONE
	if code == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		cancel()
		return
	if not game:
		return
	if code == KEY_R or _result and code in [KEY_ENTER, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		if code == KEY_R or _menu:
			start(_mode)
		else:
			finished.emit(game.won)
		return
	var lane := -1
	if event is InputEventKey:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		lane = DANCE_KEYS.find(key)
	if lane == -1:
		for i in ACTIONS.size():
			if event.is_action_pressed(ACTIONS[i]) or event.is_action_released(ACTIONS[i]):
				lane = i
				break
	if lane == -1:
		return
	get_viewport().set_input_as_handled()
	if not game.over:
		_sync()
		game.key(lane, event.is_pressed() if event is InputEventKey else event.is_action_pressed(ACTIONS[lane]))


func cancel() -> void:
	music.stop()
	if _menu and game:
		_save_record()
		game = null
		_result = false
		_pulse = 0.0
		player.update(2.0)
		rival.update(2.0)
		_menu.open()
		queue_redraw()
	elif get_tree().current_scene == self:
		get_tree().quit()
	else:
		finished.emit(game != null and game.won)


func _draw() -> void:
	if not game and not _menu:
		return
	_stage()
	rival.paint(self, Vector2(215, 511), _clock, _pulse, not game or not game.player_turn, game != null and game.rival_hp == 0)
	player.paint(self, Vector2(1065, 511), _clock, _pulse, not game or game.player_turn, game != null and game.hp <= 0)
	_highway()
	_text(rival_name, 215, 62, 64, GOLD)
	_text(player_name, 1065, 62, 64, CYAN)
	if not game:
		_text("Dance", 640, 77, 64)
		_text("Battle", 640, 144, 64, GOLD)
		_text("Best combo: x%d" % _best_combo, 640, 467, 32, GOLD)
		return
	_hud()
	if game.won:
		# Fade in over the last half-second of the music, including on longer outros.
		var duration := maxf(0.01, chart.fade_out)
		_results(smoothstep(maxf(0.0, duration - VICTORY_FADE), duration, _ending))
	elif _result:
		_results(1.0)


func _text(value: String, x: float, y: float, size_px: int, color: Color = WHITE) -> void:
	var pos := Vector2(roundf(x - font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x / 2), y)
	draw_string_outline(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 6, Color(INK, color.a))
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)


func _stage() -> void:
	if background:
		draw_texture_rect(background, Rect2(0, 0, 1280, 720), false)
		return
	# Standalone stage, also used when no custom background is assigned.
	for i in 32:
		draw_rect(Rect2(0, i * 16, 1280, 16), Color("171332").lerp(Color("64385e"), i / 32.0))
	for i in 85:
		var star := Vector2((i * 331) % 1280, 130 + (i * 73) % 278)
		draw_rect(Rect2(star, Vector2.ONE * (2 + i % 3)), Color(1, 0.82, 0.65, 0.25 + 0.3 * sin(i + _clock)))
	for i in 40:
		var h := 40.0 + 92 * absf(sin(i * 3.9))
		draw_rect(Rect2(i * 32, 500 - h, 32, h), Color("261c44"))
		for j in 3:
			draw_rect(Rect2(i * 32 + 8, 510 - h + 14 * j, 8, 5), Color("563361"))
	draw_rect(Rect2(0, 496, 1280, 224), INK)
	for i in range(-16, 17):
		draw_line(Vector2(640 + i * 42, 496), Vector2(640 + i * 100, 720), Color("332856"), 2)
	for y in [496, 520, 555, 605, 681]:
		draw_line(Vector2(0, y), Vector2(1280, y), Color("372c58"), 3)
	for side in 2:
		var x := 215.0 if side == 0 else 1065.0
		var tint := GOLD if side == 0 else CYAN
		var active := not game or game.player_turn == (side == 1)
		var lamp := x + sin(_clock * 1.6) * 70
		draw_colored_polygon(PackedVector2Array([Vector2(lamp - 20, 0), Vector2(lamp + 20, 0),
			Vector2(x + 170, 508), Vector2(x - 170, 508)]), Color(tint, 0.12 + _pulse * 0.06 if active else 0.035))
		draw_set_transform(Vector2(x, 512), 0, Vector2(1, 0.18))
		draw_circle(Vector2.ZERO, 171, Color(tint, 0.22 if active else 0.09))
		draw_circle(Vector2.ZERO, 171, tint.darkened(0.2 if active else 0.6), false, 5)
		draw_circle(Vector2.ZERO, 96, Color(INK, 0.56))
		draw_set_transform(Vector2.ZERO)
		for i in 21:
			var bars := int((1.0 + sin(i * 0.8 + _clock * 6)) + _pulse * 2)
			for j in bars + 1:
				draw_rect(Rect2(x - 166 + i * 16, 674 - 8 * j, 12, 5), Color(tint, 0.45 if active else 0.15))


func _highway() -> void:
	draw_rect(Rect2(430, 0, 420, 689), INK)
	var accent := CYAN if not game or game.player_turn else GOLD
	for x in [433, 843]:
		var edge := GOLD if not game and x == 433 else accent
		draw_rect(Rect2(x, 0, 4, 688), edge.darkened(0.32))
	for lane in 4:
		var x: float = LANES[lane]
		draw_rect(Rect2(x - 46, 0, 92, HIT + 43), Color("1e1c39") if lane % 2 else Color("232141"))
		var pad := Rect2(x - 41, HIT - 41, 82, 82)
		draw_rect(pad, INK)
		var tint := GOLD if not game and lane < 2 else accent
		draw_rect(pad, tint.darkened(0.35), false, 3)
		_arrow(lane, HIT, Color("615e7d") if game else tint, 0.0, false)
	if not game:
		return
	for note in game.notes:
		if note.done:
			continue
		var y := HIT - (note.start - game.time) * _speed
		if y < -40:
			break
		_note(note, y)
	for lane in 4:
		var f: float = _flash[lane] / 0.24
		if f > 0:
			var color: Color = _flash_color[lane]
			var pad := Rect2(LANES[lane] - 41, HIT - 41, 82, 82)
			draw_rect(pad, Color(color, f * 0.55))
			draw_rect(pad.grow((1 - f) * 9), Color(color, f), false, 4)
			for j in 6:
				var pos := pad.get_center() + Vector2.from_angle(j * TAU / 6) * (80 - f * 44)
				draw_rect(Rect2(pos, Vector2.ONE * 6), Color(color, f))


func _note(n: Round.Note, y: float) -> void:
	var color := GOLD if n.rival else CYAN
	var drop := _ending * 140 + 820 * _ending * _ending
	var angle := _ending * (4 if n.lane % 2 else -4)
	var x: float = LANES[n.lane]
	if n.kind == Round.Kind.HOLD or n.kind == Round.Kind.RELEASE:
		var tail := HIT - (n.end - game.time) * _speed
		var bottom := minf(y, HIT)
		var release := n.kind == Round.Kind.RELEASE
		color = Color("edaaff") if release else Color("7dcfff")
		if n.held:
			color = WHITE
		if tail < bottom:
			draw_rect(Rect2(x - 13, tail + drop, 26, bottom - tail), Color(color, 0.38))
			for dx in [-13, 10]:
				draw_rect(Rect2(x + dx, tail + drop, 3, bottom - tail), color)
		if release:
			if tail >= -40:
				_arrow(n.lane, tail + drop, color, angle, true)
			if n.held:
				draw_circle(Vector2(x, HIT + drop), 34, color, false, 4)
			return
		draw_rect(Rect2(x - 21, tail - 6 + drop, 42, 12), color)
		y = bottom
	if n.kind == Round.Kind.FORBIDDEN:
		color = PINK
	_arrow(n.lane, y + drop, color, angle, false)
	if n.kind == Round.Kind.FORBIDDEN:
		# Stay inside the shaft and tip, keeping the slash facing / in every lane.
		var diagonal := Vector2(1, -1) if n.lane in [1, 2] else Vector2(-1, -1)
		draw_set_transform(Vector2(x, y + drop), ANGLES[n.lane] + angle)
		draw_line(-diagonal * 9, diagonal * 11, INK, 7)
		draw_set_transform(Vector2.ZERO)


func _arrow(lane: int, y: float, color: Color, spin: float, hollow: bool) -> void:
	for layer in 3:
		var scale: float = [1.22, 1.06, 0.70][layer]
		draw_set_transform(Vector2(LANES[lane], y), ANGLES[lane] + spin, Vector2.ONE * scale)
		var fill: Color = [INK, color, INK if hollow else color.lightened(0.32)][layer]
		draw_colored_polygon(PackedVector2Array(ARROW), fill)
	draw_set_transform(Vector2.ZERO)


func _hud() -> void:
	for i in settings.rival_hp:
		var center := Vector2(215 + (i - (settings.rival_hp - 1) / 2.0) * 44, 99)
		var heart := PINK if i < game.rival_hp else Color("493951")
		for row in 7:
			var width: int = [3, 4, 4, 4, 3, 2, 1][row] * 4
			draw_rect(Rect2(center.x - width, center.y - 14 + row * 4, width * 2, 4), heart)
		draw_rect(Rect2(center.x - 4, center.y - 14, 8, 4), INK)
		draw_rect(Rect2(center.x - 11, center.y - 9, 6, 4), Color(WHITE, 0.6))
	draw_rect(Rect2(924, 83, 282, 29), INK)
	draw_rect(Rect2(929, 88, 272, 19), Color("493951"))
	var hp_color := CYAN if game.hp > 2 else PINK.lightened(_pulse * 0.5)
	var fill_width := 272.0 * _shown_hp / settings.player_hp
	draw_rect(Rect2(929, 88, fill_width, 19), hp_color)
	draw_rect(Rect2(929, 88, fill_width, 5), hp_color.lightened(0.5))
	var progress := clampf((game.time - chart.turns[0]) / (chart.game_end - chart.turns[0]), 0, 1)
	draw_rect(Rect2(40, 693, 1200, 10), INK)
	draw_rect(Rect2(40, 693, 1200 * progress, 10), CYAN)
	for boundary in chart.turns:
		var fraction := (boundary - chart.turns[0]) / (chart.game_end - chart.turns[0])
		draw_rect(Rect2(40 + fraction * 1200, 691, 4, 14), WHITE)
	var left := ceili((chart.game_end - maxf(game.time, chart.turns[0])))
	_text("%02d:%02d" % [left / 60, left % 60], 215, 630, 32)
	_text(title, 1065, 630, 32)
	var countdown := (chart.turns[0] - game.time) / (chart.turns[0] - chart.intro_start)
	if countdown > 0:
		_text(str(ceili(countdown * 3)), 640, 388, 128)
	if not game.over:
		var side := 1065 if game.player_turn else 215
		_text("Your turn" if game.player_turn else "Watch", side, 582, 32, CYAN if game.player_turn else GOLD)
		if not game.player_turn:
			var next := chart.part_at(game.time) + 1
			if next % 2 == 1 and chart.turns[next] - game.time < 1.25:
				_text("Get ready", 1065, 582, 32, CYAN)
	if _grade_time > 0:
		_text(["Perfect", "Good", "Miss"][_grade], 640, 640, 32, [CYAN, GOLD, PINK][_grade])
	if game.combo > 0:
		_text("Combo x%d" % game.combo, 640, 674, 32)


func _victory_tier() -> int:
	var misses: int = game.counts[Round.Grade.MISS]
	if misses == 0:
		return 2
	return 1 if misses <= 8 else 0


func _results(alpha: float) -> void:
	if alpha <= 0.0:
		return
	draw_rect(Rect2(0, 0, 1280, 720), Color(INK, 0.78 * alpha))
	var panel := Rect2(330, 125, 620, 470)
	var tier := _victory_tier()
	var accent := Color(VICTORY_COLORS[tier] if game.won else PINK, alpha)
	var white := Color(WHITE, alpha)
	if game.won:
		panel = panel.grow_individual(0, 40, 0, 40)
	draw_rect(panel, Color(INK, alpha))
	draw_rect(panel, accent, false, 5)
	if game.won:
		_text(VICTORY_LABELS[tier], 640, 155, 64, accent)
		for side: int in [-1, 1]:
			for i in tier + 1:
				var x := 640 + side * ((150 if tier == 2 else 90) + 35 * i)
				var unit := 4 - i
				for row in 7:
					var width: int = [1, 1, 3, 7, 3, 1, 1][row] * unit
					draw_rect(Rect2(x - floori(width / 2.0), 138 + (row - 3) * unit, width, unit), accent)
		_text("Victory", 640, 231, 64, white)
	else:
		_text("Defeat", 640, 218, 64, accent)
	var offset := 22 if game.won else 0
	for i in 4:
		var y := 291 + offset + i * 50
		_text(["Perfect", "Good", "Miss", "Best combo"][i], 540, y, 32, Color([CYAN, GOLD, PINK, WHITE][i], alpha))
		_text(str(game.counts[i] if i < 3 else game.best_combo), 825, y, 32, white)
	_text("Enter  -  Retry" if _menu else "Enter  -  Continue", 640, 521 + offset, 32, white)
	_text("Esc  -  Menu" if _menu else "R  -  Retry", 640, 560 + offset, 32, Color(GOLD, alpha))
