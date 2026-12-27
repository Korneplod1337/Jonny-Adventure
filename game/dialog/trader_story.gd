extends RefCounted

const KILL_GOAL := 25
const ABSENT_VISITS := 10
const MAGIC_REQUIRED := 2.0
const GODS_IDLE := "Maria can't stand Keres. Keres, on the other hand, doesn't give a damn about Maria. Or anyone, really."
const THANKS := "Oh, thanks, {player_name}! Here - this is for your work."
const GREETING := "Hi! Long time no see! "
const SOUL_REQUEST := "More precisely, his shell. It's possible. There’s a rumor going around that to do this you need to desecrate all the statues on the floors. What do you think? If you manage it, I'll owe you some goodies."
const TORCH_CHOICES := [
	{"text": "Give the torch to Sherochka", "give_torch": true, "next": "reward"},
	{"text": "Leave"},
]
const MACHINE_ANSWERS := [
	{"text": "I find it", "next": "found"},
	{"text": "I find it and broke", "next": "broken"},
]

const NODES := {
	"sherochka_monsters": {
		"intro": {
			"text": "These monsters have made my life a misery. Please kill them for me - I get no peace otherwise. I’ll reward you.",
			"enter_actions": [{"type": "story_start", "event": "sherochka_monsters"}],
		},
		"waiting": {"text": "There are plenty more villains all around!"},
		"reward": {
			"text": THANKS,
			"enter_actions": [{"type": "story_reward", "event": "sherochka_monsters",
				"tier": 1, "coins": 1, "loyalty": 2}],
		},
	},
	"sherochka_torch": {
		"intro": {
			"text": "Listen, {player_name}, things have been getting quite dark around here lately. Could you help out somehow?",
			"enter_actions": [{"type": "story_start", "event": "sherochka_torch"}],
			"choices": TORCH_CHOICES,
		},
		"waiting": {"text": "It seems you can’t help me with anything. Which is a pity."},
		"reward": {
			"text": THANKS,
			"enter_actions": [{"type": "story_reward", "event": "sherochka_torch",
				"tier": 2, "loyalty": 2}],
		},
	},
	"sherochka_iteration": {
		"intro": {
			"text": GREETING + "Oh, wait - we actually saw each other quite recently, in previous iteratio",
			"rewrite": "discount", "keep": GREETING,
		},
		"discount": {
			"text": GREETING + "Listen, let me give you a discount. You're such a nice customer! Here",
			"choices": [{"text": "Thanks", "actions": [
				{"type": "story_reward", "event": "sherochka_iteration", "mult": 0.75}]}],
		},
	},
	"sherochka_double": {
		"intro": {
			"text": "Oh, so many of you running around here, heh-heh. You keep running past me and running past me. Sometimes several at a time, like right now. Aren't you tired? You... don't you see, there are two of you here, right nearby..?",
			"choices": [{"text": "...", "next": "discount"}],
		},
		"discount": {
			"text": "Um... A discount?",
			"enter_actions": [{"type": "story_reward", "event": "sherochka_double", "mult": 0.5}],
		},
	},
	"sherochka_machine": {
		"intro": {
			"text": "Listen. You’re such a good customer, unlike the moles and beavers. I want to tell you something. Have you heard anything about Von Kempelen’s machine?",
			"choices": [{"text": "...", "next": "power"}],
		},
		"power": {
			"text": "I’ve heard something about it. It’s a very powerful thing.",
			"choices": [{"text": "...", "next": "question"}],
		},
		"question": {
			"text": "They say it was lost somewhere nearby. I really want to find it. With it, my business will take off! Have you heard anything about it?",
			"enter_actions": [{"type": "story_start", "event": "sherochka_machine"}],
		},
		"waiting": {"text": "Ehh, well, I hope you find it. I know for sure that its location is somehow connected to the economy. Good luck"},
		"found": {
			"text": "What? YOU FOUND IT? WHERE? Thank you, {player_name}, I’m already running - my gold!!!",
			"finish_actions": [{"type": "story_reward", "event": "sherochka_machine",
				"outcome": "away", "mult": 0.0}],
		},
		"broken": {
			"text": "YOU BROKE IT?!!? WHAT HAVE YOU DONE?! Fuck, {player_name}.",
			"choices": [{"text": "...", "next": "angry"}],
		},
		"angry": {
			"text": "Ehh... Okay, I’m not angry with you. I suspected it would turn out like this. Well, fine. I’ll trade here for now. That’s profitable too. You’re probably a rich man now....",
			"enter_actions": [{"type": "story_reward", "event": "sherochka_machine",
				"outcome": "broken", "mult": 2.0, "loyalty": -10}],
		},
	},
	"sherochka_return": {
		"intro": {
			"text": "It seems I didn’t make it in time. There was nothing but ruins there. Well, nothing can be done - all that’s left is to sell here. Thanks for the tip, {player_name}.",
			"enter_actions": [{"type": "story_reward", "event": "sherochka_return",
				"outcome": "returned", "loyalty": 5}],
		},
	},
	"pepyaka_enchant": {
		"intro": {
			"text": "Hey, {player_name}! Bring me a weapon with no enchantment on it. I'll give it a little sparkle, free of charge.",
			"enter_actions": [{"type": "story_start", "event": "pepyaka_enchant"}],
		},
		"waiting": {"text": "Just a plain weapon, dude. No glow, no enchantment."},
		"offer": {
			"text": "That weapon of yours could use a little sparkle. How about a random level one enchantment?",
			"choices": [{"text": "Enchant it.", "enchant_plain": true, "next": "reward"}, {"text": "Leave"}],
		},
		"reward": {
			"text": "There! Look at that glow. Almost as dazzling as me.",
			"enter_actions": [{"type": "story_reward", "event": "pepyaka_enchant"}],
		},
	},
	"pepyaka_special_table": {
		"intro": {
			"text": "Yo, {player_name}! You know, you've spent quite a fortune in my armory.\nAt this point, I should probably put your name on one of my tables.\nActually... That's not a bad idea.",
			"choices": [{"text": "...?", "next": "promise"}],
		},
		"promise": {
			"text": "Next time you come around, there'll be a special table just for you. Three coins a pop. Once you hit 100 loyalty with me, it's free forever.\nDon't make me regret this.",
			"choices": [{"text": "Thanks!", "actions": [{"type": "story_reward", "event": "pepyaka_special_table"}]}],
		},
	},
	"pepyaka_magic": {
		"intro": {
			"text": "You know what really pisses me off?",
			"choices": [{"text": "What?", "next": "complaint"}],
		},
		"complaint": {
			"text": "Some guy buys an enchanted weapon from me, comes back ten minutes later and says, \"Hey, Pepyaka! Your enchantments suck!\"",
			"choices": [{"text": "...", "next": "potato"}],
		},
		"potato": {
			"text": "Dude, you have the magical potential of a fucking potato.",
			"choices": [{"text": "...", "next": "lesson"}],
		},
		"lesson": {
			"text": "Enchantments draw their power from YOU. The more magic you have, the stronger their effects. Same goes for some of your abilities.",
			"choices": [{"text": "...", "next": "deal"}],
		},
		"deal": {
			"text": "Tell you what. Get your Magic up to 2 and come back. I'll give you something to play with.",
			"choices": [{"text": "Deal.", "actions": [{"type": "story_start", "event": "pepyaka_magic"}]}],
		},
		"waiting": {"text": "Still a potato, huh? Try praying to the god of magic."},
		"reward": {
			"text": "NOW we're talking! Here, try this.\nAnd if anyone asks, tell them I made the best enchanted weapons in the world. Because I do.",
			"enter_actions": [{"type": "story_reward", "event": "pepyaka_magic", "loyalty": 3}],
		},
	},
	"erik_spending": {
		"intro": {
			"text": "Hey, dude... Wanna know a little secret?",
			"choices": [{"text": "...", "next": "gift"}],
		},
		"gift": {
			"text": "The more money you spend with the traders, the more stuff they'll put out for you. More tables, better goods, all that fancy stuff, y'know?\nHere, take five coins. Go spend 'em somewhere nice, man.",
			"enter_actions": [{"type": "story_reward", "event": "erik_spending", "coins": 5, "coin_throw_interval": 0.1}],
			"choices": [{"text": "Thanks."}],
		},
	},
	"erik_redeposit": {
		"intro": {
			"text": "Dude... I literally just gave you that money. Hehehe... You know what? I respect that. Here's a little extra.",
		},
	},
	"erik_cards": {
		"intro": {
			"text": "Dude, those playing cards are cursed. Pick one up and it starts attracting other cards. That's how I ended up with a full deck.",
			"choices": [{"text": "...", "next": "interest"}],
		},
		"interest": {
			"text": "Oh, and your account earned a little interest. Two coins, man. Don't spend 'em all in one place.",
			"enter_actions": [{"type": "story_reward", "event": "erik_cards", "coins": 2, "coin_throw_interval": 0.2}],
		},
	},
	"erik_maria": {
		"intro": {
			"text": "Hey, dude... Ever wondered why your money stays in the bank even after you die?",
			"choices": [{"text": "...", "next": "contract"}],
		},
		"contract": {
			"text": "I made a deal with Maria, the goddess of life and fertility. She keeps your savings safe, and every time you come back, she takes a little bit of my life.\nAnd, uh... you've been dying a lot lately, man.",
			"choices": [{"text": "...", "next": "request"}],
		},
		"request": {
			"text": "Could you, like... kill her for me?\nThey say she likes people who take good care of themselves. Try getting through a few floors without a scratch.",
			"choices": [{"text": "...", "next": "warning"}],
		},
		"warning": {
			"text": "Oh, and stay away from Keres. Once you've visited him, she won't even look at you, dude.",
			"choices": [{"text": "Alright.", "actions": [{"type": "story_start", "event": "erik_maria"}]}],
		},
		"waiting": {"text": "Hey, man... Could you try dying a little less while you're working on it?"},
		"blocked": {"text": "Dude... I can smell Keres on you. Maria ain't gonna show up now."},
		"defeated": {
			"text": "Hey, dude... Any news?",
			"choices": [{"text": "Maria is dead.", "next": "reward"}],
		},
		"reward": {
			"text": "Holy shit, dude. You actually did it.\nHehehe... I think I'm gonna live.\nHere, five coins on me. And I've made a little more room for your deposits. Thanks, man.",
			"enter_actions": [{"type": "story_reward", "event": "erik_maria", "bank_reward": 5}],
		},
	},
	"pepyaka_soul": {
		"intro": {
			"text": "{player_name}... When I was very young, I made a stupid mistake. And I understand everything. I live with it, but...",
			"choices": [{"text": "...", "next": "iterations"}],
		},
		"iterations": {
			"text": "Listen, there are still quite a lot of iterations of you around here anyway. Couldn't you spend one on me?",
			"choices": [{"text": "...", "next": "god"}],
		},
		"god": {
			"text": "I wanted to win a dance battle and... sold my soul to the [color=#ec6069][shake rate=22 level=6][wave amp=14 freq=5]god of flesh, fear, and death.[/wave][/shake][/color]",
			"choices": [{"text": "...", "next": "kill"}],
		},
		"kill": {
			"text": "Um... Could you get it back for me? All you have to do is [shake rate=22 level=8]kill a god.[/shake]",
			"choices": [{"text": "...", "next": "waiting"}],
		},
		"waiting": {
			"text": SOUL_REQUEST,
			"enter_actions": [{"type": "story_start", "event": "pepyaka_soul"}],
		},
		"free": {
			"text": "Um... Could you get it back for me?",
			"choices": [{"text": "Your soul is free.", "next": "reward"}],
		},
		"reward": {
			"text": "Ohhhh, thank you, {player_name}! I’ll never forget this. Here, take whatever you want.",
			"enter_actions": [{"type": "story_reward", "event": "pepyaka_soul",
				"mult": 0.0, "loyalty": 20}],
		},
	},
}


