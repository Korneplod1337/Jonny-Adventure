extends Node

## false — бета, true — релиз.
const RELEASE_MODE := false
const SAVE_PATH := "user://game_state.cfg"

var coins: int = 0
var in_tutorial := false
signal coins_changed(new_value: int)
signal coins_spent(amount: int)
signal room_cleared

## Монеты в банке — переносятся между забегами.
var bank_coins: int = 0
signal bank_coins_changed(new_value: int)

## Диалоговые ивенты: active — на забег; completed — между забегами (cfg).
var active_dialog_events: Array[String] = []
var visited_traders: Array[String] = []
var completed_dialog_events: Dictionary = {}
## Незавершённые цели и последствия сюжетных выборов переживают смену забега.
var trader_story: Dictionary = {}
signal dialog_events_changed

## Товар хранит ссылку на свою оружейную, хотя спавнится дочерним узлом этажа.
const ARMORY_PRICE_SOURCE := &"armory_price_source"


func _ready() -> void:
	load_persistent_state()

func add_coins(amount: int, count_as_spending := true) -> void:
	coins += amount
	if amount < 0 and count_as_spending:
		coins_spent.emit(-amount)
	emit_signal("coins_changed", coins)


func add_bank_coins(amount: int) -> void:
	bank_coins = maxi(0, bank_coins + amount)
	bank_coins_changed.emit(bank_coins)
	_sync_bank_loyalty()
	save_persistent_state()


func withdraw_bank_coins(amount: int) -> bool:
	if bank_coins < amount:
		return false
	bank_coins -= amount
	bank_coins_changed.emit(bank_coins)
	_sync_bank_loyalty()
	save_persistent_state()
	return true


func _sync_bank_loyalty() -> void:
	if StatsManager and StatsManager.has_method("set_statistic_value"):
		StatsManager.set_statistic_value("bank_loyalty", float(bank_coins))


func notify_prices_changed() -> void:
	prices_changed.emit()


func final_coin_price(price: int) -> int:
	var player := get_tree().get_first_node_in_group("player")
	return maxi(0, price - Merchanter.discount(player))


func armory_price(pickup: Node, base: float) -> int:
	if pickup.has_meta(ARMORY_PRICE_SOURCE):
		var armory = pickup.get_meta(ARMORY_PRICE_SOURCE)
		if is_instance_valid(armory):
			var price := final_coin_price(roundi(base * armory.stock_price_multiplier))
			return armory.apply_dance_discount(price)
	return final_coin_price(roundi(base))


func pay_for_equipment(pickup: Node, price: int) -> void:
	add_coins(-price)
	if pickup.has_meta(ARMORY_PRICE_SOURCE):
		StatsManager.add_statistic_progress("armory_loyalty", price)


func is_dialog_event_completed(event_id: String) -> bool:
	return completed_dialog_events.get(event_id, false) == true


func is_dialog_event_active(event_id: String) -> bool:
	return event_id in active_dialog_events


func activate_dialog_event(event_id: String) -> void:
	if event_id.is_empty():
		return
	if is_dialog_event_completed(event_id):
		return
	if event_id in active_dialog_events:
		return
	active_dialog_events.append(event_id)
	dialog_events_changed.emit()


func deactivate_dialog_event(event_id: String) -> void:
	if event_id in active_dialog_events:
		active_dialog_events.erase(event_id)
		dialog_events_changed.emit()


func complete_dialog_event(event_id: String, bank_reward := 0) -> void:
	if event_id.is_empty():
		return
	var changed := false
	if event_id in active_dialog_events:
		active_dialog_events.erase(event_id)
		changed = true
	if not is_dialog_event_completed(event_id):
		completed_dialog_events[event_id] = true
		changed = true
		if bank_reward > 0:
			add_bank_coins(bank_reward)
		else:
			save_persistent_state()
	if changed:
		dialog_events_changed.emit()


func clear_active_dialog_events() -> void:
	if active_dialog_events.is_empty():
		return
	active_dialog_events.clear()
	dialog_events_changed.emit()


func load_persistent_state() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		_sync_bank_loyalty()
		return
	bank_coins = int(config.get_value("bank", "coins", 0))
	trader_story = config.get_value("dialog", "story", {})
	completed_dialog_events.clear()
	var completed_keys: PackedStringArray = config.get_value("dialog", "completed", PackedStringArray())
	for key in completed_keys:
		completed_dialog_events[str(key)] = true
	_sync_bank_loyalty()


func save_persistent_state() -> void:
	var config := ConfigFile.new()
	config.load(SAVE_PATH)
	config.set_value("bank", "coins", bank_coins)
	var completed_keys := PackedStringArray()
	for key in completed_dialog_events.keys():
		if completed_dialog_events[key]:
			completed_keys.append(str(key))
	config.set_value("dialog", "completed", completed_keys)
	config.set_value("dialog", "story", trader_story)
	config.save(SAVE_PATH)


func notify_room_cleared() -> void:
	room_cleared.emit()

# мир
var cost_multiplier := 1.0
var cost_plus := 0.0
var animated_world_speed := 1.0
var time_flow_mult := 1.0 # Kalia Space-time: множитель «хода времени»
var extra_enemy_coin_chance := 0.0 # Шанс доп. монеты с врага поверх luck (Space-time circuit и т.п.)

signal prices_changed
signal alchemists_glasses_changed

var _alchemists_glasses := false
var AlchemistsGlasses: bool:
	get:
		return _alchemists_glasses
	set(value):
		_alchemists_glasses = value
		alchemists_glasses_changed.emit()
