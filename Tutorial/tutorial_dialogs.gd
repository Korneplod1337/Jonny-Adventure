extends RefCounted

const TUNNEL := [
	"Hey, player. Looks like the beavers caught up with you. We need to find a way out of here. I'll help. Let's go through that door. What door? Give it a second.",
]

const INVENTORY := [
	"Press [color=#efb365]Tab[/color] to open your inventory. Your equipment is on the left. Pick up a new piece and it replaces whatever's in that slot.",
	"See that glow on the sword? That means it's enchanted.",
	"Items are on the right. Once you pick one up, its effect stays with you for the rest of the run. The keywords in the description hint at what the item does.",
	"Your gems are in the middle. Collect the right gems and pray to the right gods to raise a stat: health, movement speed, damage, accuracy, range, attack speed, luck, or magic.",
	"It's dangerous here. Use the [color=#efb365]arrow keys[/color] to fight off anything in your way. I'll be on the right.",
]

const DASH := [
	"There are all sorts of abilities. Some help you move, some make you money, and others deal damage or summon something to fight for you.",
	"Take [color=#efb365]Dash[/color]. You can't take damage while you're dashing. Hold a direction and press [color=#efb365]Space[/color]. Go on, dash right through me.",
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
