class_name SavedValueRow
extends VBoxContainer
## Guided declaration controls; the selected engine interprets existing values.

signal edited

const GUIDANCE := {
	"Flag": "Remember whether something happened. Starts off; a story can turn it on or off.",
	"Number": "Count visits, trust or another quantity. Choose a starting number and optional limits.",
	"Text": "Remember words, such as a name entered by the player. Leave blank to start empty.",
	"Time": "Remember when something happened. Starts unset; a story records the time for later checks.",
	"States": "Remember one stage or mood. Separate choices with commas; the first is the starting state.",
	"List": "Remember an ordered collection. Separate starting entries with commas, or leave it empty."
}

## Lines a number may have under it: [field, what it is, what it is for].
const MORE := [
	["when raised", "Said when it goes up", "Takes the place of the game's short notice. [change.amount] is by how much, [name of change.owner] whose it is."],
	["when lowered", "Said when it goes down", "The same for going down."],
	["boost", "What a boost comes to", "A calculation for the action “gets a boost of …”: change.amount is the number asked for. A feat can make it more, such as change.amount + feat.lucky * 2."],
	["loss", "What a loss comes to", "The same for the action “takes a loss of …”."],
]

var more: Array = []        ## the lines under the declaration as they stand, without the declaration's own indent
var more_inputs: Dictionary = {}  ## field -> its LineEdit
var more_box: VBoxContainer
var more_fields: VBoxContainer  ## the inputs, for a number
var more_idle: VBoxContainer  ## what is written, for any other kind
var more_open: CheckButton
var name_input: LineEdit
var types: HFlowContainer
var initial: LineEdit
var initial_label: Label
var hint: Label
var bounds: VBoxContainer
var limited: CheckButton
var minimum: LineEdit
var maximum: LineEdit
var combat_limit: CheckButton
var combat_maximum: LineEdit
var original_spec := ""
var touched := false
var active_kind := ""
var configuring := true

func configure(value_name: String, spec: String, writable: bool, under: Array = []) -> void:
	original_spec = spec
	more = under.duplicate()
	name_input = LineEdit.new()
	name_input.text = value_name
	name_input.placeholder_text = "Value name, e.g. visits or met_guide"
	name_input.editable = writable
	add_child(name_input)
	types = HFlowContainer.new()
	add_child(types)
	initial = LineEdit.new()
	initial.editable = writable
	add_child(initial)
	initial_label = AuthoringLayout.label("", 14)
	add_child(initial_label)
	move_child(initial_label, 2)
	hint = AuthoringLayout.label("", 14, true)
	add_child(hint)
	bounds = VBoxContainer.new()
	add_child(bounds)
	limited = CheckButton.new()
	limited.text = "Keep within limits"
	limited.disabled = not writable
	bounds.add_child(limited)
	minimum = _number_input("Lowest value", writable)
	maximum = _number_input("Highest value", writable)
	combat_limit = CheckButton.new()
	combat_limit.text = "Allow a higher limit during fights"
	combat_limit.disabled = not writable
	bounds.add_child(combat_limit)
	combat_maximum = _number_input("Highest value during fights", writable)
	_build_more(writable)
	minimum.text = "0"
	maximum.text = "100"
	combat_maximum.text = "100"
	var declaration := _read_spec(spec)
	var current: String = str(declaration.get("kind", "flag")).capitalize()
	if spec.is_empty(): current = "Flag"
	active_kind = current
	match current:
		"Number":
			initial.text = str(declaration.get("default", 0))
			limited.button_pressed = declaration.has("min")
			minimum.text = str(declaration.get("min", 0))
			maximum.text = str(declaration.get("max", 100))
			combat_limit.button_pressed = declaration.has("fight_max")
			combat_maximum.text = str(declaration.get("fight_max", 100))
		"Text": initial.text = spec.trim_prefix("text").strip_edges()
		"List": initial.text = spec.trim_prefix("list").strip_edges()
		"States": initial.text = spec
	var group := ButtonGroup.new()
	for title: String in GUIDANCE:
		var button := Button.new()
		button.text = title
		button.tooltip_text = GUIDANCE[title]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = title == current
		button.disabled = not writable
		button.pressed.connect(func() -> void:
			if selected_kind() == active_kind: return
			active_kind = selected_kind()
			# A previous type's starting value must never become another type's data.
			initial.text = "0" if selected_kind() == "Number" else ""
			limited.button_pressed = false
			combat_limit.button_pressed = false
			_changed())
		types.add_child(button)
	name_input.text_changed.connect(func(_text: String) -> void: edited.emit())
	initial.text_changed.connect(func(_text: String) -> void: _changed())
	limited.toggled.connect(func(_on: bool) -> void: _changed())
	combat_limit.toggled.connect(func(_on: bool) -> void: _changed())
	configuring = false
	_refresh()

