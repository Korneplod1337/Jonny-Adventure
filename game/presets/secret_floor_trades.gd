extends RefCounted

const SOURCE := &"secret_floor_trades"
const STAT_LEVELS := [&"hit_points_level", &"move_speed_level", &"luck_level", &"magic_level",
	&"damage_level", &"spread_level", &"range_level", &"fire_rate_level"]
const PRICES := {
	"snail": ["Snail’s Curse", "Snail’s Blessing", "Haste", &"move_speed", [20, 30], [10, 20]],
	"clearing": ["Clearing %d Random Stats (to Lv 1)", "", "Versatility", &"", [2, 3], [2, 3]],
	"blood": ["Gift of Blood", "", "Gift of Vitality", &"", [3, 4], [2, 3]],
	"clumsy": ["Curse of Clumsiness", "Blessing of Clumsiness", "Agility", &"fire_rate", [20, 40], [10, 20]],
	"near": ["Curse of Nearsightedness", "Blessing of Nearsightedness", "Far Reach", &"range", [25, 50], [15, 30]],
	"far": ["Curse of Farsightedness", "Blessing of Farsightedness", "Precision", &"base_spread", [30, 45], [10, 20]],
	"fragile": ["Curse of Fragility", "Blessing of Fragility", "Fortitude", &"hp", [3, 5], [2, 3]],
	"renounce": ["Curse of Renunciation", "", "Attunement", &"", [10, 16], [5, 10]],
	"weak": ["Curse of Weakness", "Blessing of Weakness", "Strength", &"base_damage", [25, 40], [10, 20]],
}
const MARIA_PRICES := ["snail", "clumsy", "near", "far", "fragile", "weak"]
const LEVEL_LABELS := ["HP", "Move speed", "Luck", "Magic", "Damage", "Spread", "Range", "Attack speed"]
const STRENGTH_BY_FLOORS := {-1: 1.0, 3: 1.0, 2: 0.5, 1: 0.25}


static func make_offers(keres: bool, promotion: bool) -> Array:
	var offers := []
	if keres:
		for i in 4:
			var tier := int(randf() < 0.3)
			var prices := PRICES.keys()
			var offer := {"tier": tier, "coins": 0, "items": []}
			if i == 3:
				offer.buff = prices.pick_random()
				prices.erase(offer.buff)
			else:
				var item := ItemManager.pick_secret_item(i + 1, "", [], i < 2)
				if not item.is_empty():
					var count: int = [[4, 6], [2, 4], [1, 2]][i][tier]
					if i < 2:
						offer.items.resize(count)
						offer.items.fill(item)
					else:
						offer.items.append(item)
						if count == 2:
							var second := ItemManager.pick_secret_item(3, "", [item])
							if not second.is_empty():
								offer.items.append(second)
							else:
								offer.tier = 0
			offer.prices = [prices.pick_random()]
			offers.append(offer if offer.has("buff") or not offer.items.is_empty() else {})
	else:
		var categories := [[1, 3], [1, 2], [2, 1], [0, 1], [0, 2]]
		categories.shuffle()
		for i in 4:
			var category: Array = categories[i]
			var offer := {"tier": 0, "coins": 0, "prices": [MARIA_PRICES.pick_random()], "items": []}
			for j in category[1]:
				var item := ItemManager.pick_secret_item(category[0], "statup" if category[0] == 0 else "")
				if not item.is_empty():
					offer.items.append(item)
			offers.append(offer if offer.items.size() == category[1] else {})
		if promotion:
			var prices := MARIA_PRICES.duplicate()
			prices.shuffle()
			offers.append({"tier": 0, "coins": 10, "prices": prices.slice(0, 5), "items": ["promotion"]})
	return offers


