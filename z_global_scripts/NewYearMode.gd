extends Node

signal availability_changed

var available := false
var enabled := false:
	set(value):
		enabled = value and available


func _ready() -> void:
	_refresh_availability()

	var timer := Timer.new()
	timer.process_mode = Node.PROCESS_MODE_ALWAYS
	timer.ignore_time_scale = true
	timer.timeout.connect(_refresh_availability)
	add_child(timer)
	timer.start()


func _refresh_availability() -> void:
	var month: int = Time.get_date_dict_from_system()["month"]
	var in_season := month == Time.MONTH_DECEMBER or month == Time.MONTH_JANUARY
	if available == in_season:
		return
	available = in_season
	if not available:
		enabled = false
	availability_changed.emit()
