extends RefCounted

enum Route { NONE, KERES, MARIA, KEMPELEN }

const KEMPELEN_STEP := 25

var route := Route.NONE
var keres_chance := 0
var maria_chance := 0
var kempelen_chance := 0
var kempelen_visited := false
var spent_coins := false
var boss_defeated := false
var keres_visited := false
var maria_visited := false
var maria_blocked := false
var godless_pending := 0
var godless_active := 0
var took_damage := false
var rolled := false
var debug_visit := false
var checkpoint_room := 0
var cleared := false
var bought: Array[int] = []
var walls: Array[int] = []
var shop_offers: Array = []
var trades: Array = []


func can_visit(kind: int) -> bool:
	if kind == Route.KERES:
		return not keres_visited
	if kind == Route.KEMPELEN:
		return not kempelen_visited
	return kind == Route.MARIA and not maria_visited and not maria_blocked


func enter(kind: int, from_debug := false) -> void:
	route = kind
	debug_visit = from_debug
	if kind == Route.KERES:
		keres_visited = true
		maria_blocked = true
	elif kind == Route.KEMPELEN:
		kempelen_visited = true
	else:
		maria_visited = true
	took_damage = false
	cleared = false
	bought.clear()
	walls.clear()
	shop_offers.clear()
	checkpoint_room = 0


func unblock_maria() -> void:
	maria_blocked = false


func allow_kempelen_revisit() -> void:
	kempelen_visited = false


func record_spending(amount: int) -> void:
	if route != Route.NONE or rolled or boss_defeated or amount <= 0:
		return
	spent_coins = true
	kempelen_chance = maxi(0, kempelen_chance - KEMPELEN_STEP * amount)


func finish_ordinary_floor() -> void:
	if rolled or route != Route.NONE:
		return
	rolled = true
	if not spent_coins:
		kempelen_chance = mini(100, kempelen_chance + KEMPELEN_STEP)
	if not took_damage and not maria_visited:
		maria_chance = mini(maria_chance + 20, 100)


func advance() -> void:
	route = Route.NONE
	godless_active = godless_pending
	godless_pending = 0
	took_damage = false
	rolled = false
	spent_coins = false
	boss_defeated = false
	debug_visit = false
	for trade in trades:
		if trade.remaining > 0:
			trade.remaining -= 1
	trades = trades.filter(func(trade): return trade.remaining != 0)


func capture() -> Dictionary:
	var data := {}
	for field in ["route", "keres_chance", "maria_chance", "keres_visited", "maria_visited",
			"kempelen_chance", "kempelen_visited", "spent_coins", "boss_defeated",
			"maria_blocked", "godless_pending", "godless_active", "took_damage", "rolled",
			"debug_visit", "checkpoint_room", "cleared", "bought", "walls", "shop_offers", "trades"]:
		data[field] = get(field)
	return data.duplicate(true)


func restore(data: Dictionary) -> void:
	for field in capture():
		if not data.has(field):
			continue
		if field == "bought":
			bought.assign(data[field])
		elif field == "walls":
			walls.assign(data[field])
		else:
			set(field, data[field])
	# Legacy checkpoints listed this one-time reset as a permanent debuff.
	trades = trades.filter(func(trade): return trade.id != "clearing" or trade.buff)
	# Older Maria shops stored Promotion as a direct action.
	for offer in shop_offers:
		if offer.erase("promotion"):
			offer.items = ["promotion"]
