extends RefCounted

const Chart := preload("chart.gd")
const Difficulty := preload("difficulty.gd")
enum Kind { TAP, FORBIDDEN, HOLD, RELEASE }
enum Grade { PERFECT, GOOD, MISS }
## Subtracting song timestamps can put an exact boundary a few ulps outside.
const TIME_EPSILON := 0.000000001
const MAX_DOUBLE_CHANCE := 0.8 / 1.5

signal judged(grade: Grade, lane: int, rival: bool)
signal danced(lanes: int, rival: bool)

class Note:
	var lane: int
	var kind: Kind
	var start: float
	var end: float
	var rival: bool
	var mistake := false
	var held := false
	var done := false
	var start_error := 0.0

	func _init(direction: int, type: Kind, time: float, until: float, opponent: bool):
		lane = direction
		kind = type
		start = time
		end = until
		rival = opponent


var chart: Chart
var difficulty: Difficulty
var notes: Array[Note] = []
var hp: float
var rival_hp: int
var combo := 0
var best_combo := 0
var counts := [0, 0, 0]
var time: float
var player_turn := false
var over := false
var won := false
var _first_pending := 0
var _last_move_time := -1.0
var _move_mask := 0


func _init(song: Chart, settings: Difficulty, rng: RandomNumberGenerator):
	chart = song
	difficulty = settings
	hp = settings.player_hp
	rival_hp = settings.rival_hp
	time = chart.intro_start
	_generate(rng)


func _generate(rng: RandomNumberGenerator) -> void:
	var grid := chart.grid()
	var rival_notes: Array[Note] = []
	var reserved: Array[int] = []
	var empty_run := 0
	var last_forbidden := false
	var prev_part := -1
	for i in grid.size():
		var beat := grid[i]
		var part := chart.part_at(beat)
		var first := part != prev_part
		prev_part = part
		if part % 2 == 0:
			var rival := Note.new(rng.randi_range(0, 3), Kind.TAP, beat, beat, true)
			notes.append(rival)
			rival_notes.append(rival)
			continue

		# Endpoints already occupy a lane and one of this beat's two actions.
		var lanes := [0, 1, 2, 3]
		for lane in reserved:
			lanes.erase(lane)
		var endpoints := reserved.size()
		reserved.clear()
		var empty := not first and empty_run < 3 and rng.randf() < (1.0 - difficulty.density) * 0.8
		var actions := 0 if empty else 1
		if not empty and difficulty.doubles and rng.randf() < difficulty.density * MAX_DOUBLE_CHANCE:
			actions = 2
		var new_count := maxi(0, actions - endpoints)
		empty_run = empty_run + 1 if endpoints + new_count == 0 else 0
		var only_forbidden := endpoints == 0 and new_count > 0
		var can_extend := i + 1 < grid.size() and chart.part_at(grid[i + 1]) == part
		for j in new_count:
			var lane: int = lanes.pop_at(rng.randi_range(0, lanes.size() - 1))
			var kind := _random_kind(rng.randf(), can_extend)
			var opening := first and j == 0
			var repeated_trap := last_forbidden and only_forbidden and j == new_count - 1
			if kind == Kind.FORBIDDEN and (opening or repeated_trap):
				kind = Kind.TAP
			only_forbidden = only_forbidden and kind == Kind.FORBIDDEN
			var until := beat
			if kind == Kind.HOLD or kind == Kind.RELEASE:
				reserved.append(lane)
				until = grid[i + 1]
			notes.append(Note.new(lane, kind, beat, until, false))
		last_forbidden = only_forbidden

	# The final mistake is fixed. Sample the other mistakes without replacement.
	rival_notes.pop_back().mistake = true
	for i in rival_hp - 1:
		rival_notes.pop_at(rng.randi_range(0, rival_notes.size() - 1)).mistake = true


func _random_kind(roll: float, can_extend: bool) -> Kind:
	if roll < difficulty.forbidden:
		return Kind.FORBIDDEN
	if can_extend:
		roll -= difficulty.forbidden
		if roll < difficulty.hold:
			return Kind.HOLD
		if roll < difficulty.hold + difficulty.release:
			return Kind.RELEASE
	return Kind.TAP


func advance(position: float) -> void:
	if over:
		return
	time = clampf(position, time, chart.game_end)
	player_turn = chart.part_at(time + chart.good) % 2 == 1
	for i in range(_first_pending, notes.size()):
		var n := notes[i]
		if n.start > time or over:
			break
		if n.done:
			continue
		if n.rival:
			n.done = true
			if n.mistake:
				rival_hp -= 1
				judged.emit(Grade.MISS, n.lane, true)
			else:
				danced.emit(1 << n.lane, true)
				judged.emit(Grade.PERFECT, n.lane, true)
			continue
		var deadline := n.end if n.held or n.kind == Kind.RELEASE else n.start
		if time > deadline + chart.good + TIME_EPSILON:
			n.done = true
			n.held = false
			if n.kind != Kind.FORBIDDEN:
				_score(Grade.MISS, n.lane)
	while _first_pending < notes.size() and notes[_first_pending].done:
		_first_pending += 1
	if time >= chart.game_end:
		over = true
		won = hp > 0 and rival_hp == 0


func key(lane: int, pressed: bool) -> void:
	if over or not player_turn:
		return
	var closest: Note
	var error := INF
	for i in range(_first_pending, notes.size()):
		var n := notes[i]
		if n.start > time + chart.good + TIME_EPSILON:
			break
		if n.rival or n.done or n.lane != lane:
			continue
		if n.held:
			if not pressed:
				n.held = false
				n.done = true
				var accuracy := maxf(n.start_error, absf(time - n.end))
				if accuracy <= chart.good + TIME_EPSILON:
					_move(n.end, lane)
				_score(_grade(accuracy), lane)
			return
		if not pressed:
			continue
		if n.kind == Kind.RELEASE:
			# The leading trail is the only free key-down window.
			if time >= n.start and time < n.end:
				n.held = true
				return
		elif absf(n.start - time) <= chart.good + TIME_EPSILON and absf(n.start - time) < error:
			closest = n
			error = absf(n.start - time)
	if not pressed:
		return
	if not closest:
		_score(Grade.MISS, lane)
		return
	if closest.kind == Kind.HOLD:
		closest.start_error = error
		closest.held = true
		_move(closest.start, lane)
		return
	closest.done = true
	if closest.kind == Kind.FORBIDDEN:
		_score(Grade.MISS, lane, true)
	else:
		_move(closest.start, lane)
		_score(_grade(error), lane)


func _move(beat: float, lane: int) -> void:
	if beat != _last_move_time:
		_last_move_time = beat
		_move_mask = 0
	_move_mask |= 1 << lane
	danced.emit(_move_mask, false)


func _grade(error: float) -> Grade:
	if error > chart.good + TIME_EPSILON:
		return Grade.MISS
	return Grade.PERFECT if error <= chart.perfect + TIME_EPSILON else Grade.GOOD


func _score(grade: Grade, lane: int, trap := false) -> void:
	counts[grade] += 1
	combo = 0 if grade == Grade.MISS else combo + 1
	best_combo = maxi(best_combo, combo)
	var change: float = [2.0, 0.5, -4.0 if trap else -2.0][grade]
	hp = clampf(hp + change, 0.0, difficulty.player_hp)
	over = hp <= 0.0
	judged.emit(grade, lane, false)
