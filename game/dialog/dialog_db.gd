extends Node
## Авторский скрипт диалогов: ивенты, триггеры, деревья реплик, idle-пулы.
## Править контент здесь. Торговцы: sherochka | pepyaka | erik

var is_dialog_open: bool = false
var is_minigame_open: bool = false

const DodgeRun := preload("res://z_mini_games/dodge-the-creeps/main.gd")
const MINIGAME_LOYALTY_THRESHOLDS := {
	DodgeRun.Mode.EASY: 10,
	DodgeRun.Mode.SHORT: 30,
	DodgeRun.Mode.FULL: 50,
}
const DANCE_LOYALTY_THRESHOLDS := [15, 35, 55]
const BobrHunt := preload("res://z_mini_games/bobrinaya-ohota/hunt.gd")
const REWARD_COIN := preload("res://game/objects/coins/Coin.tscn")
const BOBR_LOYALTY_THRESHOLDS := {
	BobrHunt.Mode.SHORT: 5,
	BobrHunt.Mode.SHORTENED: 25,
	BobrHunt.Mode.FULL: 45,
}
const BOBR_LOCKED_TEXT := "The hunt is closed on this floor, dude. Try again on the next one."
const Story := preload("res://game/dialog/trader_story.gd")

## Anton: подряд idle-разговоры с одним и тем же торговцем (один экземпляр в комнате).
var _anton_focus_id: int = 0
var _anton_idle_streak: int = 0
## При нескольких незакрытых заданиях даём обсудить каждое по очереди.
var _recent_topics: Dictionary = {}

## event_id → { trader, priority, dialog, trigger }
## Квесты мини-игры задают режим, условия и предыдущий квест вместо метода trigger.
const EVENTS := {
	"sherochka_monsters": {
		"trader": "sherochka", "priority": 59, "dialog": "sherochka_monsters", "loyalty": 15,
	},
	"sherochka_torch": {
		"trader": "sherochka", "priority": 58, "dialog": "sherochka_torch", "loyalty": 25,
	},
	"sherochka_iteration": {
		"trader": "sherochka", "priority": 57, "dialog": "sherochka_iteration", "loyalty": 40,
	},
	"sherochka_double": {
		"trader": "sherochka", "priority": 56, "dialog": "sherochka_double", "loyalty": 60,
	},
	"sherochka_machine": {
		"trader": "sherochka", "priority": 55, "dialog": "sherochka_machine", "loyalty": 75,
	},
	"sherochka_return": {
		"trader": "sherochka", "priority": 110, "dialog": "sherochka_return",
		"trigger": "trig_sherochka_return",
	},
	"pepyaka_enchant": {
		"trader": "pepyaka", "priority": 74, "dialog": "pepyaka_enchant", "loyalty": 25,
	},
	"pepyaka_special_table": {
		"trader": "pepyaka", "priority": 73, "dialog": "pepyaka_special_table", "loyalty": 41,
	},
	"pepyaka_magic": {
		"trader": "pepyaka", "priority": 72, "dialog": "pepyaka_magic", "loyalty": 45,
	},
	"pepyaka_soul": {
		"trader": "pepyaka", "priority": 70, "dialog": "pepyaka_soul", "loyalty": 70,
	},
	"erik_spending": {
		"trader": "erik", "priority": 65, "dialog": "erik_spending", "loyalty": 20,
	},
	"erik_cards": {
		"trader": "erik", "priority": 59, "dialog": "erik_cards", "loyalty": 40,
	},
	"erik_maria": {
		"trader": "erik", "priority": 58, "dialog": "erik_maria", "loyalty": 65,
	},
	"sherochka_first_talk": {
		"trader": "sherochka",
		"priority": 100,
		"dialog": "sherochka_first_talk",
		"trigger": "trig_sherochka_first_talk",
	},
	"pepyaka_first_talk": {
		"trader": "pepyaka",
		"priority": 100,
		"dialog": "pepyaka_first_talk",
		"trigger": "trig_pepyaka_first_talk",
	},
	"pepyaka_loyal_friend": {
		"trader": "pepyaka",
		"priority": 80,
		"dialog": "pepyaka_loyal_friend",
		"trigger": "trig_pepyaka_loyal_friend",
	},
	"pepyaka_dance_1": {
		"trader": "pepyaka", "priority": 50, "dialog": "pepyaka_dance_1",
		"minigame_mode": 0, "after": "pepyaka_first_talk", "loyalty_stat": "armory_loyalty",
	},
	"pepyaka_dance_2": {
		"trader": "pepyaka", "priority": 50, "dialog": "pepyaka_dance_2",
		"minigame_mode": 1, "after": "pepyaka_dance_1", "loyalty_stat": "armory_loyalty",
	},
	"pepyaka_dance_3": {
		"trader": "pepyaka", "priority": 50, "dialog": "pepyaka_dance_3",
		"minigame_mode": 2, "after": "pepyaka_dance_2", "loyalty_stat": "armory_loyalty",
	},
	"erik_first_talk": {
		"trader": "erik",
		"priority": 100,
		"dialog": "erik_first_talk",
		"trigger": "trig_erik_first_talk",
	},
	"erik_rich_customer": {
		"trader": "erik",
		"priority": 70,
		"dialog": "erik_rich_customer",
		"trigger": "trig_erik_rich_customer",
	},
	"sherochka_coin_favor": {
		"trader": "sherochka",
		"priority": 60,
		"dialog": "sherochka_coin_favor",
		"trigger": "trig_sherochka_coin_favor",
	},
	"sherochka_dodge_easy": {
		"trader": "sherochka",
		"priority": 50,
		"dialog": "sherochka_dodge_easy",
		"minigame_mode": DodgeRun.Mode.EASY,
		"after": "sherochka_first_talk",
		"loyalty_stat": "shop_loyalty",
		"reward_tier": 1,
	},
	"sherochka_dodge_short": {
		"trader": "sherochka",
		"priority": 50,
		"dialog": "sherochka_dodge_short",
		"minigame_mode": DodgeRun.Mode.SHORT,
		"after": "sherochka_dodge_easy",
		"loyalty_stat": "shop_loyalty",
		"reward_tier": 2,
	},
	"sherochka_dodge_full": {
		"trader": "sherochka",
		"priority": 50,
		"dialog": "sherochka_dodge_full",
		"minigame_mode": DodgeRun.Mode.FULL,
		"after": "sherochka_dodge_short",
		"loyalty_stat": "shop_loyalty",
		"reward_tier": 3,
	},
	"erik_secret_doors": {
		"trader": "erik",
		"priority": 60,
		"dialog": "erik_secret_doors",
		"trigger": "trig_erik_secret_doors",
	},
	"erik_bobr": {
		"trader": "erik",
		"priority": 50,
		"dialog": "erik_bobr",
		"minigame_mode": BobrHunt.Mode.SHORT,
		"after": "erik_first_talk",
		"loyalty_stat": "bank_loyalty",
		"reward_coins": 1,
	},
	"erik_bobr_shortened": {
		"trader": "erik",
		"priority": 50,
		"dialog": "erik_bobr_shortened",
		"minigame_mode": BobrHunt.Mode.SHORTENED,
		"after": "erik_bobr",
		"loyalty_stat": "bank_loyalty",
		"reward_coins": 3,
		"coin_throw_interval": 1.0,
	},
	"erik_bobr_full": {
		"trader": "erik",
		"priority": 50,
		"dialog": "erik_bobr_full",
		"minigame_mode": BobrHunt.Mode.FULL,
		"after": "erik_bobr_shortened",
		"loyalty_stat": "bank_loyalty",
		"reward_coins": 6,
		"coin_throw_interval": 0.2,
		"bank_reward": 5,
	},
}

