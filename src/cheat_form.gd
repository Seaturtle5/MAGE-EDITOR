class_name CheatForm
extends RefCounted
## What a cheat is, as an author sees it. The engine tells it from the one field
## that says so (CheatSystem.kind_of); this names the kinds and turns a cheat from
## one into another. A story that no longer plays is kept: it is the author's text.

## [field, name, what it is].
const KINDS := [
	["play", "A button that plays a story", "The player presses it, and what is written in its story happens: an item given, health restored, a trip somewhere."],
	["feat", "A switch for a feat", "On, the player has the feat. Off, they do not."],
	["flag", "A switch for something to remember", "On, the value is remembered. Off, it is not. Stories check it as they check any other."],
	["switch", "A switch of its own", "The game remembers whether it is on. Write what turning it on and off does, or let stories ask whether the cheat is on."],
	["on when", "A switch that reads the game", "It shows as on while the condition holds. Its story for turning it on must bring that about."],
	["number", "A number the player sets", "The player picks a number between two ends, and the value takes it."],
]
const SETTLES := ["feat", "flag", "switch", "on when", "number"]
## The stories a cheat can have: [its name, when it plays].
const STORIES := {
	"play": ["When it is used", "Plays when the player presses a cheat that is a button, or has set the number of one that is a number."],
	"turn on": ["When it is turned on", "Plays when the player turns on a cheat that is a switch."],
	"turn off": ["When it is turned off", "Plays when the player turns off a cheat that is a switch."],
}

static func kind_of(definition: FscParser.Definition) -> String:
	for field: String in SETTLES:
		if definition.fields.has(field): return field
	return "play"

## The cheat as the game has it: what an extension adds to is part of it.
static func whole(workspace: PackWorkspace, row: Dictionary) -> FscParser.Definition:
	if row.def.mode != "extend": return row.def
	var found := workspace.preview_content().get_def("cheat", row.def.id)
	return found if found != null else row.def

static func index_of(kind: String) -> int:
	for index in KINDS.size():
		if KINDS[index][0] == kind: return index
	return 0

static func is_switch(kind: String) -> bool:
	return kind not in ["play", "number"]

## The stories a kind plays: [field, what the button that opens it says].
static func stories(kind: String) -> Array:
	match kind:
		"play": return [["play", "When the player presses it"]]
		"number": return [["play", "After the number is set (optional)"]]
	return [["turn on", STORIES["turn on"][0]], ["turn off", STORIES["turn off"][0]]]

## What a story of a cheat is called where it stands alone.
static func story_name(definition: FscParser.Definition, field: String) -> String:
	for story: Array in stories(kind_of(definition)):
		if story[0] == field: return str(story[1]).trim_suffix(" (optional)")
	return STORIES[field][0]

static func _is_yes(definition: FscParser.Definition, field: String) -> bool:
	return definition.fields.has(field) and definition.fields[field].value == "yes"

## Whether a switch stays on once it is on (CheatSystem.is_permanent).
static func stays_on(definition: FscParser.Definition) -> bool:
	return _is_yes(definition, "permanent") or (kind_of(definition) == "on when" and not definition.fields.has("turn off"))

## Why the game does not use a field or a story of this cheat as it is now, or "" when it does.
static func idle(definition: FscParser.Definition, field: String) -> String:
	var kind := kind_of(definition)
	match field:
		"range": return "" if kind == "number" else "Only a cheat that is a number has ends."
		"button": return "" if not is_switch(kind) else "A switch has no button with a word on it."
		"permanent": return "" if is_switch(kind) else "Only a switch can stay on."
		"used text": return "" if _is_yes(definition, "once") else "It is said by a cheat that can be used once in a game."
		"not usable text": return "" if definition.fields.has("usable when") else "It is said when “Can be used only when” does not hold, and no condition is set."
		"score when off", "turn off":
			if not is_switch(kind): return "Only a switch is turned off."
			# Writing the story is what lets a switch that reads the game be turned off.
			var stays := stays_on(definition) if field == "score when off" else _is_yes(definition, "permanent")
			return "This cheat stays on, so it is never turned off." if stays else ""
		"turn on": return "" if is_switch(kind) else "Only a switch is turned on."
		"play": return "" if not is_switch(kind) else "A switch plays the stories for turning it on and off."
	return ""

## Makes a cheat of one kind into another, as one undo step. `value` is what the
## field holds: a feat, a saved value, a condition.
static func turn_into(workspace: PackWorkspace, row: Dictionary, kind: String, value: String = "") -> String:
	if kind in ["flag", "number"]:
		var unfit := CheatSystem.settable_problem(value)
		if not unfit.is_empty(): return unfit
	return workspace.transaction("What the cheat does", func() -> String:
		for field: String in SETTLES:
			if field == kind: continue
			var problem := _change(workspace, row, field, "")
			if not problem.is_empty(): return problem
		match kind:
			"play": return _story(workspace, row, "play")
			"switch": return _change(workspace, row, "switch", "yes")
			"on when":
				var problem := _change(workspace, row, "on when", value)
				if problem.is_empty(): problem = _story(workspace, row, "turn on")
				if not problem.is_empty(): return problem
				workspace.reindex()
				return workspace.require_condition(Condition.compile(value))
		var problem := _change(workspace, row, kind, value)
		if not problem.is_empty(): return problem
		workspace.reindex()
		return workspace.require_content("feat", value) if kind == "feat" else workspace.require_value(value))

static func _now(workspace: PackWorkspace, row: Dictionary) -> Dictionary:
	workspace.reindex()
	return workspace.find_row(row.doc.path, row.def.type, row.def.id, row.def.mode, row.get("ordinal", 0))

static func _change(workspace: PackWorkspace, row: Dictionary, field: String, value: String) -> String:
	var current := _now(workspace, row)
	if current.is_empty(): return "This cheat is no longer there."
	if value.is_empty(): return current.doc.remove_simple_field(current.def, field) if current.def.fields.has(field) else ""
	return current.doc.set_field(current.def, field, value)

static func _story(workspace: PackWorkspace, row: Dictionary, field: String) -> String:
	var current := _now(workspace, row)
	if current.is_empty(): return "This cheat is no longer there."
	return "" if current.def.fields.has(field) else current.doc.set_field(current.def, field, "Write what happens here.", true)

## The tabs a cheat can name: the declared ones, written by their IDs so that a new
## name for a tab keeps its cheats on it, then those other cheats name.
static func tabs(workspace: PackWorkspace) -> Array:
	var result: Array = []
	var seen: Dictionary = {}
	for row: Dictionary in workspace.rows_of_type("cheat_tab"):
		if row.def.mode == "extend" or seen.has(str(row.def.id)): continue
		var name := Wording.title(row)
		seen[name.to_lower()] = true
		seen[str(row.def.id)] = true
		result.append({"value": str(row.def.id), "label": name, "detail": "a tab of its own"})
	for row: Dictionary in workspace.rows_of_type("cheat"):
		var name: String = row.doc.field_value(row.def, "tab").strip_edges()
		if name.is_empty() or seen.has(name.to_lower()): continue
		seen[name.to_lower()] = true
		result.append({"value": name, "label": name, "detail": "used by other cheats"})
	if not seen.has(CheatSystem.GENERAL.to_lower()): result.append({"value": CheatSystem.GENERAL, "label": CheatSystem.GENERAL, "detail": "where cheats without a tab stand"})
	return result
