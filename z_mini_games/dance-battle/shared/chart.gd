extends Resource

## All positions are seconds in the original audio, including the intro.
@export var music: AudioStream
@export var intro_start := 18.0
@export var game_end := 60.0
@export var fade_out := 2.0
@export_range(30, 300, 0.01) var bpm := 150.0
@export_range(1, 4) var steps_per_beat := 1
@export var beat_origin := 20.0
## Alternating turns: rival, player, ..., player. Use an even number of entries.
@export var turns := PackedFloat64Array([20.0, 24.8, 40.0, 47.6])
## Optional complete custom grid, in ascending order. Empty uses the BPM grid.
@export var step_times := PackedFloat64Array()
@export_range(0.01, 0.15, 0.001) var perfect := 0.050
@export_range(0.05, 0.25, 0.001) var good := 0.120


func grid() -> PackedFloat64Array:
	if not step_times.is_empty():
		return step_times
	var result := PackedFloat64Array()
	var interval := 60.0 / bpm / steps_per_beat
	var index := ceili((turns[0] - beat_origin) / interval - 0.00001)
	while beat_origin + index * interval < game_end - good:
		result.append(beat_origin + index * interval)
		index += 1
	return result


func part_at(time: float) -> int:
	return turns.bsearch(time + 0.00001, false) - 1


func validate(enemy_hp: int) -> String:
	if not music or intro_start < 0 or game_end + fade_out > music.get_length() + 0.01:
		return "Check song length, intro and fade."
	if turns.is_empty() or turns.size() % 2 or turns[0] <= intro_start or perfect > good:
		return "Expected alternating turns after the intro and Perfect <= Good."
	var previous := intro_start
	for boundary in turns:
		if boundary <= previous or boundary >= game_end:
			return "Turn starts must increase within the song."
		previous = boundary
	var seen := -1
	var rival_steps := 0
	previous = -1.0
	for time in grid():
		var part := part_at(time)
		if part < 0 or time + good >= game_end or time <= previous or part > seen + 1:
			return "Check step order, turn coverage and last judgement window."
		if part != seen and previous + good >= turns[part] - good:
			return "Overlapping judgement windows across a turn boundary."
		seen = part
		if part % 2 == 0:
			rival_steps += 1
		previous = time
	if rival_steps < enemy_hp or seen != turns.size() - 1:
		return "Too few rival notes or missing final player turn."
	return ""
