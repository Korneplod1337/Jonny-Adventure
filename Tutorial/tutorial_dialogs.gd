extends RefCounted

const TUNNEL := [
	"Hey, player. Looks like the beavers caught up with you. We need to find a way out of here. I'll help",
]

const INVENTORY := [
	"Press [color=#efb365]Tab[/color] to open your inventory. Everything you pick out will be there.",
	"See that glow on the sword? That means it's enchanted, take it and item Torch",
	"Items are on the right side. Once you pick one up, its effect stays with you forever in run. The keywords in the description hint at what the item does.",
	"I'll meet you upstairs.",
]

const STATS := [
	"Your gems are in the middle. Collect the right gems and pray to the right gods to raise a stat: health, movement speed, damage, accuracy, range, attack speed, luck, or magic.",
	"Your equipment is on the left in tab. Pick up a new equip and it replaces whatever's in that slot. Each equip has its own effect.",
	"Try the Alchemist's Glasses. They change item descriptions and show the bonuses your items give next to each stat",
	"Use your coin to pray at the shrine of the six-winged goddess of speed.",
	"There are enemies in the next room. Use the [color=#efb365]arrow keys[/color] to attack. I'll be on the right.",
]

const DASH := [
	"There are all sorts of abilities. Some help you move, some make you money, and others deal damage or summon something to fight for you.",
	"Take [color=#efb365]Dash[/color]. You can't take damage while you're dashing. Hold a direction and press [color=#efb365]Space[/color] to dash across the gap. The way down is on the other side.",
]

const DEAL := [
	"Well, that looks like the only thing that'll get you out of here. And you're exactly one coin short. Lucky for you, I have one.",
	"I give you the coin, and you owe me absolutely nothing. I'm a devil. You can trust me on that.",
	"You've still got a lot to learn. We'll see each other again. So… do we have a deal?",
]

const DEAL_CHOICES := ["Yes.", "Yes.", "Of course.", "I don't have a choice anyway."]


static func build(pages: Array, last_choices: Array) -> Dictionary:
	var nodes := {}
	for index in pages.size():
		var choices := []
		if index < pages.size() - 1:
			choices.append({"text": "Next", "next": str(index + 1)})
		else:
			for label in last_choices:
				choices.append({"text": label})
		nodes[str(index)] = {"text": pages[index], "choices": choices}
	return {"start": "0", "nodes": nodes}
