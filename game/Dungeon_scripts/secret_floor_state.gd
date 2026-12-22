extends RefCounted

enum Route { NONE, KERES, MARIA }

var route := Route.NONE
var keres_chance := 0
var maria_chance := 0
var keres_visited := false
var maria_visited := false
var maria_blocked := false
var godless_pending := 0
var godless_active := 0
var took_damage := false
var rolled := false
var forced: Array[int] = []
var checkpoint_room := 0
var cleared := false
var bought: Array[int] = []
var walls: Array[int] = []
var shop_offers: Array = []
var trades: Array = []


func can_visit(kind: int) -> bool:
	if kind == Route.KERES:
		return not keres_visited
	return kind == Route.MARIA and not maria_visited and not maria_blocked


func enter(kind: int) -> void:
	route = kind
	if kind == Route.KERES:
		keres_visited = true
		maria_blocked = true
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


func advance() -> void:
	route = Route.NONE
	godless_active = godless_pending
	godless_pending = 0
	took_damage = false
	rolled = false
	forced.clear()
	for trade in trades:
		if trade.remaining > 0:
			trade.remaining -= 1
	trades = trades.filter(func(trade): return trade.remaining != 0)


func capture() -> Dictionary:
	var data := {}
	for field in ["route", "keres_chance", "maria_chance", "keres_visited", "maria_visited",
			"maria_blocked", "godless_pending", "godless_active", "took_damage", "rolled",
			"checkpoint_room", "cleared", "bought", "walls", "shop_offers", "trades"]:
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