static func _kills() -> int:
	return int(StatsManager.get_stat_display("kills").value)


static func start(event: String) -> void:
	if GameState.trader_story.has(event) or not GameState.is_dialog_event_active(event):
		return
	if event == "sherochka_monsters":
		GameState.trader_story[event] = _kills() + KILL_GOAL
	else:
		GameState.trader_story[event] = "waiting"
	GameState.save_persistent_state()


static func is_ready(event: String) -> bool:
	match event:
		"pepyaka_enchant":
			var player := DungeonManager.host_player
			return player != null and player.shot_scene != null and player.shot_enchantment == null
		"pepyaka_magic":
			var player := DungeonManager.host_player
			return player != null and StatManager.get_stat(player, "magic") >= MAGIC_REQUIRED
		"erik_maria":
			return GameState.trader_story.get(event) == "defeated"
		"sherochka_monsters":
			return _kills() >= int(GameState.trader_story[event])
		"sherochka_torch":
			return torch_index() >= 0
		"sherochka_machine":
			return AchievementManager.is_unlocked("von_kempelens_machine")
		"pepyaka_soul":
			return GameState.trader_story.get(event) == "free"
	return false


static func dialog(event: String) -> Dictionary:
	var nodes: Dictionary = NODES[event].duplicate(true)
	var started := GameState.trader_story.has(event)
	var page := "waiting" if started else "intro"
	match event:
		"pepyaka_enchant":
			if is_ready(event):
				page = "offer"
		"pepyaka_magic":
			if is_ready(event):
				if started:
					page = "reward"
				else:
					nodes.deal.choices[0].next = "reward"
		"erik_maria":
			var world := GameState.get_tree().current_scene
			if is_ready(event):
				page = "defeated"
			elif started and "extra_floor" in world and world.extra_floor.maria_blocked:
				page = "blocked"
		"sherochka_monsters":
			if started and is_ready(event):
				page = "reward"
			else:
				var remaining := int(GameState.trader_story.get(event, _kills() + KILL_GOAL)) - _kills()
				nodes[page].text += "\nEnemies killed: %d/%d" % [maxi(0, KILL_GOAL - remaining), KILL_GOAL]
		"sherochka_torch":
			if is_ready(event):
				page = "intro"
		"sherochka_machine":
			if is_ready(event):
				nodes.question.choices = MACHINE_ANSWERS
				if started:
					page = "question"
		"pepyaka_soul":
			if is_ready(event):
				page = "free"
			elif started and randi() % 3 == 0:
				# An active quest normally blocks the idle pool.
				nodes.waiting.text = GODS_IDLE
	return {"start": page, "nodes": nodes}