## The value's own words and rules, under a switch: most values have none. They
## count for a number only; another kind shows what is written, to be kept or taken out.
func _build_more(writable: bool) -> void:
	more_open = CheckButton.new()
	more_open.text = "Words and rules of its own"
	more_open.button_pressed = more.any(func(line: String) -> bool: return not line.strip_edges().is_empty())
	add_child(more_open)
	more_box = VBoxContainer.new()
	add_child(more_box)
	more_fields = VBoxContainer.new()
	more_box.add_child(more_fields)
	var shown: Array[int] = []
	for entry: Array in MORE:
		var at := _more_at(entry[0])
		var whole := at < 0 or _more_end(at) == at + 1
		more_fields.add_child(AuthoringLayout.label(entry[1], 14))
		var input := LineEdit.new()
		input.editable = writable and whole
		input.text = _more_value(at, entry[0])
		if not whole: input.placeholder_text = "Written on several lines: kept as it is"
		input.placeholder_text = input.placeholder_text if not input.placeholder_text.is_empty() else "Not set"
		input.tooltip_text = entry[2]
		input.text_changed.connect(func(_text: String) -> void:
			if not configuring: edited.emit())
		more_fields.add_child(input)
		more_fields.add_child(AuthoringLayout.label(entry[2], 13, true))
		if whole: more_inputs[entry[0]] = input
		if at >= 0: shown.append(at)
	var kept: Array[String] = []
	var all: Array[String] = []
	for index in more.size():
		var line := str(more[index]).strip_edges()
		if line.is_empty(): continue
		all.append(line)
		if index not in shown: kept.append(line)
	if not kept.is_empty(): more_fields.add_child(AuthoringLayout.label("Kept as written: " + "; ".join(kept), 13, true))
	more_idle = VBoxContainer.new()
	more_box.add_child(more_idle)
	if not all.is_empty():
		more_idle.add_child(AuthoringLayout.label("Kept as written: %s. What is said and worked out when a value goes up or down counts for a number only." % "; ".join(all), 13, true))
		var remove := Button.new()
		remove.text = "Remove these lines"
		remove.disabled = not writable
		remove.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		remove.pressed.connect(func() -> void:
			more.clear()
			for field: String in more_inputs: more_inputs[field].text = ""
			more_open.button_pressed = false
			_refresh()
			edited.emit())
		more_idle.add_child(remove)
	more_open.toggled.connect(func(_on: bool) -> void: _refresh())

## Where one of these fields stands among the lines, or -1. The game reads them
## however far in they stand.
func _more_at(field: String) -> int:
	for index in more.size():
		if str(more[index]).strip_edges().begins_with(field + ":"): return index
	return -1

func _more_value(at: int, field: String) -> String:
	return str(more[at]).strip_edges().substr(field.length() + 1).strip_edges() if at >= 0 else ""

static func _lead(line: String) -> String:
	return line.left(line.length() - line.lstrip(" \t").length())

## The line after a field and all that stands deeper under it.
func _more_end(at: int) -> int:
	var end := at + 1
	while end < more.size() and not str(more[end]).strip_edges().is_empty() and _lead(more[end]).length() > _lead(more[at]).length(): end += 1
	return end

## The lines to write under the declaration: what was there, with what was changed
## here, as far in as the lines there are.
func more_lines() -> Array[String]:
	var result: Array[String] = []
	var number := selected_kind() == "Number"
	var lead := "    "
	for line: String in more:
		if not line.strip_edges().is_empty():
			lead = _lead(line)
			break
	var written: Dictionary = {}
	for index in more.size():
		var line: String = more[index]
		var left_out := false
		for field: String in more_inputs:
			if not number or index != _more_at(field): continue
			written[field] = true
			var text: String = more_inputs[field].text.strip_edges()
			if text.is_empty(): left_out = true
			elif text != _more_value(index, field): line = _lead(line) + field + ": " + text
		if not left_out: result.append(line)
	if not number: return result
	var end := result.size()
	while end > 0 and result[end - 1].strip_edges().is_empty(): end -= 1
	for field: String in more_inputs:
		var text: String = more_inputs[field].text.strip_edges()
		if written.has(field) or text.is_empty(): continue
		result.insert(end, "%s%s: %s" % [lead, field, text])
		end += 1
	return result

