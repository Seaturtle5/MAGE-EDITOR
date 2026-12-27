class_name AuthorTemplates
extends RefCounted
## Guided tasks as data: a template is .fsc text with {{placeholders}} and a
## header listing the questions to ask. All filled text is read by the engine.
##
## Header lines: `// title:`, `// about:`, `// kind:` (icon and colour),
## `// opens: field` (the story of the new content shown afterwards),
## `// next: words` (what the author does next, said once it is made),
## `// step: Title` (a page of the task) and
## `// question: key|Label|kind|default|help`. Kinds: name, prose, number,
## choice:a,b,c, responses, stages, and a content type (location, zone, form,
## item, image ...), with `?` when it may be left empty. A line `field: {{key}}`
## is left out when its answer is empty.

const CONTENT := ["location", "zone", "form", "item", "image", "creature", "character", "quest", "event", "scene", "condition", "feat"]
## What can be made on the spot when a task needs one, from only a name.
const INLINE := {
	"location": "== location {{id}}\nname: {{name}}\nzone: none\ndescription: Describe this place.",
	"zone": "== zone {{id}}\nname: {{name}}",
	"form": "== form {{id}}\nname: {{name}}\nbody type: humanoid\nscale: 3",
}
const NEW := "+"

static func available(workspace: PackWorkspace, include_game: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var game := include_game or workspace.pack_paths.any(func(path: String) -> bool: return workspace.manifest(path).get("id") == "core-mechanics")
	for folder: String in ["generic", "game"]:
		if folder == "game" and not game: continue
		var root := "res://src/templates/" + folder
		var directory := DirAccess.open(root)
		if directory == null: continue
		var files := directory.get_files()
		files.sort()
		for file: String in files:
			if not file.ends_with(".fsc"): continue
			var template := load_template(root.path_join(file), folder)
			# A game's own task takes the place of the general one of the same name (its creature, say).
			if folder != "generic": result = result.filter(func(other: Dictionary) -> bool: return other.id != template.id)
			result.append(template)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.order) < int(b.order))
	return result

static func load_template(path: String, family: String = "generic") -> Dictionary:
	var data := {"id": path.get_file().get_basename(), "title": "", "about": "", "kind": "", "order": 50, "family": family, "questions": [], "steps": [], "source": "", "opens": "", "next": ""}
	var step := ""
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("// title: "): data.title = line.trim_prefix("// title: ")
		elif line.begins_with("// about: "): data.about = line.trim_prefix("// about: ")
		elif line.begins_with("// kind: "): data.kind = line.trim_prefix("// kind: ")
		elif line.begins_with("// order: "): data.order = int(line.trim_prefix("// order: "))
		elif line.begins_with("// opens: "): data.opens = line.trim_prefix("// opens: ")
		elif line.begins_with("// next: "): data.next = line.trim_prefix("// next: ")
		elif line.begins_with("// step: "):
			step = line.trim_prefix("// step: ")
			data.steps.append(step)
		elif line.begins_with("// question: "):
			var parts := line.trim_prefix("// question: ").split("|")
			if parts.size() >= 4:
				if step.is_empty():
					step = "Questions"
					data.steps.append(step)
				data.questions.append({"key": parts[0], "label": parts[1], "kind": parts[2], "default": parts[3], "help": parts[4] if parts.size() > 4 else "", "step": step})
		else: data.source += line + "\n"
	return data