var Surestrike := false # убирает разброс выстрела, не меняя стат точности
var SpreadShot := false # через 50 дистанции снаряд рассыпается на 6 уменьшенных
var SatelliteOrbit := false # снаряды занимают слоты и летят по кругу вокруг игрока
var satellite_bonus_slots: int = 0 # satellitebuff: +2 за штуку
var WildBoots := false # шанс доп. случайного зачарования на выстрел
var LuckyHead := false # за этаж: +1 luck_level и enemy_hp_multiplier *= 0.97
var LuckyGoldShield := false # вход в комнату не STANDARD и не START: +1 монета
var SawMask := false # saw_mask: без головы, блок Head, усиленные выстрелы
var extra_chest_loot_chance := 0.0 # шанс доп. лута из сундуков (цветок папоротника и т.п.)
var mimic_chest_chance := 0.0 # шанс, что clear-reward small/big сундук станет мимиком
## Ломание обычных шрайнов: каждый сломанный даёт -5. Сброс в obnulenie.
var KeresMaria: int = 0


#уровень
@onready var level_bufs :Array = [
 ["Invasion", 			false, Color.RED],
 ["Deathly", 			false, Color.RED],
 ["Barren", 				false, Color.RED],
 ["Toxic", 				false, Color.YELLOW],
 ["Shopless", 			false, Color.YELLOW],
 ["Destroyed", 			false, Color.YELLOW],
 ["Fog", 				false, Color.YELLOW],
 ["Confusing space", 	false, Color.LAWN_GREEN],
 ["Ice", 				false, Color.LAWN_GREEN],
 ["Bountiful", 			false, Color.LAWN_GREEN],
 ["Explosive", 			false, Color.LAWN_GREEN],
 ["Midas", 				false, Color.LAWN_GREEN],
]

func random_level_bufs(current_floor) -> void:
	#level_bufs[6][1] = true
	if RELEASE_MODE and current_floor >= 2:
		if randi() % 100 > 70:
			level_bufs[randi() % len(level_bufs)][1] = true

func _clear_level_bufs() -> void:
	for i in level_bufs:
		i[1] = false

func get_level_bufs() -> Array:
	for i in level_bufs:
		if i[1] == true:
			return [i[0], i[2]]
	return ['Nothing', 'Nothing']

func has_level_buf(buf_name: String) -> bool:
	return get_level_bufs()[0] == buf_name


# враги
var enemy_ms_multiplier: float = 1.0
var enemy_hp_multiplier: float = 1.0
var enemy_dmg_multiplier: float = 1.0
var enemy_cooldown_multiplier: float = 1.0
var iron_maiden_chance: float = 0.0 ## Iron Maiden: шанс взрыва врага при смерти (стакается)

#босс
## Игрушечный замок и т.п. — множители поверх Boss_*_buff
var boss_hp_multiplier: float = 1.0
var boss_size_multiplier: float = 1.0

@onready var boss_bufs :Array = [
 ["Emaciated", 		false, Color.LAWN_GREEN],
 ["Inhibited", 		false, Color.LAWN_GREEN],
 ["Slothful", 		false, Color.LAWN_GREEN],
 ["Turtleshell", 	false, Color.YELLOW],
 ["Dwarf", 			false, Color.YELLOW],
 ["Frenetic", 		false, Color.YELLOW],
 ["Siamese", 		false, Color.YELLOW],
 ["Thunderer", 		false, Color.YELLOW],
 ["Tempest", 		false, Color.RED],
 ["Twins", 			false, Color.RED],
 ["Vengeful", 		false, Color.RED],
 ["Dreadnought", 	false, Color.RED],
 ["Reaper", 			false, Color.RED],
]

func random_boss_bufs(current_floor) -> void:
	#boss_bufs[12][1] = true
	if RELEASE_MODE and current_floor > 1:
		if randi() % 100 > 70:
			boss_bufs[randi() % len(boss_bufs)][1] = true

func _clear_boss_bufs() -> void:
	for i in boss_bufs:
		i[1] = false

func get_boss_bufs() -> Array:
	for i in boss_bufs:
		if i[1] == true:
			return [i[0], i[2]]
	return ['Nothing', 'Nothing']

func is_red_boss_buf() -> bool:
	var buf := get_boss_bufs()
	return buf[0] != "Nothing" and buf[1] == Color.RED


#обнуление
func obnulenie() -> void:
	coins = 0
	"Всё, что обнуляется между играми сюда по идее"
	ItemManager.reset_run()
	StatsManager.reset_run_stats()
	DamageDealer.clear_modifiers()
	AlchemistsGlasses = false
	Surestrike = false
	SpreadShot = false
	SatelliteOrbit = false
	satellite_bonus_slots = 0
	WildBoots = false
	LuckyHead = false
	LuckyGoldShield = false
	SawMask = false
	extra_chest_loot_chance = 0.0
	mimic_chest_chance = 0.0
	extra_enemy_coin_chance = 0.0
	KeresMaria = 0
	enemy_ms_multiplier = 1.0
	enemy_hp_multiplier = 1.0
	enemy_dmg_multiplier = 1.0
	enemy_cooldown_multiplier = 1.0
	iron_maiden_chance = 0.0
	boss_hp_multiplier = 1.0
	boss_size_multiplier = 1.0
	cost_multiplier = 1.0
	cost_plus = 0.0
	animated_world_speed = 1.0
	time_flow_mult = 1.0
	visited_traders.clear()
	clear_active_dialog_events()
	_clear_boss_bufs()
