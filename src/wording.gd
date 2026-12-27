class_name Wording
extends RefCounted

const NAMES := {"scene": "story", "menu": "conversation", "choice": "response", "flag": "something to remember", "number": "counter", "states": "stages / moods", "location": "place", "zone": "area", "image": "picture", "resolve": "finish this event", "outcome": "result", "infect": "mutate toward", "cheat_tab": "cheat tab", "cheat_rules": "cheats window"}
const SYMBOLS := {"character": "◉", "item": "▣", "location": "⌖", "scene": "☏", "menu": "☏", "event": "ϟ", "quest": "⚑", "values": "#", "image": "▧", "creature": "♞", "form": "♞"}

const PLURALS := {"character": "Characters", "item": "Items", "location": "Places", "scene": "Stories", "menu": "Conversations", "text": "Text snippets", "event": "Events", "quest": "Quests", "values": "Saved values", "image": "Pictures", "creature": "Creatures", "form": "Body forms", "zone": "Areas", "region": "Regions", "door": "Doors", "condition": "Conditions", "feat": "Feats", "ending": "Endings", "scenario": "Starting points", "pack": "Pack", "hook": "Hooks", "shop": "Shops", "meter": "Meters", "tag": "Tags", "filter": "Content filters", "level": "Content levels", "cheat": "Cheats", "cheat_tab": "Cheat tabs", "cheat_rules": "Cheats window"}
const ORDER := ["character", "creature", "form", "item", "location", "zone", "region", "door", "scene", "menu", "event", "quest", "ending", "scenario", "shop", "values", "condition", "feat", "cheat", "cheat_tab", "cheat_rules", "image"]

## What each kind of content is, in a sentence or two, for an author who has never seen one.
const ABOUT := {
	"character": "Someone the player can meet and talk to. A character lives at a place and may follow the player as a companion.",
	"creature": "Something the player can fight. A story starts the fight, or the creature is met by exploring the area it is found in.",
	"form": "A body shape the player can change into, part by part. Creatures and items can mutate the player toward it.",
	"item": "Something the player can carry: food, gear, a key. Stories give and take it, and using it plays its own story.",
	"location": "A place the player can be at, with ways to other places and things to do there.",
	"zone": "An area: a group of places that share what exploring them can find.",
	"region": "A part of the world that is drawn together on the map.",
	"door": "A way between two places that can be locked.",
	"scene": "A story: text, responses and actions that play in order. Other stories, responses and events lead to it.",
	"menu": "A conversation: a list of responses the player picks from, each with what happens next.",
	"text": "A piece of text kept under a name, to use inside other text.",
	"event": "Something that happens by itself when its time has come: found by exploring, on arriving at a place, on leaving it.",
	"quest": "A goal with stages. Stories move it from stage to stage, and the journal shows the player where it stands.",
	"ending": "A way the game can end, with its closing text.",
	"scenario": "A starting point: where a new game begins, and with what.",
	"shop": "Someone's goods: what can be bought, sold or traded, and for what.",
	"values": "What the game remembers: flags, counters and moods that stories set and later check.",
	"condition": "A state that lasts a while: rested, drunk, burning. It can change numbers while it lasts and do something every turn, or every round of a fight.",
	"feat": "Something the player has from then on: a perk, a talent, a power. Stories check for it, and it can add its own buttons to fights.",
	"cheat": "Something in the game's Cheats window: a switch, a number or a button that makes the game easier or stranger. Each stands on a tab, can cost score, and can be kept for supporters.",
	"cheat_tab": "A tab of the Cheats window: its name, its place among the others and who may use what is on it. A cheat can also name a tab that has no page of its own.",
	"cheat_rules": "The Cheats window itself: its title, the words at its top and who may use it. A game has one.",
	"image": "A picture, with the artist who made it.",
	"hook": "Something that happens at a moment of the game (every turn, at the player's turn in a fight), wherever the player is.",
	"meter": "A gauge with stages, such as drunkenness. Each stage is a condition.",
	"tag": "A label. Content carries tags, and stories and rules ask for them.",
	"filter": "A kind of content that players can switch off.",
	"pack": "The pack itself: its name, its authors and the packs it builds on.",
}
## How a player ever gets to content of a kind: what an author does to connect it.
const REACHED := {
	"character": "Set where the character lives on its Details page, or move it to a place from a story.",
	"creature": "Start a fight with it from a story (+ More, then a fight), or set the area it is found in on its Details page.",
	"form": "Let a creature or an item mutate the player toward it (the creature's or item's form on its Details page).",
	"item": "Give it in a story (+ Action, then “Give …”), sell it in a shop, or let scavenging find it.",
	"location": "Connect it to another place on the Map, or take the player there from a story.",
	"scene": "Lead to it from another story or a response (+ More, then a link to another story), or play it from an event.",
	"menu": "Lead to it from a story or a response, or make it a character's conversation.",
	"text": "Use it inside other text: in the writing window, Insert → Kept texts.",
	"quest": "Set its stage from a story (+ Action, then “Set the quest … to …”).",
	"shop": "Name who runs it on its Details page; talking to them can open it.",
	"condition": "Apply it from a story or an item's use (+ Action, then “Apply … for …”), or in a fight put it on the enemy.",
	"feat": "Give it in a story (+ Action, then “The player gains the feat …”), or let the player choose it when they gain a level.",
	"cheat": "It is in the game's Cheats window (the menu, or F2) as soon as the pack is loaded.",
	"cheat_tab": "Name it on a cheat's Details page, as its tab.",
	"door": "Put it between two places on the Map.",
	"meter": "Raise it from a story or an item's use (+ Action, then “The meter … goes up by …”).",
	"tag": "Add it to the tags of some content on its Details page.",
}