static func offer_label(offer: Dictionary, keres: bool) -> String:
	if "promotion" in offer.get("items", []):
		return "%s by %d Blessings + %d coins" % [ItemManager.secret_item_name("promotion"),
			offer.prices.size(), GameState.final_coin_price(offer.coins)]
	var reward := ""
	if offer.has("buff"):
		var spec: Array = PRICES[offer.buff]
		var amount: int = spec[5][offer.tier]
		var detail := str(amount)
		match offer.buff:
			"clearing": detail = "+4 levels to %d random stats" % amount
			"renounce": detail = "+%d magic and luck bonuses" % amount
			"snail", "clumsy", "near": detail = "+%d%%" % amount
			"far": detail = "−%d° spread" % amount
			"blood": detail = "heal %d HP" % amount
			"fragile": detail = "+%d max HP" % amount
			"weak": detail = "+%d base damage" % amount
		reward = "Buff: %s (%s)" % [spec[2], detail]
	else:
		var counts := {}
		for item in offer.items:
			counts[item] = counts.get(item, 0) + 1
		var parts := PackedStringArray()
		for item in counts:
			parts.append("%d %s" % [counts[item], ItemManager.secret_item_name(item)])
		reward = " + ".join(parts)
	var prices := PackedStringArray()
	for id in offer.prices:
		var spec: Array = PRICES[id]
		var title: String = spec[0] if keres else spec[1]
		if id == "clearing":
			title = title % spec[4][offer.tier]
		prices.append(("Strong " if offer.tier == 1 else "") + title)
	return "%s by %s" % [reward, " + ".join(prices)]


static func purchase_denial(dungeon: Node, offer: Dictionary, player: Node = dungeon.player) -> String:
	if "promotion" in offer.get("items", []) and player.promotion_used:
		return "Promotion already purchased"
	var price := GameState.final_coin_price(offer.coins)
	if player.wallet < price:
		return "Need %d more coins" % (price - player.wallet)
	var live := int(player.hp_list.red + player.hp_list.green + player.hp_list.blue + player.hp_list.black)
	if "blood" in offer.prices and live <= PRICES.blood[4][offer.tier]:
		return "Not enough HP for Gift of Blood"
	return ""


static func buy(dungeon: Node, offer: Dictionary, position: Vector2, actor: Node) -> bool:
	if not purchase_denial(dungeon, offer, actor).is_empty():
		return false
	var tier: int = offer.tier
	var remaining := -1 if dungeon.extra_floor.route == 1 else 3
	actor.change_coins(-GameState.final_coin_price(offer.coins))
	for id in offer.prices:
		_apply_trade(dungeon, id, tier, false, remaining, actor)
	if offer.has("buff"):
		_apply_trade(dungeon, offer.buff, tier, true, -1, actor)
	refresh_effects(dungeon)
	for i in offer.items.size():
		var row: int = i / 3
		var column: float = (i % 3) - (mini(offer.items.size() - row * 3, 3) - 1) / 2.0
		ItemManager.spawn_secret_item(offer.items[i], position + Vector2(column * 44.0, -75 - row * 46.0))
	return true


static func _apply_trade(dungeon: Node, id: String, tier: int, buff: bool, remaining: int, player: Node = dungeon.player) -> void:
	var amount: int = PRICES[id][5 if buff else 4][tier]
	if id == "clearing":
		var levels := STAT_LEVELS.duplicate()
		levels.shuffle()
		var changes := {}
		for property in levels.slice(0, amount):
			var before := float(player.get(property))
			var after := minf(10.0, before + 4.0) if buff else 1.0
			player.set(property, after)
			changes[property] = after - before
		if buff:
			dungeon.extra_floor.trades.append({"slot": DungeonManager.members.find(player), "id": id, "tier": tier, "buff": true, "remaining": -1, "changes": changes})
	elif id == "blood":
		if buff:
			player.heal(amount, 0, 0, 0)
		else:
			var left := amount
			for color in ["black", "blue", "green", "red"]:
				var spent := mini(left, player.hp_list[color])
				player.hp_list[color] -= spent
				left -= spent
			dungeon.record_actual_hp_loss()
	else:
		dungeon.extra_floor.trades.append({"slot": DungeonManager.members.find(player), "id": id, "tier": tier, "buff": buff, "remaining": remaining})


static func refresh_effects(dungeon: Node) -> void:
	for actor in DungeonManager.members:
		_refresh_for(dungeon, actor)
	if is_instance_valid(dungeon.hud_instance):
		dungeon.hud_instance.refresh_secret_status()


static func _refresh_for(dungeon: Node, player: Node) -> void:
	var effect := EffectDefinition.new()
	effect.id = SOURCE
	effect.stack_policy = EffectDefinition.StackPolicy.REPLACE
	for trade in dungeon.extra_floor.trades:
		if trade.get("slot", 0) != DungeonManager.members.find(player):
			continue
		var strength: float = STRENGTH_BY_FLOORS.get(trade.remaining, 0.0)
		if strength > 0.0:
			effect.player_stats.append_array(_modifiers(trade.id, trade.tier, trade.buff, strength))
	if effect.player_stats.is_empty():
		player.effects.remove_source(SOURCE)
	else:
		player.effects.add(effect)
	player._refresh_effect_stats()


