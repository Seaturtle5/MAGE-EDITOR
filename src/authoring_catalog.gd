class_name AuthoringCatalog
extends RefCounted
## Author-facing guidance over the shared schema and effect compiler.

const HELP := {
	"while active": ["Temporary bonuses", "Attribute changes that last while a condition is active, then reverse automatically. In a fight they may also change the enemy's numbers or the player's fight bonuses.", "Story rules"],
	"skips turn": ["Skips turn", "While it lasts fight rounds, whoever has it loses each of their turns: a stunned enemy does not attack, a stunned player's turn passes.", "Story rules"],
	"name": ["Name", "The name players see.", "Basics"],
	"description": ["Description", "What players see when examining this content.", "Basics"],
	"image": ["Picture", "Choose artwork from the loaded packs.", "Basics"],
	"source": ["Source attribution", "Keep the original author and source reference.", "Advanced"],
	"tags": ["Tags", "Labels used by content filters and game rules.", "Story rules"],
	"values": ["Saved values", "Remember flags, numbers and story progress belonging to this content.", "Story rules"],
	"requires": ["Requirements", "Conditions that must pass before this event is eligible.", "Story rules"],
	"found by": ["When & where", "Choose how and where an event is encountered.", "World & discovery"],
	"lives at": ["Home", "The place where this character appears.", "World & discovery"],
	"found in": ["Encounter zones", "Zones in which this creature can be encountered.", "World & discovery"],
	"zone": ["Encounter zone", "The pool of encounters used at this place.", "World & discovery"],
	"region": ["Map region", "The larger area this place or quest belongs to.", "World & discovery"],
	"exits": ["Paths to other places", "Directions and destinations connected to this place.", "World & discovery"],
	"items": ["Items on the ground", "Items players can find at this place.", "World & discovery"],
	"map": ["Map position", "The position of this place on its region map.", "World & discovery"],
	"start": ["Starting place", "Where the player begins this scenario.", "World & discovery"],
	"weight": ["Carry weight", "Weight in whole pounds; affects the player's carrying load.", "Basics"],
	"category": ["Item category", "Groups this item in the inventory.", "Basics"],
	"aliases": ["Other names", "Alternative names for this item.", "Basics"],
	"plural": ["Plural name", "Whether the item's name is already plural.", "Basics"],
	"icon": ["Inventory icon", "The inventory symbol used when there is no picture.", "Basics"],
	"consumed": ["Used up after use", "Remove one carried item when used. Default: yes. No extra take-item reaction is needed.", "Use & reactions"],
	"infectious": ["Food mutation", "A form this food or drink can mutate the player toward after its use story. Food-infection protections apply.", "Use & reactions"],
	"purified": ["Purified version", "The item produced when this item is purified.", "Use & reactions"],
	"use action": ["Built-in activity", "Use this item to rest, wait, explore or scavenge. Choose either an activity or a use story.", "Use & reactions"],
	"in combat": ["Usable in combat", "Allow this item to be used during a fight. Default: no.", "Use & reactions"],
	"keep": ["Keep when discarding junk", "Protect this item when the player discards junk.", "Use & reactions"],
	"trades for": ["Trade value", "The item this item trades for.", "Use & reactions"],
	"rest": ["Rest behavior", "How this place or carried item supports resting.", "World & discovery"],
	"carried rest text": ["Rest text when carried", "Text shown for resting with this item in the bag.", "World & discovery"],
	"ground rest text": ["Rest text on the ground", "Text shown for resting near this item.", "World & discovery"],
	"purify refusal": ["Purification refusal", "Explain why this item cannot be purified.", "Use & reactions"],
	"equipment": ["Wearable equipment", "Clothing slots, protection and bonuses. Nested rules may need a specialized editor.", "Body & combat"],
	"weapon": ["Weapon", "Damage, combat bonuses and attack wording. Nested rules may need a specialized editor.", "Body & combat"],
	"body": ["Body", "Body-part settings for this character.", "Body & combat"],
	"form": ["Mutation form", "The body form associated with this creature.", "Body & combat"],
	"hp": ["Health", "The creature's starting health points.", "Body & combat"],
	"damage": ["Attack damage", "The creature's base damage in combat.", "Body & combat"],
	"stats": ["Attributes", "Strength, dexterity and other attributes.", "Body & combat"],
	"level": ["Level", "The level used by encounter or combat rules.", "Body & combat"],
	"repeat": ["How often", "Run once, until resolved, or whenever eligible.", "Story rules"],
	"chance": ["Arrival chance", "The chance an eligible arrival event runs.", "Story rules"],
	"cooldown": ["Arrival cooldown", "Turns between eligible arrival checks.", "Story rules"],
	"priority": ["Arrival priority", "Lower values are checked first.", "Story rules"],
	"outcomes": ["Event outcomes", "Named results the event's story can record.", "Story rules"],
	"stages": ["Stages", "Named quest stages or thresholds for this content.", "Story rules"],
	"done at": ["Finished at", "The stage at which the quest counts as finished.", "Story rules"],
	"needs": ["Who it is for", "Everyone, the game's supporters, or whoever a condition holds for. For others it is locked.", "Story rules"],
	"needs text": ["What it says when it is locked", "The reason the player reads. Without one the game uses its own words.", "Story rules"]
}
## The game's own lines in the rules: when each is said, in plain words (by type, since several
## types have a field of the same name).
const RULE_WORDS := {
	"item_rules": {
		"in the way": ["Wearing refused: something is in the way", "Said when another item is already worn where this one goes. The item named is the one in the way.", "Advanced"],
		"wrong body": ["Wearing refused: the body cannot wear it", "Said when a taur or legless body cannot wear the item.", "Advanced"],
		"too small": ["Wearing refused: far too small", "Said when the item is two or more sizes too small for the player.", "Advanced"],
		"too big": ["Wearing refused: far too big", "Said when the item is two or more sizes too big for the player.", "Advanced"],
		"worn": ["Putting it on", "Said when the player puts on an item that has no size, or when no line by size fits. The item is [item.name]; [if item.plural] tells a name in the plural.", "Advanced"],
		"worn fit": ["Putting it on, by how it fits", "A line for each difference between the player's size and the item's: 1 (a little small), 0 (fits), -1 (a little big). Without a line the plain one above is said.", "Advanced"],
		"taken off": ["Taking it off", "Said when the player takes off something worn. The item is [item.name]; [if item.plural] tells a name in the plural.", "Advanced"],
		"grown out of": ["Grown out of it", "Said when the player grows two sizes past something worn: it comes off.", "Advanced"],
		"grown tight": ["Grown: it is tight now", "Said when the player grows one size past something worn: it stays on. Leave empty to say nothing.", "Advanced"],
		"shrunk out of": ["Shrunk out of it", "Said when the player shrinks two sizes below something worn: it comes off.", "Advanced"],
		"shrunk loose": ["Shrunk: it hangs loose now", "Said when the player shrinks one size below something worn: it stays on. Leave empty to say nothing.", "Advanced"],
		"body change": ["A new body cannot wear it", "Said when the player's body becomes a taur's or legless and something worn comes off.", "Advanced"],
		"wielded": ["Readying a weapon, by its size", "A line for each difference between the player's size and the weapon's, from -4 to 4. Three or more apart the weapon cannot be used. 0 is the plain line.", "Advanced"],
		"unwielded": ["Putting a weapon away", "Said when the player stops holding a weapon.", "Advanced"],
		"weapon size": ["Remark on a weapon's size", "A remark by the difference between the player's size and the weapon's, added when the weapon is looked at. Without a line nothing is added.", "Advanced"],
		"bare chest": ["Looking at yourself: bare chest", "What examining yourself says when nothing is worn on the chest. Leave empty to say nothing.", "Advanced"],
		"bare crotch": ["Looking at yourself: bare crotch", "What examining yourself says when nothing is worn below. [if item.chest_bare] tells that the chest is bare too. Leave empty to say nothing.", "Advanced"],
		"barefoot": ["Looking at yourself: bare feet", "What examining yourself says when nothing is worn on the feet. Leave empty to say nothing.", "Advanced"],
		"weapon carried": ["Looking at yourself: the weapon", "What examining yourself says about the weapon in hand.", "Advanced"],
		"weapon unwieldy": ["Looking at yourself: a weapon of the wrong size", "Added when the weapon in hand is the wrong size for the player. Leave empty to say nothing.", "Advanced"],
		"picked up": ["Picking something up", "Said when the player takes an item from the ground. The item is [item.name]; [if item.plural] tells a name in the plural.", "Advanced"],
		"dropped": ["Dropping one", "Said when the player drops one of an item.", "Advanced"],
		"dropped all": ["Dropping all of them", "Said when the player drops every one of an item. [item.count] is how many were carried.", "Advanced"],
		"drop in use": ["Dropping refused: in use", "Said when the player tries to drop the one item that is worn or in hand.", "Advanced"],
		"drop all in use": ["Dropping all refused: one is in use", "Said when all of an item are dropped but the one worn or in hand stays.", "Advanced"],
		"nothing to drop": ["Nothing to drop", "Said when the player drops everything while carrying nothing that can be dropped.", "Advanced"],
		"dropped everything": ["Dropping everything", "Said after everything carried is dropped. [item.count] is how many things were dropped.", "Advanced"],
		"trashed": ["Junking one", "Said when the player destroys one of an item.", "Advanced"],
		"trashed all": ["Junking all of them", "Said when the player destroys every one of an item.", "Advanced"],
		"trashed all but one": ["Junking all but the one in use", "Said when all are destroyed except the one worn or in hand.", "Advanced"],
		"trash in use": ["Junking refused: in use", "Said when the player tries to destroy the one item that is worn or in hand.", "Advanced"],
		"trash all in use": ["Junking all refused: in use", "Said when nothing can be destroyed because the only one is worn or in hand.", "Advanced"],
		"kept": ["Junking refused: a kept item", "Said for an item marked to be kept, which cannot be destroyed.", "Advanced"],
		"no microwave": ["Purifying: no microwave here", "Said when the player tries to purify something where there is no microwave.", "Advanced"],
		"not purifiable": ["Purifying: not this item", "Said for an item that cannot be purified.", "Advanced"],
		"purified": ["After purifying", "Said when an item is purified. [item.other] is what it became.", "Advanced"],
		"overburdened": ["Carrying too much", "Said when the player cannot walk on because of the weight carried.", "Advanced"],
		"traded": ["A trade", "Said after a trade with a shop that has no words of its own for it. [item.other] is what the player got.", "Advanced"],
		"trade bonus": ["A trade's extra item", "Said when a trade gives a second item as a bonus. [item.other] is that item.", "Advanced"],
	},
	"sex_rules": {
		"virginity lost": ["The player loses a virginity", "Said when the player loses one. [virginity.name] is which (such as anal virginity), [virginity.partner] who took it.", "Advanced"],
		"virginity taken": ["The player takes a virginity", "Said when the player takes someone's. [virginity.owner] is who lost it, [virginity.name] which.", "Advanced"],
		"virginity lost by others": ["Someone else loses a virginity", "Said when one character or creature takes another's. [virginity.owner] lost it, [virginity.partner] took it.", "Advanced"],
	},
	"combat_rules": {
		"hump": ["A creature's grinding attack", "Said when a creature with this special attack grabs the player and grinds against them.", "Advanced"],
		"pounce": ["A creature's pounce", "Said when a creature with this special attack pounces on the player.", "Advanced"],
		"breath warning": ["Breath attack: the warning", "Said the round before a creature uses its breath attack.", "Advanced"],
		"breath direct": ["Breath attack: full hit", "Said when the breath attack hits the player fully. [fight.damage] is the damage.", "Advanced"],
		"breath partial": ["Breath attack: partly dodged", "Said when the player avoids part of the breath attack. [fight.damage] is the damage.", "Advanced"],
		"breath miss": ["Breath attack: missed", "Said when the breath attack misses the player.", "Advanced"],
		"xp won": ["Experience for a won fight", "How much experience a won fight gives: a number or a calculation. fight.level is the beaten creature's level.", "Advanced"],
		"xp lost": ["Experience for a lost fight", "How much experience a lost fight gives: a number or a calculation. fight.level is the creature's level.", "Advanced"],
	},
	"companion_rules": {
		"party full": ["The party is full", "Said when one more companion cannot come along. [companion.name] is the one who was asked.", "Advanced"],
		"seduction breather": ["A companion's breather", "Said when a companion gives the player a moment to recover during a seduction.", "Advanced"],
	},
	"hunt_rules": {
		"too injured": ["Too injured to go far", "Said when the player is too badly hurt to hunt or explore and rests instead.", "Advanced"],
	},
	"infection_rules": {
		"part change": ["A body part changes", "The line said when an infection changes a body part. [part.word] is the part's word (below) and [part.change] the form's own text for the change.", "Advanced"],
		"part words": ["Words for body parts", "What each body part is called in that line, such as face for the head. A part without a word is called by its name.", "Advanced"],
	},
}