static func about(kind: String) -> String:
	return ABOUT.get(kind, "")

static func reached(kind: String) -> String:
	return REACHED.get(kind, "")

static func name(kind: String) -> String:
	return NAMES.get(kind, kind.replace("_", " "))

static func plural(kind: String) -> String:
	return PLURALS.get(kind, name(kind).capitalize() + ("" if name(kind).ends_with("s") else "s"))

## Where a kind stands in lists: people, things and places first, rules last.
static func order(kind: String) -> int:
	return ORDER.find(kind) if kind in ORDER else 50 + (0 if not kind.ends_with("_rules") else 10)

static func title(row: Dictionary) -> String:
	var definition: FscParser.Definition = row.def
	for key: String in ["name", "title"]:
		if definition.fields.has(key) and not str(definition.fields[key].value).is_empty(): return definition.fields[key].value
	return readable(definition.id)

## "wren.about_woods" reads "Wren · About woods".
static func readable(id: String) -> String:
	var parts: Array[String] = []
	for part: String in id.split("."):
		var words := part.replace("_", " ").strip_edges()
		parts.append(words.left(1).to_upper() + words.substr(1))
	return " · ".join(parts)

static func icon(kind: String) -> String:
	return EditorTheme.icon(kind)

static func prose(text: String) -> String:
	var result := text
	for matched: RegExMatch in RegEx.create_from_string("\\[([^\\[\\]]+)\\]").search_all(text):
		result = result.replace(matched.get_string(), "‹" + matched.get_string(1).replace("_", " ").replace(".", " · ") + "›")
	return result

const ORDERS := {"at random": "at random", "purely at random": "at random, repeats allowed", "cycling": "in turn", "stopping": "in turn, then the last", "sticky": "the same every time", "sticky random": "the same every time", "in random order": "shuffled", "as decreasingly likely outcomes": "earlier ones more often"}
const PRONOUNS := ["he", "him", "his", "hers", "He", "Him", "His", "Hers"]

## What a piece of text markup means, in a few words: "[name of adam]" is "Adam's name".
static func markup_words(tag: String, workspace: PackWorkspace = null) -> String:
	if tag.begins_with("if "): return "if " + _lower(BlockCatalog.condition_sentence(tag.substr(3), workspace)) + ":"
	if tag.begins_with("else if "): return "otherwise, if " + _lower(BlockCatalog.condition_sentence(tag.substr(8), workspace)) + ":"
	if tag == "else": return "otherwise:"
	if tag == "end if": return "·"
	if tag == "one of": return "one of:"
	if tag == "or": return "or"
	if ORDERS.has(tag): return "(" + str(ORDERS[tag]) + ")"
	if " of " in tag:
		var what := tag.get_slice(" of ", 0)
		var whom := BlockCatalog.value_label(tag.get_slice(" of ", 1), workspace) if "." in tag.get_slice(" of ", 1) else BlockCatalog.content_label("who", tag.get_slice(" of ", 1), workspace)
		if what == "name": return whom + "'s name"
		if what in PRONOUNS: return what + " (" + whom + ")"
		return whom + "'s " + what.replace("_", " ")
	if RegEx.create_from_string("^[a-z0-9_]+\\.[a-z0-9_.]+$").search(tag) != null: return BlockCatalog.value_label(tag, workspace)
	return tag.replace("_", " ")

static func _lower(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)

## Story text on one plain line: markup as short words in angle marks.
static func words(text: String, workspace: PackWorkspace = null) -> String:
	var out := ""
	var last := 0
	for matched: RegExMatch in RegEx.create_from_string("\\[([^\\[\\]]+)\\]").search_all(text):
		out += text.substr(last, matched.get_start() - last) + "‹" + markup_words(matched.get_string(1), workspace) + "›"
		last = matched.get_end()
	# Emphasis marks are for the game: a summary shows the words alone.
	return (out + text.substr(last)).replace("**", "").replace("*", "")

## Story text for a RichTextLabel: markup as short coloured words, *emphasis* shown as such.
static func marked(text: String, workspace: PackWorkspace = null) -> String:
	var colour := EditorTheme.color("accent").to_html(false)
	var out := ""
	var last := 0
	for matched: RegExMatch in RegEx.create_from_string("\\[([^\\[\\]]+)\\]").search_all(text):
		out += _styled(text.substr(last, matched.get_start() - last))
		out += "[color=#%s]‹%s›[/color]" % [colour, markup_words(matched.get_string(1), workspace).replace("[", "[lb]")]
		last = matched.get_end()
	return out + _styled(text.substr(last))

static func _styled(text: String) -> String:
	var safe := text.replace("[", "[lb]")
	safe = RegEx.create_from_string("\\*\\*(.+?)\\*\\*").sub(safe, "[b]$1[/b]", true)
	return RegEx.create_from_string("\\*(.+?)\\*").sub(safe, "[i]$1[/i]", true)
