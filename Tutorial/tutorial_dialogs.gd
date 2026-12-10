extends RefCounted

const TUNNEL := [
	"Hey, player. Looks like the beavers caught up with you. We need to find a way out of here. I'll help",
]

const INVENTORY := [
	"Press [color=#efb365]Tab[/color] to open your inventory. Everything you pick out will be there.",
	"See that glow on the sword? That means it's enchanted, take it and item Torch",
	{
		"text": "Items are on the right side. Once you pick one up, its effect stays with you forever in run. The keywords in the description hint at what the item does.",
		"expression": &"normal",
	},
	"I'll meet you upstairs.",
]

const STATS := [
	{
		"text": "Your gems are in the middle. Collect the right gems and pray to the right gods to raise a stat: health, movement speed, damage, accuracy, range, attack speed, luck, or magic.",
		"expression": &"normal",
	},
	"Your equipment is on the left in tab. Pick up a new equip and it replaces whatever's in that slot. Each equip has its own effect.",
	"Try the Alchemist's Glasses. They change item descriptions and show the bonuses your items give next to each stat",
	"Use your coin to pray at the shrine of the six-winged goddess of speed.",
	{
		"text": "There are enemies in the next room. Use the [color=#efb365]arrow keys[/color] to attack. I'll be on the right.",
		"expression": &"normal",
	},
]

const DASH := [
	"There are all sorts of abilities. Some help you move, some make you money, and others deal damage or summon something to fight for you.",
	{
		"text": "Take [color=#efb365]Dash[/color]. You can't take damage while you're dashing. Hold a direction and press [color=#efb365]Space[/color] to dash across the gap. The way down is on the other side.",
		"expression": &"normal",
	},
]

const DEAL := [
	"Well, that looks like the only thing that'll get you out of here. And you're exactly one coin short. Lucky for you, I have one.",
	{
		"text": "I give you the coin, and you owe me absolutely nothing. I'm a devil. You can trust me on that.",
		"expression": &"smiley_very",
	},
	{
		"text": "You've still got a lot to learn. We'll see each other again. So… do we have a deal?",
		"expression": &"asking",
	},
]

const DEAL_CHOICES := ["Yes.", "Yes.", "Of course.", "I don't have a choice anyway."]

const DEAL_WARNING := [{
	"text": "Stop fighting. It's pointless. Just use the coin to take the item from the altar.",
	"expression": &"angry",
}]

const DEAL_LAST_WARNING := [{
	"text": "Still pointless. Take the item.",
	"expression": &"angry",
}]


static func build(pages: Array, last_choices: Array) -> Dictionary:
	var nodes := {}
	for index in pages.size():
		var choices := []
		if index < pages.size() - 1:
			choices.append({"text": "Next", "next": str(index + 1)})
		else:
			for label in last_choices:
				choices.append({"text": label})
		var page = pages[index]
		var node: Dictionary = page.duplicate() if page is Dictionary else {"text": page}
		node["choices"] = choices
		nodes[str(index)] = node
	return {"start": "0", "nodes": nodes}