const INTERACTIONS := {
	"use": ["Use story", "When the player eats, drinks or uses this item. Restore health, satisfy hunger, quench thirst or add mutation and choices here."],
	"play": ["Event story", "What happens when this event starts."],
	"talk": ["Conversation", "What happens when the player talks to this character."],
	"enter": ["On entering", "Runs when the player enters this place."],
	"presence": ["While here", "Text shown while the character or place is present."],
	"actions": ["Player actions", "Choices the player can make here."],
	"observe": ["Things to examine", "Scenery the player can choose to examine."],
	"on wear": ["When worn", "Runs when the player puts on this item."],
	"on remove": ["When removed", "Runs when the player takes this item off."],
	"worn each turn": ["While worn", "Runs each turn while this item is worn."],
	"each turn": ["Every turn", "Runs on each game turn."],
	"each round": ["Every round in a fight", "Runs at the start of each of its holder's turns while it lasts fight rounds."],
	"encounter": ["Encounter opening", "Runs when the player meets this creature."],
	"victory": ["Creature wins", "Runs after this creature defeats the player."],
	"defeated": ["Creature defeated", "Runs after the player defeats this creature."],
	"scent": ["Scent", "What the player smells when examining this content."]
}

static func property(type: String, key: String, kind: String) -> Dictionary:
	var info: Array = RULE_WORDS.get(type, {}).get(key, HELP.get(key, [key.capitalize(), "", "Advanced"]))
	# What the Details page calls a field is what the list of properties calls it.
	var caption: Array = VisualDetails.CAPTIONS.get(type, {}).get(key, [])
	if caption.size() > 1: info = [caption[0], caption[1], info[2]]
	if kind in ["script", "menu"] and key != "description":
		info = INTERACTIONS.get(key, [key.capitalize(), "Write the story for this interaction."])
		if type == "cheat" and CheatForm.STORIES.has(key): info = CheatForm.STORIES[key]
		info = [info[0], info[1], "Interactions"]
	if type == "creature" and key == "infectious":
		info = ["Infectious in combat", "Whether this creature's attacks can cause infection.", "Body & combat"]
	if type == "form" and key in BodySystem.PARTS + ["breasts", "balls"]:
		info = [key.capitalize(), "Body-part appearance, change text and targets for this mutation form.", "Body & combat"]
	if type == "pack" and key == "requires":
		info = ["Required packs", "Other packs that must be loaded before this pack.", "Story rules"]
	var help: String = info[1]
	if help.is_empty():
		help = {"list": "Choose several entries, separated by commas.", "fields": "Structured entries; complex nested rules are preserved.", "meta": "Attribution and metadata for this content."}.get(kind, "An advanced setting for this content. Check existing content for examples.")
	return {"key": key, "title": info[0], "help": help, "category": info[2], "kind": kind,
		"search": (key + " " + str(info[0]) + " " + help + " " + str(info[2])).to_lower()}