static func status_lines(state: RefCounted, buffs: bool) -> PackedStringArray:
	var lines := PackedStringArray()
	for trade in state.trades:
		if trade.get("slot", 0) != DungeonManager.members.find(DungeonManager.local_player):
			continue
		if trade.buff != buffs or trade.remaining == 0:
			continue
		var title := effect_name(trade.id, trade.tier, buffs, trade.remaining > 0)
		var duration := "forever" if trade.remaining < 0 else "%d floor(s) left" % trade.remaining
		lines.append("%s: %s · %s" % [title, _status_amount(trade), duration])
	if not buffs and state.godless_active > 0 and state.route == 0:
		lines.append("Godless Curse: %d%% — this floor" % state.godless_active)
	if not buffs and state.godless_pending > 0:
		lines.append("Godless Curse: %d%% — next floor" % state.godless_pending)
	return lines


static func effect_name(id: String, tier: int, buff: bool, maria: bool) -> String:
	var spec: Array = PRICES[id]
	var title: String = spec[2] if buff else spec[1] if maria else spec[0]
	if id == "clearing" and not buff:
		title %= spec[4][tier]
	return "Strong " + title if not buff and tier == 1 else title


static func _status_amount(trade: Dictionary) -> String:
	var spec: Array = PRICES[trade.id]
	var amount: float = spec[5 if trade.buff else 4][trade.tier] \
		* STRENGTH_BY_FLOORS.get(trade.remaining, 0.0) * (1 if trade.buff else -1)
	match trade.id:
		"snail":
			return "%s%% move speed" % _signed(amount)
		"clumsy":
			return "%s%% attack speed" % _signed(amount)
		"near":
			return "%s%% range" % _signed(amount)
		"far":
			return "%s° spread" % _signed(-amount)
		"fragile":
			return "%s max HP" % _signed(roundi(amount))
		"weak":
			return "%s base damage" % _signed(roundi(amount))
		"renounce":
			return "%s to magic and luck bonuses" % _signed(amount)
		"clearing":
			var changes: Dictionary = trade.get("changes", {})
			var parts := PackedStringArray()
			for index in STAT_LEVELS.size():
				var field: StringName = STAT_LEVELS[index]
				if changes.has(field):
					parts.append("%s %s Lv" % [LEVEL_LABELS[index], _signed(changes[field])])
			if not parts.is_empty():
				return ", ".join(parts)
			return "+4 Lv to %d stats" % int(amount)
	return ""


static func _signed(amount: float) -> String:
	var sign := "+" if amount > 0.0 else "−" if amount < 0.0 else ""
	var magnitude := absf(amount)
	return sign + (str(roundi(magnitude)) if is_equal_approx(magnitude, roundf(magnitude)) else String.num(magnitude, 2))


static func grant_debug_effect(dungeon: Node, id: String, tier: int, buff: bool, maria: bool) -> String:
	var denial := purchase_denial(dungeon, {"coins": 0, "prices": [] if buff else [id], "tier": tier})
	if not denial.is_empty():
		return denial
	_apply_trade(dungeon, id, tier, buff, 3 if maria else -1)
	refresh_effects(dungeon)
	return ""


static func _modifiers(id: String, tier: int, buff: bool, strength: float) -> Array[StatModifier]:
	var spec: Array = PRICES[id]
	var amount: float = spec[5 if buff else 4][tier] * strength * (1 if buff else -1)
	match id:
		"snail", "near":
			return [StatModifier.scale_by(spec[3], 1.0 + amount / 100.0)]
		"clumsy":
			return [StatModifier.scale_by(spec[3], 1.0 / (1.0 + amount / 100.0))]
		"far":
			return [StatModifier.flat(spec[3], -amount)]
		"fragile":
			return [StatModifier.flat(&"hp" if buff else &"secret_max_hp_loss", roundi(amount))]
		"weak":
			return [StatModifier.flat(spec[3], roundi(amount))]
		"renounce":
			return [StatModifier.flat(&"magic_bonus", amount), StatModifier.flat(&"luck_bonus", amount)]
	return []
