extends Node2D

const BURSTS := [
	[0.28, Vector2(0.30, 0.30), Color("#ffd55a")],
	[0.75, Vector2(0.72, 0.25), Color("#ff769f")],
	[1.42, Vector2(0.52, 0.17), Color("#bca4ff")],
	[2.15, Vector2(0.23, 0.39), Color("#ff9e59")],
	[2.48, Vector2(0.77, 0.42), Color("#9df176")],
	[3.36, Vector2(0.38, 0.25), Color("#ffd55a")],
	[3.63, Vector2(0.65, 0.31), Color("#ff769f")],
]
const SPARK_COUNT := 22
const SPARK_LIFETIME := 1.25

var _time := 0.0


func update_time(elapsed: float) -> void:
	_time = elapsed
	queue_redraw()


func _draw() -> void:
	var arena := get_viewport_rect().size
	for burst in BURSTS:
		var start_time: float = burst[0]
		var age := _time - start_time
		if age < 0.0 or age >= SPARK_LIFETIME:
			continue
		var center: Vector2 = arena * burst[1]
		var color: Color = burst[2]
		color.a = 1.0 - smoothstep(0.3, SPARK_LIFETIME, age)
		var radius := age * (1.0 - age * 0.24)
		var fall := Vector2.DOWN * 34.0 * age * age
		for spark in SPARK_COUNT:
			var angle := TAU * spark / SPARK_COUNT + start_time
			var direction := Vector2.from_angle(angle)
			var speed := 82.0 + (spark % 5) * 13.0
			var tip := center + direction * radius * speed + fall
			draw_line(tip - direction * minf(age * 36.0, 9.0), tip, color, 3.0, true)
			draw_circle(tip, 2.3, Color(1.0, 0.96, 0.81, color.a), true, -1.0, true)