func _number_input(title: String, writable: bool) -> LineEdit:
	var line := VBoxContainer.new()
	line.add_child(AuthoringLayout.label(title, 14))
	var input := LineEdit.new()
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.editable = writable
	input.text_changed.connect(func(_text: String) -> void: _changed())
	line.add_child(input)
	bounds.add_child(line)
	return input

static func _read_spec(spec: String) -> Dictionary:
	var parsed := FscParser.parse("== values draft\nvalues:\n    entry: " + spec + "\n", "")
	var db := ContentDB.new()
	for definition: FscParser.Definition in parsed.definitions: db._add(definition, parsed)
	return db.values.get("draft.entry", {})

func selected_kind() -> String:
	for button: Button in types.get_children():
		if button.button_pressed: return button.text
	return "Flag"

func _changed() -> void:
	if configuring: return
	touched = true
	_refresh()
	edited.emit()

func _refresh() -> void:
	var kind := selected_kind()
	hint.text = GUIDANCE[kind]
	initial.visible = kind not in ["Flag", "Time"]
	initial_label.visible = initial.visible
	initial_label.text = {"Number": "Starting number", "Text": "Starting words", "States": "Possible states (starting state first)", "List": "Starting entries"}.get(kind, "")
	initial.placeholder_text = {"Number": "Starting number (0 if empty)", "Text": "Starting words (optional)", "States": "e.g. unknown, introduced, trusted", "List": "e.g. apple, bread (optional)"}.get(kind, "")
	bounds.visible = kind == "Number"
	more_open.visible = kind == "Number" or more.any(func(line: String) -> bool: return not line.strip_edges().is_empty())
	more_box.visible = more_open.visible and more_open.button_pressed
	more_fields.visible = kind == "Number"
	more_idle.visible = kind != "Number"
	minimum.get_parent().visible = limited.button_pressed
	maximum.get_parent().visible = limited.button_pressed
	combat_limit.visible = limited.button_pressed
	combat_maximum.get_parent().visible = limited.button_pressed and combat_limit.button_pressed

func declaration() -> Dictionary:
	# Unchanged declarations retain their exact spelling and any unfamiliar syntax.
	if not touched and not original_spec.is_empty(): return {"spec": original_spec}
	var kind := selected_kind()
	var value := initial.text.strip_edges()
	if "\n" in value or "\r" in value: return {"error": "Keep the starting value on one line."}
	match kind:
		"Flag", "Time": return {"spec": kind.to_lower()}
		"Number":
			if value.is_empty(): value = "0"
			if not value.is_valid_int(): return {"error": "Enter a whole starting number."}
			var spec := "number " + value
			if limited.button_pressed:
				if not minimum.text.is_valid_int() or not maximum.text.is_valid_int(): return {"error": "Enter whole numbers for both limits."}
				var low := int(minimum.text)
				var high := int(maximum.text)
				if low > high: return {"error": "The lowest value must not exceed the highest value."}
				if int(value) < low or int(value) > high: return {"error": "Choose a starting number within the limits."}
				spec += " (%d to %d" % [low, high]
				if combat_limit.button_pressed:
					if not combat_maximum.text.is_valid_int() or int(combat_maximum.text) < high: return {"error": "The fight limit must be a whole number at least as high as the normal limit."}
					spec += ", up to %d in fights" % int(combat_maximum.text)
				spec += ")"
			return {"spec": spec}
		"Text", "List": return {"spec": kind.to_lower() + (" " + value if not value.is_empty() else "")}
		"States":
			var seen := {}
			for state: String in value.split(","):
				state = state.strip_edges()
				if RegEx.create_from_string("^[a-z][a-z0-9_]*$").search(state) == null: return {"error": "Give each state a short name using lowercase letters and underscores, separated by commas."}
				if seen.has(state): return {"error": "Each state needs a different name."}
				seen[state] = true
			if _read_spec(value).get("kind", "") != "states": return {"error": "These names describe a different value type. Choose different state names."}
			return {"spec": value}
	return {"error": "Choose what this value remembers."}
