extends Node

const STANDARD_BASE_FIRE_RATE := 0.5
const BASE_FIRE_RATE_INFLUENCE := 0.75
const ATTACKS_PER_SECOND_PER_LEVEL := 0.14
const ATTACKS_PER_SECOND_PER_BONUS := 0.06

func get_bonus(p: Node, property: StringName) -> int:
	return roundi(_apply_player_effects(p, property, float(p.get(property))))


func _apply_player_effects(p: Node, stat: StringName, base: float) -> float:
	if "effects" in p:
		return p.effects.resolve(EffectContainer.Stage.PLAYER, stat, base)
	return base


func get_stat(p: Node, stat: String) -> float:
	var value := _apply_player_effects(p, StringName(stat), _get_base_stat(p, stat))
	if stat == "hp":
		if "steel_health_converted" in p:
			value -= p.steel_health_converted
		if value > 0.0:
			value = maxf(1.0, value + _apply_player_effects(p, &"secret_max_hp_loss", 0.0))
		return maxf(value, 0.0)
	if stat == "luck":
		return clampf(value, 0.1, 2.0)
	if stat == "range":
		return clampf(value, 1.0, 950.0)
	if stat == "fire_rate":
		return maxf(value, 0.000001)
	return value


func get_level(p: Node, property: StringName) -> float:
	return clampf(_apply_player_effects(p, &"equip_stat_level", float(p.get(property))), 1.0, 10.0)


func upgrade_all_levels(p: Node) -> void:
	for stat in ["hp", "move_speed", "luck", "magic", "damage", "spread", "range", "fire_rate"]:
		upgrade_stat(p, stat, 1)


func _get_base_stat(p: Node, stat: String) -> float:
	match stat:
		"hp": 
			var hp = int(p.base_max_hp + lerp(0.0, 9.0, (get_level(p, &"hit_points_level") - 1.0) / 9.0))
			hp += clampi(int(get_bonus(p, &"hp_bonus") * 0.5), -10, 10) 				# 20
			var mult: float = 1.0
			if "max_hp_mult" in p:
				mult = float(p.max_hp_mult)
			hp = int(floor(float(hp) * mult))
			return maxi(hp, 0)
		"move_speed":
			var speed_multiplier := clampf(1.0 + get_bonus(p, &"speed_bonus") * 0.04, 0.4, 2.0)
			var speed: float = p.base_move_speed * speed_multiplier + 15.0 * (get_level(p, &"move_speed_level") - 1.0)
			speed += _apply_player_effects(p, &"equip_move_speed_flat", p.EquipMoveSpeedFlat)
			if p.has_method("equipment_copies"):
				speed += _apply_player_effects(p, &"kaliya_boots_speed", 0.0) * p.equipment_copies("Kaliya_boots")
			var move_mult: float = 1.0
			if "EquipMoveSpeedMult" in p:
				move_mult = float(p.EquipMoveSpeedMult)
			speed *= move_mult
			speed *= GameState.time_flow_mult
			return speed 
		"luck":
			var level_luck := lerpf(0.0, 0.6, (get_level(p, &"luck_level") - 1.0) / 9.0)
			var base_luck := maxf(0.1, p.base_luck + level_luck)
			var luck_bonus := mini(get_bonus(p, &"luck_bonus"), 20)
			if luck_bonus < 0:
				return base_luck + 0.06 * luck_bonus
			return base_luck + (0.6 + level_luck) * (luck_bonus / 20.0)
		"magic":
			var magic = p.base_magic + lerp(0.0, 1.35, (get_level(p, &"magic_level") - 1.0) / 9.0)
			magic *= clamp((1 + get_bonus(p, &"magic_bonus") * 0.1), 0.0, 3)  		# 40
			magic = clamp(magic, 0.0, 4.0) #4.05
			return magic 
		"damage":
			var base := _apply_player_effects(p, &"base_damage", float(p.base_damage))
			if p.sacrosanct_power > 0.0 and p.max_hp > 0:
				var live := float(p.hp_list["red"] + p.hp_list["green"])
				if live / float(p.max_hp) > 0.75:
					base *= (1.0 + p.sacrosanct_power)
			var damage = base + lerp(0.0, 45.0, (get_level(p, &"damage_level") - 1.0) / 9.0)
			if p.accelerator_power > 0.0:
				damage += p.accelerator_power * (float(p.move_speed) / 100.0)
			damage *= clamp((1 + get_bonus(p, &"damage_bonus") * 0.1), 0.1, 3)  		# 20
			if p.has_method("get_outgoing_damage_multiplier"):
				damage *= p.get_outgoing_damage_multiplier()
			#damage = clamp(damage, 0.1, 1000.0)
			return maxf(0.0, damage)
		"spread":
			var spread_deg := _apply_player_effects(p, &"base_spread", float(p.base_spread)) \
				+ lerpf(36.0, 0.0, (get_level(p, &"spread_level") - 1.0) / 9.0)
			var accuracy := get_bonus(p, &"accuracy_bonus")
			if accuracy >= 0:
				spread_deg *= (1 - accuracy * 0.02)  								# 20
			else:
				spread_deg *= (1 - accuracy * 0.13)
			spread_deg = clamp(spread_deg, 0.1, 300.0)
			return spread_deg 
		"range": 
			var level_range := lerpf(0.0, 350.0, (get_level(p, &"range_level") - 1.0) / 9.0)
			var range_multiplier := 1.0 + get_bonus(p, &"range_bonus") * 0.10
			return p.base_range * range_multiplier + level_range
		"fire_rate":
			var bonus := clampi(get_bonus(p, &"fire_rate_bonus"), -20, 20)
			var level_aps: float = (get_level(p, &"fire_rate_level") - 1.0) * ATTACKS_PER_SECOND_PER_LEVEL
			var core_aps := maxf(0.1, 0.7 + level_aps + bonus * ATTACKS_PER_SECOND_PER_BONUS)
			var character_multiplier := pow(
				STANDARD_BASE_FIRE_RATE / p.base_fire_rate, BASE_FIRE_RATE_INFLUENCE
			)

			var positive_bonus_aps := maxi(bonus, 0) * ATTACKS_PER_SECOND_PER_BONUS
			var max_upgrade_aps := 9.0 * ATTACKS_PER_SECOND_PER_LEVEL + 20 * ATTACKS_PER_SECOND_PER_BONUS
			var progress := clampf((level_aps + positive_bonus_aps) / max_upgrade_aps, 0.0, 1.0)
			var weapon_curve := progress * progress
			if p.extra_fire_rate < 1.0:
				# Сглаживаем штраф, чтобы поздние улучшения всё ещё ускоряли медленное оружие.
				weapon_curve = smoothstep(0.0, 1.0, progress)
			var weapon_multiplier := pow(p.extra_fire_rate, 2.0 * weapon_curve)

			var attacks_per_second := core_aps * character_multiplier * weapon_multiplier
			return p.EquipFireRateBoost / (attacks_per_second * maxf(GameState.time_flow_mult, 0.01))
		_:
			push_warning("Unknown stat in getter: %s" % stat)
			return 1


