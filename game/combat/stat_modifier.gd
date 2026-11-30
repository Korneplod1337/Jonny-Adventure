class_name StatModifier
extends Resource

enum Operation { ADD, ADD_PERCENT, MULTIPLY }

@export var stat: StringName
@export var operation: Operation = Operation.ADD
@export var amount: float


static func flat(stat_name: StringName, value: float) -> StatModifier:
	return _make(stat_name, value, Operation.ADD)


static func scale_by(stat_name: StringName, factor: float) -> StatModifier:
	return _make(stat_name, factor, Operation.MULTIPLY)


static func _make(stat_name: StringName, value: float, op: Operation) -> StatModifier:
	var modifier := StatModifier.new()
	modifier.stat = stat_name
	modifier.amount = value
	modifier.operation = op
	return modifier