static func enchant_plain_weapon() -> bool:
	if not GameState.is_dialog_event_active("pepyaka_enchant") or not is_ready("pepyaka_enchant"):
		return false
	var choices := EquipManager.get_enchantment_templates().filter(
		func(template: EnchantmentResource) -> bool: return not template is PoisonEnchantment)
	if choices.is_empty():
		return false
	var enchantment: EnchantmentResource = choices.pick_random().duplicate(true)
	enchantment.level = 1
	return EquipManager.enchant_equipped_weapon(DungeonManager.host_player, enchantment)


static func torch_index() -> int:
	for index in range(DungeonManager.host_player.inventory.inventory_pickups.size() - 1, -1, -1):
		if DungeonManager.host_player.inventory.inventory_pickups[index].id == "torch":
			return index
	return -1


static func give_torch(world: Node) -> bool:
	var index := torch_index()
	if index < 0 or DungeonManager.host_player.inventory.reroll_active or not GameState.is_dialog_event_active("sherochka_torch"):
		return false
	if DungeonManager.host_player.inventory.remove_item_copy("torch") == null:
		return false
	DungeonManager.host_player.inventory.remove_inventory_pickup_at(DungeonManager.host_player, index)
	return true


## Count actual first entries, never floor generation, re-entry or reloading a checkpoint.
static func visit_id(world: Node) -> String:
	return "%s:%s" % [world.run_id, world.current_floor]


static func stock_multiplier(trader: String, world: Node) -> float:
	var stock: Dictionary = GameState.trader_story.get(trader + "_stock", {})
	if not stock.is_empty() and stock.visit == visit_id(world):
		return stock.mult
	return 1.0


static func is_absent(world: Node) -> bool:
	var state := GameState.trader_story
	return state.get("machine_outcome") == "away" and (state.visits_left > 0 \
		or state.last_visit == visit_id(world))


static func visit_empty_shop(world: Node) -> bool:
	if not is_absent(world):
		return false
	var state := GameState.trader_story
	var visit := visit_id(world)
	if state.last_visit != visit:
		state.last_visit = visit
		state.visits_left -= 1
		GameState.save_persistent_state()
	return true