const DIALOGS := {
	"pepyaka_idle_gods": {"start": "n0", "nodes": {"n0": {"text": Story.GODS_IDLE}}},
	"erik_idle_maria": {"start": "n0", "nodes": {"n0": {"text": "Go ahead, die as much as you want. We're good now, hehehe."}}},
	"sherochka_idle_4": {"start": "n0", "nodes": {"n0": {"text": "I always have everything you need! :)"}}},
	"sherochka_idle_5": {"start": "n0", "nodes": {"n0": {"text": "Items, potions, come on over, buy something"}}},
	"sherochka_idle_6": {"start": "n0", "nodes": {"n0": {"text": "I don’t ask how you come back after death, and you don’t ask how I become small again. OK?"}}},
	"sherochka_idle_machine": {"start": "n0", "nodes": {"n0": {"text": "I haven’t forgotten how you broke the machine of my dreams..."}}},
	"erik_idle_2": {"start": "n0", "nodes": {"n0": {"text": "Pack says “smoking kills”, man. Yeah, and my wallet’s dying faster, hehehe..."}}},
	"erik_idle_3": {"start": "n0", "nodes": {"n0": {"text": "Don’t keep all your eggs in one bank. What nonsense, you can keep everything in mine!"}}},
	"erik_idle_4": {"start": "n0", "nodes": {"n0": {"text": "Money loves silence. The less they talk about it, the longer it stays."}}},
	"sherochka_dodge_easy": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Hey, {player_name}! My friend, Bug, is being attacked by creeps. Help him!",
				"choices": [
					{"text": "Help him!", "play_minigame": true},
					{"text": "Help him later...", "next": "", "actions": [{"type": "end"}]},
				],
			},
			"win": {"text": "Thanks! I hope he doesn't get into trouble again. Take this."},
		},
	},
	"sherochka_dodge_short": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "You won't believe it, it happened again. It seems like this time, Bug and I were attacked by a whole horde of damn creeps! Help, pls",
				"choices": [
					{"text": "Play", "play_minigame": true},
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
			"win": {"text": "All three rounds! Nice dodging, {player_name}."},
		},
	},
	"sherochka_dodge_full": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Gad dem, oh shchish, fucking fuck, it seems we have a real invasion!",
				"choices": [
					{"text": "What's wrong?", "next": "n1"},
				],
			},
			"n1": {
				"text": "We can't do it without your help, help us avoid the creeps and I will thank you generously",
				"choices": [
					{"text": "Play", "play_minigame": true},
					{"text": "Later", "next": "", "actions": [{"type": "end"}]},
				],
			},
			"win": {"text": "You made it past the boss! If you want to help us for free, then come whenever you want"},
		},
	},
	"sherochka_first_talk": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Oh! A new face. I'm Sherochka. Welcome to my shop!",
				"choices": [
					{"text": "Nice to meet you!", "next": "n1", "actions": [{"type": "loyalty", "stat": "shop_loyalty", "delta": 1}]},
					{"text": "Just browsing.", "next": "n2", "actions": []},
				],
			},
			"n1": {
				"text": "Hehe, come back often - I save the good stuff for friends.",
				"choices": [
					{"text": "I will!", "next": "", "actions": [{"type": "complete_event", "event": "sherochka_first_talk"}, {"type": "end"}]},
				],
			},
			"n2": {
				"text": "The wares aren't going anywhere... probably.",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "complete_event", "event": "sherochka_first_talk"}, {"type": "end"}]},
				],
			},
		},
	},
	"sherochka_idle_0": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Need anything shiny today?",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"sherochka_idle_1": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "The best way to spend money is with me",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"sherochka_idle_2": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Hey, I have items for every taste",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"sherochka_idle_3": {
		"start": "n0",
		"nodes": {
			"n0": {
# "text": "There's nothing I don't have, [shake rate=28 level=10]{player_name}[/shake] — [wave amp=20 freq=8] abc wave[/wave] — [tornado radius=6 freq=8] abc tornado[/tornado]
				"text": "There's nothing I don't have, [shake rate=25 level=8	]{player_name}[/shake]",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"sherochka_coin_favor": {
		"start": "n0",
		"nodes": {
			"n0": {
				"offers_minigame": true,
				"text": "Hey {player_name}... lend me some coins? I'll make it worth your while.",
				"choices": [
					{
						"text": "Give 3 coins",
						"next": "n1",
						"require": [{"type": "coins", "amount": 3}],
						"actions": [{"type": "spend_coins", "amount": 3}],
					},
					{
						"text": "Give 5 coins",
						"next": "n2",
						"require": [{"type": "coins", "amount": 5}],
						"actions": [{"type": "spend_coins", "amount": 5}],
					},
					{"text": "Not now", "next": "", "actions": [{"type": "end"}]},
				],
			},
			"n1": {
				"text": "Really thanks. I have a little something back.",
				"enter_actions": [{"type": "throw_random_item", "pool": "shop", "tiers": [1]}],
				"choices": [
					{"text": "Thanks", "next": "", "actions": [
						{"type": "complete_event", "event": "sherochka_coin_favor"},
						{"type": "end"},
					]},
				],
			},
			"n2": {
				"text": "You're a gem :D\nHere — a little something back!",
				"enter_actions": [{"type": "throw_random_item", "pool": "shop", "tiers": [2]}],
				"choices": [
					{"text": "Thanks", "next": "", "actions": [
						{"type": "complete_event", "event": "sherochka_coin_favor"},
						{"type": "loyalty", "stat": "shop_loyalty", "delta": 2},
						{"type": "end"},
					]},
				],
			},
		},
	},
	"pepyaka_first_talk": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "YO! Pepyaka's armory. You look like you need powerfully bullets",
				"choices": [
					{"text": "What do you have?", "next": "n1"},
					{"text": "Maybe later.", "next": "n1"},
				],
			},
			"n1": {
				"text": "Stick around, man. Loyalty gets you better deal",
				"choices": [
					{"text": "Got it", "next": "", "actions": [{"type": "complete_event", "event": "pepyaka_first_talk"}, {"type": "end"}]},
				],
			},
		},
	},
	"pepyaka_loyal_friend": {
		"start": "n0",
		"nodes": {
			"n0": {
				"offers_minigame": true,
				"text": "You've been a good guy. Here - a little discount, on the house",
				"choices": [
					{"text": "Thanks!", "next": "", "actions": [
						{"type": "armory_discount", "mult": 0.5},
						{"type": "complete_event", "event": "pepyaka_loyal_friend"},
						{"type": "end"},
					]},
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"pepyaka_dance_1": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Hey, {player_name}! Think you can take on the dance champion? There’s no way you can beat me! But you’re welcome to try.",
				"choices": [{"text": "Dance Battle", "play_minigame": true}, {"text": "Later", "next": ""}],
			},
			"win": {"text": "Alright, you’ve got rhythm. Next time, I’m using both feet! Here’s a little discount. Let me help a budding dancer get kitted out!"},
		},
	},
	"pepyaka_dance_2": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "You’re just in time. I’m getting ready for the next dance battle competition. One of my favorite tracks is about to play. Want to practice with me?",
				"choices": [{"text": "Dance Battle", "play_minigame": true}, {"text": "Later", "next": ""}],
			},
			"win": {"text": "Yo, cool. But you do realize I was only dancing at half-strength, right? I was just practicing some new moves. Listen, don’t even bother showing up to the dance tournament, you won’t stand a chance, especially against me. Take this gift of enchantments and get lost."},
		},
	},
	"pepyaka_dance_3": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Hey, so you actually decided to show up for the dance battle? I’ve been winning here for six years in a row. But since you’ve made it to the finals... DJ, CRANK UP THE TUNES!!",
				"choices": [{"text": "Dance Battle", "play_minigame": true}, {"text": "Later", "next": ""}],
			},
			"win": {"text": "That’s incredible! Wait, hold on. You got lucky! What? You’re giving the prize to him? That’s fuuuing buuuuhit. You know what? Fine. That was genuinely cool. You’re the champion now. These things are yours. I guess I need to train more. Next year, you won’t stand a chance. If you ever want to train, I’m always down)"},
		},
	},
	"pepyaka_idle_0": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Sharpen your resolve before your blade",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"pepyaka_idle_1": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "What? I make perfect waves with my hands",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"pepyaka_idle_2": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "I am a multiple champion of the dance cup!",
				"choices": [
					{"text": "Wow!", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"pepyaka_idle_3": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "You'll never beat me in a dance battle",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"pepyaka_idle_4": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "I once won the cup as The World's Best Weapon Maker. However, I need to work hard to show everything I have.",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"pepyaka_idle_5": {
		"start": "n0", "nodes": {"n0": {"text": "Oh yeah, did you see those moves? Man, I’m good!"}},
	},
	"pepyaka_idle_6": {
		"start": "n0", "nodes": {"n0": {"text": "Flex, Body roll, yeaah boyy"}},
	},
	"pepyaka_idle_7": {
		"start": "n0", "nodes": {"n0": {"text": "I’m a natural-born dancer, baby."}},
	},
	"pepyaka_idle_8": {
		"start": "n0", "nodes": {"n0": {"text": "I’m a six-time champion. Are you envious of me?"}},
	},
	"erik_first_talk": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "[shake rate=28 level=10]Yo...[/shake] name's Erik, I keep the coins safe, y'know, just drop 'em on the table, dude, and like... withdraw whenever, whenever you feel it, y'know?",
				"choices": [
					{"text": "Good to know.", "next": "n1", "actions": []},
					{"text": "Leave", "next": "", "actions": [{"type": "complete_event", "event": "erik_first_talk"}, {"type": "end"}]},
				],
			},
			"n1": {
				"text": "Hey, don't lose your head out there, bro... like... the vault? It stays put, man. i-it's not goin' anywhere it's a vault, dude",
				"choices": [
					{"text": "Bye", "next": "", "actions": [{"type": "complete_event", "event": "erik_first_talk"}, {"type": "end"}]},
				],
			},
		},
	},
	"erik_rich_customer": {
		"start": "n0",
		"nodes": {
			"n0": {
				"offers_minigame": true,
				"text": "Loyalty's a big deal, dude. The more you pay up or help folks out, the more doors open for ya. Just play nice and the traders'll hook you up big time. Maybe I'll even lend a hand or somethin', man.",
				"choices": [
					{"text": "----", "next": "", "actions": [
						{"type": "give_item", "id": "heal"},
						{"type": "complete_event", "event": "erik_rich_customer"},
						{"type": "end"},
					]},
					{"text": "Maybe later", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"erik_secret_doors": {
		"start": "n0",
		"nodes": {
			"n0": {
				"offers_minigame": true,
				"text": "Yo {player_name}... you've been droppin' serious coin with me, dude. Like... a lot. So uh... tip from your banker, man?\nKeep an eye out for secret doors - the barricaded ones, y'know? They ain't just walls. Shoot 'em to open",
				"choices": [
					{"text": "Got it", "next": "", "actions": [
						{"type": "complete_event", "event": "erik_secret_doors"},
						{"type": "end"},
					]},
				],
			},
		},
	},
	"erik_bobr": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Hey, {player_name}... wanna try to hunt beavers? B to shoot by the way.",
				"choices": [
					{"text": "Play", "play_minigame": true},
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
			"win": {"text": "You made it through the hunt, dude. Nicely done."},
			"locked": {"text": BOBR_LOCKED_TEXT},
		},
	},
	"erik_bobr_shortened": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Ready for a longer hunt, dude? Keep an eye out for ammo.",
				"choices": [
					{"text": "Play", "play_minigame": true},
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
			"win": {"text": "Well f*ck bro, really yo did it, yo. Here's your percentage, bro"},
			"locked": {"text": BOBR_LOCKED_TEXT},
		},
	},
	"erik_bobr_full": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Hey, man, you ready for some real, damn, hunting, yo? You really showed out, bro, that time, you... you... come on, let’s just get this over with, bro!?",
				"choices": [
					{"text": "Play", "play_minigame": true},
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
			"win": {
				"text": "Damn, wow, you’re really cool, man, be careful with your gun, you know that’s illegal, bro? Man, now the cops are gonna come after me, bro, seriously.",
				"completes_minigame": false,
				"choices": [{"text": "...", "next": "win_worried"}],
			},
			"win_worried": {
				"text": "Damn, what am I supposed to do now? Oh, fuck... Damn, take this money.",
				"choices": [{"text": "...", "next": "win_money"}],
			},
			"win_money": {
				"text": "TAKE THESE FUCKING MONEY AND RUN AWAY, launder it however you want, you don’t even know me. GET THE HELL OUT, DUDE, DUDE, REALLY.",
				"choices": [{"text": "...", "next": "win_final"}],
			},
			"win_final": {
				"text": "Damn, bro, you messed up. How many bodies are there, damn it..?",
				"completes_minigame": true,
			},
			"locked": {"text": BOBR_LOCKED_TEXT},
		},
	},
	"erik_idle_0": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "The vault's secure, man, solid. but your pockets? Ehh... not so much, [wave amp=20 freq=8]hehehe... bummer[/wave], dude...",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
	"erik_idle_1": {
		"start": "n0",
		"nodes": {
			"n0": {
				"text": "Interest? Pfft haha.., na-ah... like money? That's interest enough, dude",
				"choices": [
					{"text": "Leave", "next": "", "actions": [{"type": "end"}]},
				],
			},
		},
	},
}

const IDLE := {
	"sherochka": ["sherochka_idle_0", "sherochka_idle_1", "sherochka_idle_2", "sherochka_idle_3",
		"sherochka_idle_4", "sherochka_idle_5", "sherochka_idle_6"],
	"pepyaka": ["pepyaka_idle_0", "pepyaka_idle_1", "pepyaka_idle_2", "pepyaka_idle_3", "pepyaka_idle_4",
		"pepyaka_idle_5", "pepyaka_idle_6", "pepyaka_idle_7", "pepyaka_idle_8"],
	"erik": ["erik_idle_0", "erik_idle_1", "erik_idle_2", "erik_idle_3", "erik_idle_4"],
}


func _ready() -> void:
	GameState.dialog_events_changed.connect(_sync_minigame_chains_completed)
	_sync_minigame_chains_completed()


## A trader offers new quests only on the first visit to their stock this floor.
func enter_trader_room(trader_id: String) -> void:
	if (not GameState.RELEASE_MODE and not Coop.playing) or trader_id in GameState.visited_traders:
		return
	GameState.visited_traders.append(trader_id)
	_recent_topics.erase(trader_id)
	var world := get_tree().current_scene
	var absent := trader_id == "sherochka" and Story.visit_empty_shop(world)
	for event_id in EVENTS.keys():
		var data: Dictionary = EVENTS[event_id]
		if absent or data.trader != trader_id or GameState.is_dialog_event_completed(event_id):
			continue
		var eligible: bool
		if data.has("minigame_mode"):
			var loyalty := StatsManager.get_stat_display(data["loyalty_stat"])
			var mode: int = data.minigame_mode
			var threshold: int
			match trader_id:
				"pepyaka": threshold = DANCE_LOYALTY_THRESHOLDS[mode]
				"erik": threshold = BOBR_LOYALTY_THRESHOLDS[mode]
				_: threshold = MINIGAME_LOYALTY_THRESHOLDS[mode]
			eligible = GameState.is_dialog_event_completed(data["after"]) \
				and float(loyalty.get("value", 0.0)) >= threshold
		elif data.has("loyalty"):
			var stat: String = {"sherochka": "shop_loyalty", "pepyaka": "armory_loyalty", "erik": "bank_loyalty"}[trader_id]
			eligible = GameState.trader_story.has(event_id) or StatsManager.get_stat_display(stat).value >= data.loyalty
		else:
			var trigger_name := str(data.get("trigger", ""))
			if not has_method(trigger_name):
				push_warning("DialogDB: missing trigger method '%s'" % trigger_name)
				continue
			eligible = call(trigger_name)
		if eligible:
			GameState.activate_dialog_event(event_id)
	if is_instance_valid(world) and "run_id" in world and "current_floor" in world:
		RunSave.update_trader_visits(world.run_id, world.current_floor)


func has_pending_event_for(trader_id: String) -> bool:
	for event_id in GameState.active_dialog_events:
		var data: Dictionary = EVENTS.get(event_id, {})
		if str(data.get("trader", "")) == trader_id:
			return true
	return false


## Returns { "dialog_id": String, "event_id": String } — event_id empty for idle.
func pick_dialog_for(trader_id: String, actor: Node = DungeonManager.local_player) -> Dictionary:
	if actor != DungeonManager.host_player:
		var idle: Array = IDLE.get(trader_id, [])
		return {"dialog_id": "" if idle.is_empty() else idle.pick_random(), "event_id": ""}
	var best_id := ""
	var best_priority := -999999
	var recent: Array = _recent_topics.get(trader_id, [])
	for event_id in GameState.active_dialog_events:
		var data: Dictionary = EVENTS.get(event_id, {})
		if str(data.get("trader", "")) != trader_id:
			continue
		var priority := _topic_priority(event_id)
		var index := recent.find([event_id, priority])
		if index >= 0:
			priority = -1 - index
		if priority > best_priority:
			best_priority = priority
			best_id = event_id
	if not best_id.is_empty():
		var ev: Dictionary = EVENTS[best_id]
		return {"dialog_id": str(ev.get("dialog", "")), "event_id": best_id}

	var idle_pool: Array = IDLE.get(trader_id, []).duplicate()
	if trader_id == "sherochka" and GameState.trader_story.get("machine_outcome") == "broken":
		idle_pool.append("sherochka_idle_machine")
	if trader_id == "pepyaka" and GameState.is_dialog_event_completed("pepyaka_dance_3"):
		idle_pool.erase("pepyaka_idle_3")
	if trader_id == "pepyaka" and (GameState.trader_story.has("pepyaka_soul") \
			or GameState.is_dialog_event_completed("pepyaka_soul")):
		idle_pool.append("pepyaka_idle_gods")
	if trader_id == "erik" and GameState.is_dialog_event_completed("erik_maria"):
		idle_pool.append("erik_idle_maria")
	if idle_pool.is_empty():
		return {"dialog_id": "", "event_id": ""}
	var pick: String = str(idle_pool[randi() % idle_pool.size()])
	return {"dialog_id": pick, "event_id": ""}


func _topic_priority(event_id: String) -> int:
	if GameState.trader_story.has(event_id):
		return 90 if Story.is_ready(event_id) else 10
	return EVENTS[event_id].priority


func _remember_topic(trader_id: String, event_id: String) -> void:
	if event_id.is_empty():
		return
	var has_story := GameState.active_dialog_events.any(func(id: String) -> bool:
		return Story.NODES.has(id) and EVENTS[id].trader == trader_id)
	if not has_story:
		_recent_topics.erase(trader_id)
		return
	var recent: Array = _recent_topics.get(trader_id, [])
	# A newly completed objective is a fresh topic even if we just saw its reminder.
	var topic := [event_id, _topic_priority(event_id)]
	recent.erase(topic)
	recent.append(topic)
	_recent_topics[trader_id] = recent


func get_dialog(dialog_id: String) -> Dictionary:
	if Story.NODES.has(dialog_id):
		return Story.dialog(dialog_id)
	return DIALOGS.get(dialog_id, {})


func trig_sherochka_return() -> bool:
	return GameState.trader_story.get("machine_outcome") == "away" \
		and not Story.is_absent(get_tree().current_scene)


func record_keres_victory() -> void:
	if GameState.trader_story.get("pepyaka_soul") == "waiting":
		GameState.trader_story["pepyaka_soul"] = "free"
		GameState.save_persistent_state()


func record_maria_victory() -> void:
	if GameState.trader_story.get("erik_maria") == "waiting":
		GameState.trader_story["erik_maria"] = "defeated"
		GameState.save_persistent_state()


func get_minigame_mode(event_id: String) -> int:
	var event: Dictionary = EVENTS.get(event_id, {})
	return event.get("minigame_mode", -1)


func is_bobr_locked() -> bool:
	var dungeon := get_tree().current_scene
	return is_instance_valid(dungeon) and "bobr_floor_losses" in dungeon \
		and dungeon.bobr_floor_losses >= BobrHunt.MAX_LOSSES


func complete_minigame_quest(event_id: String, focus_node: Node2D) -> void:
	if get_minigame_mode(event_id) == -1 or not GameState.is_dialog_event_active(event_id) \
			or GameState.is_dialog_event_completed(event_id):
		return
	var event: Dictionary = EVENTS[event_id]
	if event.trader == "pepyaka":
		if event_id == "pepyaka_dance_2":
			if not EquipManager.enchant_equipped_weapon(DungeonManager.host_player):
				push_warning("Pepyaka: no equipped weapon to enchant.")
				return
		else:
			var armory := focus_node.get_parent() if is_instance_valid(focus_node) else null
			if not is_instance_valid(armory) or not armory.has_method("reward_dance_win"):
				push_warning("Pepyaka: missing armory for the dance reward.")
				return
			armory.reward_dance_win(event_id == "pepyaka_dance_3")
	GameState.complete_dialog_event(event_id, event.get("bank_reward", 0))
	var tier: int = event.get("reward_tier", 0)
	if tier > 0:
		_throw_random_item("shop", [tier], focus_node)
	var coins: int = event.get("reward_coins", 0)
	if coins > 0:
		_throw_coins(coins, event.get("coin_throw_interval", 0.0), focus_node)


func _sync_minigame_chains_completed() -> void:
	if not AchivStatsRegistry.TRACKING_ENABLED:
		return
	var completed_traders := {}
	for event_id in EVENTS:
		var event: Dictionary = EVENTS[event_id]
		var full_mode: int = BobrHunt.Mode.FULL if event["trader"] == "erik" else DodgeRun.Mode.FULL
		if event.get("minigame_mode", -1) == full_mode \
				and GameState.is_dialog_event_completed(event_id):
			completed_traders[event["trader"]] = true
	var current := StatsManager.get_stat_display("minigame_chains_completed")
	if float(current.get("value", 0.0)) != completed_traders.size():
		StatsManager.set_statistic_value("minigame_chains_completed", completed_traders.size())


func get_pending_minigame_event(trader_id: String) -> String:
	for event_id in GameState.active_dialog_events:
		var event: Dictionary = EVENTS.get(event_id, {})
		if event.has("minigame_mode") and event["trader"] == trader_id:
			return event_id
	return ""


func get_completed_minigame_modes(trader_id: String) -> Array[int]:
	var modes: Array[int] = []
	for event_id in EVENTS:
		var event: Dictionary = EVENTS[event_id]
		if event.has("minigame_mode") and event["trader"] == trader_id \
				and GameState.is_dialog_event_completed(event_id):
			modes.append(event["minigame_mode"])
	return modes


func get_player_display_name() -> String:
	var player = DungeonManager.host_player
	if player and "player_name" in player:
		return str(player.player_name)
	return "Jonny"


## Плейсхолдеры: {player_name}, {PLAYER_NAME} (UPPERCASE).
## BBCode эффекты RichTextLabel: [shake rate=20 level=5]...[/shake], [wave], [tornado] и т.д.
func format_dialog_text(raw: String) -> String:
	var pname := get_player_display_name()
	var out := raw.replace("{player_name}", pname)
	out = out.replace("{PLAYER_NAME}", pname.to_upper())
	return out


## require: [{"type": "coins", "amount": 5}, ...]
func check_requirements(requirements: Array) -> bool:
	for req in requirements:
		if typeof(req) != TYPE_DICTIONARY:
			continue
		var t: String = str(req.get("type", ""))
		match t:
			"coins":
				if GameState.coins < int(req.get("amount", 0)):
					return false
			"bank_coins":
				if GameState.bank_coins < int(req.get("amount", 0)):
					return false
			"stat_gte":
				var key: String = str(req.get("stat", ""))
				var data: Dictionary = StatsManager.get_stat_display(key)
				if float(data.get("value", 0)) < float(req.get("amount", 0)):
					return false
			_:
				push_warning("DialogDB: unknown require type '%s'" % t)
				return false
	return true


func start_dialog(trader_id: String, focus_node: Node2D, actor: Node = DungeonManager.local_player) -> void:
	if (not GameState.RELEASE_MODE and not Coop.playing) or is_dialog_open:
		return
	var pick := pick_dialog_for(trader_id, actor)
	var dialog_id: String = str(pick.get("dialog_id", ""))
	if dialog_id.is_empty() or not (DIALOGS.has(dialog_id) or Story.NODES.has(dialog_id)):
		return
	var event_id: String = str(pick.get("event_id", ""))
	if actor == DungeonManager.host_player:
		_remember_topic(trader_id, event_id)
	_open_dialog(trader_id, dialog_id, event_id, focus_node, actor)


## Secret follow-up bypasses the normal queue and never shows a quest marker.
func reward_erik_redeposit(focus_node: Node2D) -> void:
	if is_dialog_open or not GameState.is_dialog_event_completed("erik_spending") \
			or GameState.is_dialog_event_completed("erik_redeposit"):
		return
	GameState.complete_dialog_event("erik_redeposit", 2)
	_open_dialog("erik", "erik_redeposit", "erik_redeposit", focus_node)


func _open_dialog(trader_id: String, dialog_id: String, event_id: String, focus_node: Node2D, actor: Node = DungeonManager.host_player) -> void:
	if actor == DungeonManager.host_player:
		_track_anton_streak(event_id, focus_node)
	is_dialog_open = true
	var ui_scene: PackedScene = load("res://game/dialog/dialog_ui.tscn")
	var ui = ui_scene.instantiate()
	get_tree().root.add_child(ui)
	ui.begin(trader_id, dialog_id, event_id, focus_node, {}, actor)


## Idle с тем же focus_node 10 раз подряд → Anton. Квест или другой торговец сбрасывает.
func _track_anton_streak(event_id: String, focus_node: Node2D) -> void:
	if AchievementManager.is_unlocked("Anton"):
		return
	if not event_id.is_empty():
		_anton_focus_id = 0
		_anton_idle_streak = 0
		return
	var focus_id: int = focus_node.get_instance_id() if focus_node and is_instance_valid(focus_node) else 0
	if focus_id != 0 and focus_id == _anton_focus_id:
		_anton_idle_streak += 1
	else:
		_anton_focus_id = focus_id
		_anton_idle_streak = 1
	if _anton_idle_streak >= 10:
		AchievementManager.unlock_achievement("Anton")


func apply_actions(actions: Array, focus_node: Node2D = null) -> bool:
	## Returns true if dialog should end.
	var should_end := false
	for action in actions:
		if typeof(action) != TYPE_DICTIONARY:
			continue
		var t: String = str(action.get("type", ""))
		match t:
			"story_start":
				Story.start(action.event)
			"story_reward":
				_reward_story(action, focus_node)
			"end":
				should_end = true
			"complete_event":
				GameState.complete_dialog_event(str(action.get("event", "")))
			"loyalty":
				var stat: String = str(action.get("stat", ""))
				var delta: float = float(action.get("delta", 0))
				if not stat.is_empty() and delta != 0.0:
					StatsManager.add_statistic_progress(stat, delta)
			"spend_coins":
				var amount: int = int(action.get("amount", 0))
				if amount > 0 and GameState.coins >= amount:
					GameState.add_coins(-amount)
					SoundManager.play_coins(mini(amount, 5))
			"give_item":
				var item_id: String = str(action.get("id", ""))
				if not item_id.is_empty():
					_throw_item(ItemManager.get_item_scene(item_id), focus_node)
			"throw_random_item":
				var pool: String = str(action.get("pool", "shop"))
				var tiers: Array = action.get("tiers", [1])
				_throw_random_item(pool, tiers, focus_node)
			"armory_discount":
				if is_instance_valid(focus_node):
					var armory := focus_node.get_parent()
					if is_instance_valid(armory) and armory.has_method("set_stock_price_multiplier"):
						armory.set_stock_price_multiplier(float(action["mult"]))
			_:
				print("DialogDB: unknown action type '%s'" % t)
	return should_end


func _reward_story(action: Dictionary, focus_node: Node2D) -> void:
	var event: String = action.event
	if not GameState.is_dialog_event_active(event) or GameState.is_dialog_event_completed(event):
		return
	var world := get_tree().current_scene
	var state := GameState.trader_story
	var trader: String = EVENTS[event].trader
	if event == "erik_spending":
		focus_node.get_parent().begin_redeposit(action.coins)
	if event == "pepyaka_special_table":
		state["pepyaka_table_promised_at"] = Story.visit_id(world)
	if event == "pepyaka_magic":
		if not Story.is_ready(event):
			return
		var weapon := EquipManager.get_equipment_scene("Jonny_shot").instantiate() as BaseShot_equip
		weapon.cost = 0
		weapon.enchantment = PoisonEnchantment.new()
		weapon.enchantment.level = 3
		_toss_to_player(weapon, focus_node)
	if action.has("mult"):
		var room := focus_node.get_parent()
		room.set_stock_price_multiplier(action.mult)
		state[trader + "_stock"] = {"visit": Story.visit_id(world), "mult": action.mult}
	if action.has("outcome"):
		state.machine_outcome = action.outcome
		if action.outcome == "away":
			state.visits_left = Story.ABSENT_VISITS
			state.last_visit = Story.visit_id(world)
			focus_node.get_parent().leave_for_machine()
		elif action.outcome == "returned":
			state.erase("last_visit")
			state.erase("visits_left")
	state.erase(event)
	GameState.complete_dialog_event(event, action.get("bank_reward", 0))
	if action.has("loyalty"):
		var stat := "shop_loyalty" if trader == "sherochka" else "armory_loyalty"
		StatsManager.add_statistic_progress(stat, action.loyalty)
	if action.has("tier"):
		for offset in [-32.0, 32.0]:
			_throw_random_item("shop", [action.tier], focus_node, offset)
	if action.has("coins"):
		_throw_coins(action.coins, action.get("coin_throw_interval", 0.0), focus_node)


func _throw_random_item(pool: String, tiers: Array, focus_node: Node2D = null, offset := 0.0) -> void:
	var item_data: Dictionary = ItemManager.random_pick(pool, tiers)
	if item_data.is_empty():
		print("DialogDB: no item for pool=", pool, " tiers=", tiers)
		return
	_throw_item(item_data.get("scene"), focus_node, int(item_data.tier), offset)


func _throw_item(scene: PackedScene, focus_node: Node2D, tier := -1, offset := 0.0) -> void:
	if scene == null:
		return
	var inst = scene.instantiate()
	inst.cost = 0
	if "where" in inst:
		inst.where = "gift"
	if inst is Item:
		inst.loot_tier = tier
	_toss_to_player(inst, focus_node, offset)


func _throw_coins(amount: int, interval: float, focus_node: Node2D) -> void:
	_throw_coin(focus_node)
	if amount <= 1:
		return
	var origin := focus_node if is_instance_valid(focus_node) else get_tree().current_scene
	if not is_instance_valid(origin):
		return
	var sequence := origin.create_tween()
	for index in range(1, amount):
		sequence.tween_interval(interval)
		sequence.tween_callback(_throw_coin.bind(focus_node))


func _throw_coin(focus_node: Node2D) -> void:
	var coin := REWARD_COIN.instantiate() as Node2D
	var pickup_area: Area2D = coin.get_node("Area2D")
	pickup_area.monitoring = false
	var flight := _toss_to_player(coin, focus_node)
	if flight:
		flight.tween_callback(pickup_area.set_deferred.bind("monitoring", true))


func _toss_to_player(pickup: Node2D, focus_node: Node2D, offset := 0.0) -> Tween:
	var world := get_tree().current_scene
	if not is_instance_valid(world):
		pickup.free()
		return null
	var player := DungeonManager.host_player as Node2D
	var from_pos := Vector2.ZERO
	if is_instance_valid(focus_node):
		from_pos = focus_node.global_position
	elif is_instance_valid(player):
		from_pos = player.global_position
	world.add_child(pickup)
	pickup.global_position = from_pos
	pickup.reset_physics_interpolation()
	var flight := pickup.create_tween()
	flight.tween_method(func(progress: float) -> void:
		var target := player.global_position if is_instance_valid(player) else from_pos + Vector2(0, 100)
		pickup.global_position = from_pos.lerp(target + Vector2.RIGHT * offset, progress) + Vector2.UP * sin(PI * progress) * 55.0,
		0.0, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return flight


# --- Triggers (edit these) ---

func trig_sherochka_first_talk() -> bool:
	return not GameState.is_dialog_event_completed("sherochka_first_talk")


func trig_sherochka_coin_favor() -> bool:
	if GameState.is_dialog_event_completed("sherochka_coin_favor"):
		return false
	var data: Dictionary = StatsManager.get_stat_display("shop_loyalty")
	return float(data.get("value", 0)) >= 5.0


func trig_pepyaka_first_talk() -> bool:
	return not GameState.is_dialog_event_completed("pepyaka_first_talk")


func trig_pepyaka_loyal_friend() -> bool:
	if GameState.is_dialog_event_completed("pepyaka_loyal_friend"):
		return false
	var data: Dictionary = StatsManager.get_stat_display("armory_loyalty")
	return float(data.get("value", 0)) >= 10.0


func trig_erik_first_talk() -> bool:
	return not GameState.is_dialog_event_completed("erik_first_talk")


func trig_erik_rich_customer() -> bool:
	if GameState.is_dialog_event_completed("erik_rich_customer"):
		return false
	var data: Dictionary = StatsManager.get_stat_display("bank_loyalty")
	return float(data.get("value", 0)) >= 15.0


func trig_erik_secret_doors() -> bool:
	if GameState.is_dialog_event_completed("erik_secret_doors"):
		return false
	var data: Dictionary = StatsManager.get_stat_display("bank_loyalty")
	return float(data.get("value", 0)) >= 30.0
