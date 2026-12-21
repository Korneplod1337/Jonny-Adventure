extends SceneTree
## godot --headless --script res://z_mini_games/dance-battle/test_round.gd

const Round := preload("shared/round.gd")
const SONG := preload("main_menu.tres")
const NORMAL_SONG := preload("battle_2.tres")
const LEVELS := [preload("level_1.tres"), preload("level_2.tres"), preload("level_3.tres")]
var rng := RandomNumberGenerator.new()
var double_traps := 0


func _init() -> void:
	rng.seed = 123456
	assert(SONG.grid().size() == 100)
	assert(NORMAL_SONG.grid().size() == 197)
	for level in LEVELS.size():
		var settings: Round.Difficulty = LEVELS[level]
		var song := NORMAL_SONG if level == 1 else SONG
		assert(settings.player_hp == 6 + 2 * level)
		assert(settings.forbidden > 0)
		assert(settings.doubles == (level >= 1))
		assert((settings.release > 0) == (level >= 1))
		assert((settings.hold > 0) == (level == 2))
		assert(song.validate(settings.rival_hp) == "")
		for i in 100:
			_play_perfect(Round.new(song, settings, rng))
	assert(double_traps > 0)
	_judgements()
	print("Dance Battle: 300 generated rounds and judgement checks passed.")
	quit()


func _play_perfect(game: Round) -> void:
	assert(game.hp == game.difficulty.player_hp)
	var empty_run := 0
	var last_trap := false
	var expected := 0
	var failures := 0
	var grid := game.chart.grid()
	var last_rival := grid[grid.bsearch(game.chart.turns[-1] - 0.00001) - 1]
	for t in grid:
		game.advance(t)
		var mask := 0
		var traps := 0
		var actions := 0
		for n in game.notes:
			if n.start != t and n.end != t:
				continue
			assert((mask & (1 << n.lane)) == 0)
			mask |= 1 << n.lane
			actions += 1
			if n.rival:
				failures += int(n.mistake)
				if t == last_rival:
					assert(n.mistake and game.rival_hp == 0)
			elif n.kind == Round.Kind.FORBIDDEN:
				traps += 1
			else:
				game.key(n.lane, n.start == t)
				expected += int(n.end == t)
		assert(actions <= (2 if game.difficulty.doubles else 1))
		empty_run = empty_run + 1 if actions == 0 else 0
		assert(empty_run <= 3)
		assert(not (last_trap and traps > 0 and traps == actions))
		last_trap = traps > 0 and traps == actions
		double_traps += int(traps == 2)
	assert(not game.over)
	game.advance(game.chart.game_end)
	assert(game.won and game.hp == game.difficulty.player_hp and failures == game.difficulty.rival_hp)
	assert(game.counts == [expected, 0, 0] and game.best_combo == expected)


func _judgements() -> void:
	var game := Round.new(SONG, LEVELS[2], rng)
	assert(game._grade(25.25 - 25.2) == Round.Grade.PERFECT)
	assert(game._grade(0.051) == Round.Grade.GOOD)
	assert(game._grade(25.32 - 25.2) == Round.Grade.GOOD)
	assert(game._grade(0.121) == Round.Grade.MISS)
	game.notes.clear()
	game.notes.append(Round.Note.new(0, Round.Kind.RELEASE, 25.2, 25.6, false))
	game.notes.append(Round.Note.new(1, Round.Kind.HOLD, 26.0, 26.4, false))
	game.notes.append(Round.Note.new(2, Round.Kind.FORBIDDEN, 26.8, 26.8, false))
	game.advance(21.0)
	game.key(1, true)
	assert(game.hp == 10.0)
	game.advance(25.0)
	game.key(0, true)
	assert(game.hp == 8.0)
	game.advance(25.3)
	game.key(0, true)
	assert(game.hp == 8.0 and game.counts == [0, 0, 1])
	game.advance(25.6)
	game.key(0, false)
	assert(game.hp == 10.0)
	game.advance(26.0)
	game.key(3, true)
	game.key(1, true)
	game.advance(26.51)
	game.key(1, false)
	assert(game.hp == 8.5 and game.counts == [1, 1, 2])
	game.advance(26.8)
	game.key(2, true)
	assert(game.hp == 4.5)
	game.key(1, true)
	assert(game.hp == 2.5)
	game.key(1, true)
	assert(game.hp == 0.5)
	game.key(1, true)
	assert(game.over and game.hp == 0 and not game.won)
	game.advance(60.0)
	assert(game.time == 26.8)
