class_name EffectContainer
extends RefCounted

signal player_stats_changed

enum Stage { PLAYER, LAUNCH, MELEE_LAUNCH, PROJECTILE }

class ActiveEffect:
	var definition: EffectDefinition
	var source: StringName
	var remaining: float
	var hit_modifier: HitModifier
	var projectile_only := false

	func _init(effect: EffectDefinition, effect_source: StringName, seconds: float) -> void:
		definition = effect
		source = effect_source
		remaining = seconds
		if effect.hit_modifier != null:
			hit_modifier = effect.hit_modifier.duplicate(true) as HitModifier


class StatTotal:
	var flat := 0.0
	var percent := 0.0
	var multiplier := 1.0


var _active: Array[ActiveEffect] = []
var _totals: Array[Dictionary] = [{}, {}, {}, {}]
var _hit_modifiers: Array[HitModifier] = []
var _has_timers := false
var revision := 0


func capture_checkpoint_effects() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in _active:
		result.append({
			"definition": RunSave.capture_effect(entry.definition),
			"source": entry.source,
			"remaining": entry.remaining,
		})
	return result


func restore_checkpoint_effects(saved: Array) -> void:
	_active.clear()
	for entry in saved:
		var definition := RunSave.restore_effect(entry.definition)
		_active.append(ActiveEffect.new(definition, StringName(entry.source), float(entry.remaining)))
	_rebuild()


func restore_item_sources(previous: Dictionary) -> void:
	_active = _active.filter(func(entry: ActiveEffect) -> bool: return not previous.has(entry.source))
	for entries in previous.values():
		for entry in entries:
			var definition := RunSave.restore_effect(entry.definition)
			_active.append(ActiveEffect.new(definition, StringName(entry.source), float(entry.remaining)))
	_rebuild()


func add(effect: EffectDefinition, source: StringName = &"") -> void:
	if effect == null or effect.id.is_empty() or effect.duration == 0.0:
		return
	if source.is_empty():
		source = effect.id
	if effect.stack_policy == EffectDefinition.StackPolicy.REFRESH:
		for entry in _active:
			if entry.source != source or entry.definition.id != effect.id:
				continue
			entry.remaining = effect.duration
			_has_timers = _has_timers or entry.remaining > 0.0
			return
	elif effect.stack_policy == EffectDefinition.StackPolicy.REPLACE:
		_active = _active.filter(func(entry: ActiveEffect) -> bool:
			return entry.source != source or entry.definition.id != effect.id
		)
	_active.append(ActiveEffect.new(effect, source, effect.duration))
	_rebuild()


func remove_source(source: StringName) -> void:
	var remaining := _active.filter(func(entry: ActiveEffect) -> bool: return entry.source != source)
	if remaining.size() == _active.size():
		return
	_active = remaining
	_rebuild()


func promote_source(source: StringName) -> void:
	for entry in _active:
		if entry.source == source:
			entry.source = StringName("promotion:" + String(source))


func advance(delta: float) -> void:
	if not _has_timers:
		return
	var expired := false
	for index in range(_active.size() - 1, -1, -1):
		var entry := _active[index]
		if entry.remaining < 0.0:
			continue
		entry.remaining -= delta
		if entry.remaining <= 0.0:
			_active.remove_at(index)
			expired = true
	if expired:
		_rebuild()


func resolve(stage: Stage, stat: StringName, base: float) -> float:
	var total: StatTotal = _totals[stage].get(stat)
	if total == null:
		return base
	return (base + total.flat) * (1.0 + total.percent) * total.multiplier


## A shot snapshots its owner's active projectile effects at launch. Child shots
## get independent instances with the remaining lifetime of local projectile buffs.
func inherit_projectile_effects(source_effects: EffectContainer, snapshot_owner := false, exact_copy := false) -> void:
	for entry in source_effects._active:
		var effect := entry.definition
		var has_launch_stats := snapshot_owner and not effect.launch_stats.is_empty()
		if not has_launch_stats and effect.projectile_stats.is_empty() and effect.hit_modifier == null:
			continue
		if not snapshot_owner and not exact_copy and not effect.inherit_to_children:
			continue
		var copy := ActiveEffect.new(effect, entry.source, -1.0 if snapshot_owner else entry.remaining)
		copy.projectile_only = true
		_active.append(copy)
	if not _active.is_empty():
		_rebuild()


func get_hit_modifiers() -> Array[HitModifier]:
	return _hit_modifiers


func _rebuild() -> void:
	revision += 1
	var had_player_stats := not _totals[Stage.PLAYER].is_empty()
	for totals in _totals:
		totals.clear()
	_hit_modifiers = []
	_has_timers = false
	for entry in _active:
		var effect := entry.definition
		if not entry.projectile_only:
			_collect(_totals[Stage.PLAYER], effect.player_stats)
		_collect(_totals[Stage.LAUNCH], effect.launch_stats)
		if not effect.ranged_only_launch:
			_collect(_totals[Stage.MELEE_LAUNCH], effect.launch_stats)
		_collect(_totals[Stage.PROJECTILE], effect.projectile_stats)
		if entry.hit_modifier != null:
			_hit_modifiers.append(entry.hit_modifier)
		_has_timers = _has_timers or entry.remaining > 0.0
	if had_player_stats or not _totals[Stage.PLAYER].is_empty():
		player_stats_changed.emit()


func _collect(totals: Dictionary, modifiers: Array[StatModifier]) -> void:
	for modifier in modifiers:
		if modifier == null or modifier.stat.is_empty():
			continue
		var total: StatTotal = totals.get(modifier.stat)
		if total == null:
			total = StatTotal.new()
			totals[modifier.stat] = total
		match modifier.operation:
			StatModifier.Operation.ADD:
				total.flat += modifier.amount
			StatModifier.Operation.ADD_PERCENT:
				total.percent += modifier.amount
			StatModifier.Operation.MULTIPLY:
				total.multiplier *= modifier.amount