static func basic_reactions() -> Array[Dictionary]:
	return [
		{"label": "Restore health", "value": "heal 1", "template": "heal {amount}", "help": "Restore health points, up to the player's maximum health.", "keywords": "healing hp", "category": "Health & needs"},
		{"label": "Deal damage", "value": "hurt 1", "template": "hurt {amount}", "help": "Remove health points from the player.", "keywords": "hurt hp", "category": "Health & needs"},
		{"label": "Satisfy hunger", "value": "eat 1", "template": "eat {amount}", "help": "Reduce hunger by this amount. This does not consume an item by itself.", "keywords": "food berry", "category": "Health & needs"},
		{"label": "Quench thirst", "value": "drink 1", "template": "drink {amount}", "help": "Reduce thirst by this amount.", "keywords": "water drink", "category": "Health & needs"}
	]

static func effect_label(text: String) -> String:
	var effect := Effect.compile(text)
	var amount := amount_label(effect.get("amount", effect.get("times", {})))
	match str(effect.get("op", "")):
		"survival": return str({"heal": "Restore health", "hurt": "Deal damage", "eat": "Satisfy hunger", "drink": "Quench thirst"}.get(effect.kind, effect.kind)) + " · " + amount
		"infect":
			var target: String = "the picked creature" if effect.get("form", "") == "@picked" else str(effect.get("form", "")).capitalize()
			if effect.has("part"): target = "the player's " + str(effect.part) + " form"
			return "Attempt mutation toward " + target + " · " + amount + " attempt(s)" + (" · keeping sex" if effect.get("keep_sex", false) else "")
		"transform": return "Transform " + str(effect.get("part", "all parts")) + " into " + str(effect.form).capitalize()
		"give", "take": return ("Give " if effect.op == "give" else "Take ") + str(effect.item if not str(effect.get("item", "")).is_empty() else effect.get("item_path", "item")) + " · " + amount
		"change": return ("Increase " if int(effect.sign) > 0 else "Decrease ") + str(effect.path).trim_prefix("player.").capitalize() + " · " + amount
		"resolve": return "Finish event · " + str(effect.event if not str(effect.event).is_empty() else "current event")
		"outcome": return "Record outcome · " + str(effect.outcome) + (" for " + str(effect.event) if not str(effect.get("event", "")).is_empty() else "")
		"activate", "deactivate": return ("Enable event · " if effect.op == "activate" else "Disable event · ") + str(effect.event)
		"sex": return "Record " + str(effect.act).replace("_", " ") + " · " + str(effect.taker) + " receives from " + str(effect.giver)
		"trait": return ("Add trait · " if effect.add else "Remove trait · ") + str(effect.trait) + " for " + str(effect.who)
		"feat": return ("Grant feat · " if effect.add else "Remove feat · ") + str(effect.feat)
		"impregnate": return "Pregnancy · " + str(effect.kind) + (" by " + str(effect.father) if not str(effect.father).is_empty() else "")
		"move": return "Move " + str(effect.who) + " to " + str(effect.place)
		"go": return "Take the player to " + str(effect.place)
		"discover", "forget": return ("Discover place · " if effect.op == "discover" else "Forget place · ") + str(effect.place)
		"condition":
			var unit := "rounds" if effect.get("rounds", false) else "turns"
			return ("Put on the enemy · " if effect.get("enemy", false) else "Apply condition · ") + str(effect.condition) + " for %d %s" % [int(effect.turns), unit]
		"spend": return "Pass %d turns" % int(effect.turns)
		"cancel_use": return "Cancel item use"
	return text

static func amount_label(amount: Dictionary) -> String:
	if amount.has("min"): return "%s–%s" % [amount.min, amount.max]
	if amount.has("percent"): return str(amount.percent) + "%"
	var value: Dictionary = amount.get("value", {})
	var label := str(value.v) if value.get("op", "") == "num" else "calculated amount"
	if amount.has("limit"): label += (" up to " if amount.limit == "up" else " down to ") + str(amount.limit_value)
	return label