## "label=reply=back;label==end" as [{label, reply, ending}].
static func read_responses(text: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for part: String in text.split(";", false):
		var fields := part.split("=")
		if fields[0].strip_edges().is_empty(): continue
		result.append({"label": fields[0].strip_edges(), "reply": fields[1].strip_edges() if fields.size() > 1 else "", "ending": fields[2].strip_edges() if fields.size() > 2 and fields[2].strip_edges() in ["back", "end"] else "back"})
	return result

static func write_responses(responses: Array) -> String:
	var parts: Array[String] = []
	for response: Dictionary in responses: parts.append("%s=%s=%s" % [str(response.label).replace("=", " ").replace(";", ","), str(response.reply).replace("=", " ").replace(";", ","), response.ending])
	return ";".join(parts)

static func _prose_problem(label: String, value: String) -> String:
	for line: String in value.split("\n"):
		if StoryGraph._is_statement(line.strip_edges()): return "Use ordinary text in “" + label + "”. Actions and responses are added afterwards, in the story."
		if TextTemplate.compile(line).has("error"): return "“" + label + "” has brackets the game cannot read. Remove [ and ] or finish them."
	return ""

## The lines of what an author typed: the empty line between two paragraphs stays, as one.
static func _passages(text: String) -> Array[String]:
	var lines: Array[String] = []
	for line: String in text.strip_edges().split("\n"):
		var clean := line.strip_edges()
		if not clean.is_empty() or (not lines.is_empty() and not lines[-1].is_empty()): lines.append(clean)
	return lines

static func fill(template: Dictionary, answers: Dictionary, workspace: PackWorkspace) -> Dictionary:
	var values := answers.duplicate()
	var extra: Array[String] = []
	var taken: Dictionary = {}
	for question: Dictionary in template.questions:
		var kind: String = str(question.kind).trim_suffix("?")
		var optional: bool = str(question.kind).ends_with("?")
		var value: String = str(values.get(question.key, question.default)).strip_edges()
		var label: String = question.label
		if value.is_empty() and not optional: return {"error": "Still needed: " + label.to_lower().trim_suffix("?") + ".", "key": question.key}
		if kind == "name" and ("\n" in value or "\r" in value): return {"error": "The name must fit on one line.", "key": question.key}
		if kind == "number" and (not value.is_valid_int() or int(value) < 0): return {"error": label + " needs a whole number, zero or more.", "key": question.key}
		if kind.begins_with("choice:") and value not in kind.trim_prefix("choice:").split(","): return {"error": "Choose " + label.to_lower() + " from the list.", "key": question.key}
		if kind == "prose":
			var issue := _prose_problem(label, value)
			if not issue.is_empty(): return {"error": issue, "key": question.key}
		if kind == "responses":
			var lines: Array[String] = []
			var responses := read_responses(value)
			if responses.is_empty(): return {"error": "Add at least one response.", "key": question.key}
			for response: Dictionary in responses:
				if "[" in str(response.label) or "]" in str(response.label) or " -- " in str(response.label): return {"error": "Keep each response to plain words.", "key": question.key}
				var issue := _prose_problem(label, str(response.reply))
				if not issue.is_empty(): return {"error": issue, "key": question.key}
				lines.append("* " + str(response.label))
				for reply_line: String in _passages(str(response.reply)): lines.append("    " + reply_line if not reply_line.is_empty() else "")
				lines.append("    -> " + str(response.ending))
			value = "\n".join(lines)
		if kind in CONTENT and not value.is_empty():
			if value.begins_with(NEW):
				if not INLINE.has(kind): return {"error": "Choose an existing " + Wording.name(kind) + ".", "key": question.key}
				var new_name := value.trim_prefix(NEW).strip_edges()
				if new_name.is_empty() or "\n" in new_name: return {"error": "Give the new " + Wording.name(kind) + " a name.", "key": question.key}
				var new_id := workspace.unique_id(new_name, kind)
				while taken.has(kind + ":" + new_id): new_id += "_2"
				taken[kind + ":" + new_id] = true
				extra.append(str(INLINE[kind]).replace("{{id}}", new_id).replace("{{name}}", new_name))
				value = new_id
			elif not workspace.rows.any(func(row: Dictionary) -> bool: return row.def.type == kind and row.def.id == value): return {"error": "Choose an existing " + Wording.name(kind) + " for “" + label + "”.", "key": question.key}
		values[question.key] = value
	values.area_or_none = str(values.get("area", "")) if not str(values.get("area", "")).is_empty() else "none"
	if str(template.id) in ["event", "exploration_find"]:
		values.item_effect = "~ give " + str(values.get("item", "")) + " 1" if not str(values.get("item", "")).is_empty() else "// No item is given."
	if str(template.id) == "item":
		values.consumed = "no" if values.get("category") == "other" else "yes"
		values.item_reaction = ("~ drink " if values.get("category") == "drink" else "~ eat ") + str(values.get("hunger", "10")) if values.get("category") != "other" else "You use the item."
	if str(template.id) == "cheat":
		for key: String in ["name", "tab"]:
			if "[" in str(values.get(key, "")) or "]" in str(values.get(key, "")): return {"error": "Keep the name to plain words.", "key": key}
		var parts: Array[String] = []
		match str(values.acts):
			"it switches a feat on and off":
				if str(values.get("feat", "")).is_empty(): return {"error": "Choose the feat it switches.", "key": "feat"}
				parts.append("feat: " + str(values.feat))
			"it is a switch my stories ask about": parts.append("switch: yes")
			_:
				if str(values.get("text", "")).is_empty(): return {"error": "Write what the player reads when it is pressed.", "key": "text"}
				parts.append("play:")
				for line: String in _passages(str(values.text)): parts.append("    " + line if not line.is_empty() else "")
		if int(str(values.get("cost", "0"))) > 0: parts.append("score: -" + str(int(str(values.cost))))
		if values.get("who") == "supporters of the game": parts.append("needs: " + LockRow.SUPPORTERS)
		values.cheat_lines = "\n".join(parts)
		var told := _passages(str(values.get("description", "")))
		values.description_lines = "description:" + (" " + told[0] if told.size() == 1 else "".join(told.map(func(line: String) -> String: return "\n    " + line if not line.is_empty() else "\n")))
	# Fight abilities: what the button does, how often, for whom; a lasting effect's lines.
	for key: String in ["button", "name"]:
		if values.has("does") and ("[" in str(values.get(key, "")) or "]" in str(values.get(key, "")) or " -- " in str(values.get(key, ""))): return {"error": "Keep what the button says to plain words.", "key": key}
	if values.has("does"):
		var effects: Array[String] = []
		var amount := str(values.get("amount", "10"))
		match str(values.does):
			"hurts the enemy": effects.append("~ enemy.hp - " + amount)
			"heals the player": effects.append("~ heal " + amount)
			"weakens the enemy's blows": effects.append("~ enemy.damage - " + amount)
		if str(values.does) != "only starts a lasting effect" and int(amount) < 1: return {"error": "Choose by how much, 1 or more.", "key": "amount"}
		var lasting := str(values.get("effect", ""))
		if not lasting.is_empty():
			if int(str(values.get("rounds", "3"))) < 1: return {"error": "A lasting effect lasts 1 round or more.", "key": "rounds"}
			effects.append("~ %scondition %s for %s %s" % ["enemy " if values.get("on", "the enemy") == "the enemy" else "", lasting, str(values.get("rounds", "3")), "round" if str(values.get("rounds", "3")) == "1" else "rounds"])
		if effects.is_empty(): return {"error": "Choose the lasting effect it starts, or something else for it to do.", "key": "effect"}
		values.ability_effect = "\n".join(effects)
		values.limit_tag = {"once a fight": " [once a fight]", "three times a fight": " [3 times a fight]", "every 3 rounds": " [every 3 rounds]"}.get(str(values.get("often", "")), "")
		var note := str(values.get("tooltip", ""))
		if "[" in note or "]" in note: return {"error": "Keep the note to plain words.", "key": "tooltip"}
		values.button_note = " -- " + note if not note.is_empty() else ""
	if values.has("part") and values.has("form"):
		values.body_condition = "player parts are all " + str(values.form) if values.part == "the whole body" else "player %s is %s" % [values.part, values.form]
	if values.has("lasting"):
		var amount := str(values.get("amount", "5"))
		var told: Array[String] = []
		if not str(values.get("text", "")).is_empty():
			for line: String in _passages(str(values.text)): told.append("    " + line if not line.is_empty() else "")
		var parts: Array[String] = []
		var each: Array[String] = told.duplicate()
		match str(values.lasting):
			"hurts the enemy every round": each.append("    ~ enemy.hp - " + amount)
			"heals the player every round": each.append("    ~ heal " + amount)
			"stuns the enemy": parts.append("skips turn: yes")
			"weakens the enemy's blows": parts.append("while active:\n    enemy.damage - " + amount)
			"strengthens the player's blows": parts.append("while active:\n    fight.damage_bonus + " + amount)
		if str(values.lasting) != "stuns the enemy" and int(amount) < 1: return {"error": "Choose by how much, 1 or more.", "key": "amount"}
		if not each.is_empty(): parts.append("each round:\n" + "\n".join(each))
		var closing := str(values.get("ends", "")).strip_edges()
		if not closing.is_empty():
			var last: Array[String] = []
			for line: String in _passages(closing): last.append("    " + line if not line.is_empty() else "")
			parts.append("ends:\n" + "\n".join(last))
		values.effect_lines = "\n".join(parts)
	var parsed := FscParser.parse(template.source.replace("{{id}}", "draft"), "")
	var kind: String = parsed.definitions[0].type if not parsed.definitions.is_empty() else "scene"
	values.id = workspace.unique_id(str(values.get("name", "New story")), kind)
	if values.has("stages"):
		var stage_names := str(values.stages).replace(";", "\n").split("\n", false)
		if stage_names.size() < 2: return {"error": "Add at least two quest stages.", "key": "stages"}
		var ids: Array[String] = []
		var entries: Array[String] = []
		for stage: String in stage_names:
			var id := workspace.unique_id(stage.strip_edges(), "stage")
			if stage.strip_edges().is_empty() or id in ids: return {"error": "Give each quest stage a different name.", "key": "stages"}
			ids.append(id)
			entries.append(id + ": " + stage.strip_edges())
		values.stage_lines = "\n".join(entries)
		values.last_stage = ids[-1]
	var difficulty: String = values.get("strength", "even")
	var stats: Array = {"weak": [1, 10, 2], "even": [3, 25, 5], "strong": [6, 50, 10]}.get(difficulty, [3, 25, 5])
	values.merge({"level": stats[0], "hp": stats[1], "damage": stats[2]})
	var lines: Array[String] = []
	var lone := RegEx.create_from_string("^\\s*[a-z ]+: \\{\\{(\\w+)\\}\\}\\s*$")
	for line: String in str(template.source).split("\n"):
		var alone := lone.search(line)
		if alone != null and str(values.get(alone.get_string(1), "x")).is_empty(): continue
		var indent := line.left(line.length() - line.strip_edges(true, false).length())
		for key: String in values:
			line = line.replace("{{" + key + "}}", str(values[key]).replace("\r", "").replace("\n", "\n" + indent))
		lines.append(line)
	var text := "\n".join(lines)
	if "{{" in text: return {"error": "The template has an unanswered question."}
	if not extra.is_empty(): text = "\n".join(extra) + "\n" + text
	# What adds to existing content is found again under that content's own ID.
	var adds: bool = not parsed.definitions.is_empty() and parsed.definitions[0].mode == "extend"
	return {"text": text, "id": parsed.definitions[0].id if adds else values.id, "type": kind, "name": str(values.get("name", "")), "mode": "extend" if adds else "define",
		"opens": str(template.get("opens", "")), "next": str(template.get("next", ""))}

## Adds the fields of `body` (the lines under a header) to a definition of the
## working pack: under the field of the same name where it has one, else as a
## new field at its end.
static func _add_to(workspace: PackWorkspace, row: Dictionary, body: String) -> String:
	var groups: Array = []
	for line: String in body.split("\n"):
		if line.strip_edges().is_empty():
			# An empty line parts two paragraphs.
			if not groups.is_empty() and not groups[-1][2].is_empty(): groups[-1][2].append("")
			continue
		if not line.begins_with(" ") and not line.begins_with("\t"): groups.append([line.get_slice(":", 0).strip_edges(), line, []])
		elif groups.is_empty(): return "The template adds lines without a field."
		else: groups[-1][2].append(line)
	for group: Array in groups:
		while not group[2].is_empty() and str(group[2][-1]).is_empty(): group[2].pop_back()
		var current := workspace.find_row(row.doc.path, row.def.type, row.def.id, row.def.mode, row.get("ordinal", 0))
		if current.is_empty(): return "The content to add to is no longer there."
		var doc: PackDocument = current.doc
		var definition: FscParser.Definition = current.def
		var lines := doc.lines().duplicate()
		if definition.fields.has(group[0]):
			var field: FscParser.Field = definition.fields[group[0]]
			var last: int = field.children[-1].number if not field.children.is_empty() else field.line
			for at in group[2].size(): lines.insert(last + at, group[2][at])
		else:
			var end := doc.line_at(doc.block_range(definition).y - 1)
			lines.insert(end, group[1])
			for at in group[2].size(): lines.insert(end + 1 + at, group[2][at])
		doc.change("\n".join(lines))
		workspace.reindex()
	return ""

static func create(template: Dictionary, answers: Dictionary, workspace: PackWorkspace) -> Dictionary:
	var filled := fill(template, answers, workspace)
	if filled.has("error"): return filled
	var previous_errors: Array[String] = []
	var check := func() -> void:
		if workspace.rows.size() > PackWorkspace.LIGHT: workspace.check_working()
		else: workspace.validate()
	check.call()
	for diagnostic: Dictionary in workspace.diagnostics:
		if diagnostic.severity == "error": previous_errors.append(diagnostic.message)
	var error := workspace.transaction("Create " + (str(filled.name) if not str(filled.name).is_empty() else str(template.title)), func() -> String:
		if template.family == "game":
			for path: String in workspace.pack_paths:
				if workspace.manifest(path).get("id") == "core-mechanics":
					var issue := workspace.add_requirement("core-mechanics")
					if not issue.is_empty(): return issue
		var temporary := PackDocument.new("", true)
		temporary.text = filled.text
		for definition: FscParser.Definition in temporary.definitions():
			var block := temporary.block(definition)
			var first_end := block.find("\n")
			var problem := ""
			var mine: Array = workspace.rows.filter(func(row: Dictionary) -> bool: return row.doc.writable and row.def.mode == "extend" and definition.mode == "extend" and row.def.type == definition.type and row.def.id == definition.id)
			# What the pack already adds to this content takes the new lines too: one place for all of them.
			if not mine.is_empty(): problem = _add_to(workspace, mine[0], block.substr(first_end + 1))
			else: problem = workspace.create_definition(definition.type, definition.id, definition.mode, block.substr(first_end + 1))
			if not problem.is_empty(): return problem
		for question: Dictionary in template.questions:
			if str(question.kind).trim_suffix("?") not in CONTENT: continue
			for row: Dictionary in workspace.rows:
				if row.def.type == str(question.kind).trim_suffix("?") and row.def.id == answers.get(question.key) and not row.doc.writable:
					var problem := workspace.add_requirement(row.pack)
					if not problem.is_empty(): return problem
		check.call()
		for diagnostic: Dictionary in workspace.diagnostics:
			if diagnostic.severity == "error" and diagnostic.message not in previous_errors: return diagnostic.message
		return "")
	if not error.is_empty():
		check.call()
		return {"error": error}
	return filled