func upgrade_stat(p: Node, stat:String, lvl: int) -> void:
	if stat == "hp" and p.has_method("try_redirect_hp_upgrade"):
		if p.try_redirect_hp_upgrade(lvl):
			p._emit_stats_changed()
			return
	match stat:
		'hp':
			var hp_list = p.hp_list
			p.hit_points_level = clamp(p.hit_points_level + lvl, 1.0, 10.0)
			p.max_hp = get_stat(p, 'hp')
			if lvl < 0:
				var live_total :int = hp_list["red"] + hp_list["green"]
				if live_total > p.max_hp:
					if hp_list["red"] > 0:
						hp_list["red"] -= 1
					elif hp_list["green"] > 0:
						hp_list["green"] -= 1
		'move_speed':
			p.move_speed_level = clamp(p.move_speed_level + lvl, 1.0, 10.0)
			p.move_speed = get_stat(p, "move_speed")
		'luck':
			p.luck_level = clamp(p.luck_level + lvl, 1.0, 10.0)
			p.luck = get_stat(p, "luck")
		'magic':
			# 
			p.magic_level = clamp(p.magic_level + lvl, 1.0, 10.0)
			p.magic = get_stat(p, "magic")
		'damage':
			p.damage_level = clamp(p.damage_level + lvl, 1.0, 10.0)
			p.damage = get_stat(p, "damage")
		'spread':
			p.spread_level = clamp(p.spread_level + lvl, 1.0, 10.0)
			p.spread = get_stat(p, "spread")
		'range':
			p.range_level = clamp(p.range_level + lvl, 1.0, 10.0)
			p.atk_range =get_stat(p, "range")
		'fire_rate': 
			p.fire_rate_level = clamp(p.fire_rate_level + lvl, 1.0, 10.0)
			p.fire_rate = get_stat(p, "fire_rate")
		_:
			push_warning("Unknown stat in upgrade: %s" %stat)
	p._emit_stats_changed()
