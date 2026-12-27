class_name LockRow
extends VBoxContainer
## Who may have something (`needs:`): everyone, the game's supporters, whoever a
## condition holds for, or everyone even when what it belongs to is locked. The
## engine's LockSystem and CheatSystem say what a lock does and which one counts;
## this only words and writes it.

## The chosen lock: a condition, LockSystem.NOTHING, or "" for no lock of its own.
signal chosen(value: String)
## A condition of the author's own is wanted: the owner opens the condition builder.
signal asked

const SUPPORTERS := "supporter.active"
## What nothing else can lock: `needs: nothing` says no more there than no lock.
const WHOLE := ["pack", "cheat_rules"]
## What being locked means for each kind, in a sentence.
const MEANS := {
	"scenario": "Locked, this start is shown greyed on the New game screen, with the reason.",
	"location": "Locked, the player cannot enter this place, and is told why. Whoever is inside can always leave.",
	"event": "Locked, this event does not come up.",
	"creature": "Locked, this creature is not met while exploring or hunting. A story that starts a fight with it still does.",
	"character": "Locked, this character is not there, unless they already follow the player.",
	"command": "Locked, this command is not offered.",
	"feat": "Locked, this feat is not offered at a level up. Whoever has it keeps it.",
	"shop": "Locked, this shop is not offered.",
	"cheat": "Locked, this cheat is shown greyed with the reason. A switch that is on can still be turned off.",
	"cheat_tab": "Locked, every cheat on this tab is shown greyed, except one with a setting of its own.",
	"cheat_rules": "Locked, every cheat is shown greyed, except those on a tab, in a pack or with a setting of its own.",
	"pack": "Locked, everything in this pack that can be locked is locked with it: places, events, creatures, characters, starts, commands, feats, shops and cheats. A setting of their own comes first.",
}

static func has_lock(type: String) -> bool:
	return ContentDB.SCHEMA.get(type, {}).has("needs")

## Which entry of the list a value is: 0 no lock, 1 supporters, 2 a condition, 3 always open.
static func which(value: String, type: String = "") -> int:
	if value.is_empty(): return 0
	if value == SUPPORTERS: return 1
	if value == LockSystem.NOTHING: return 0 if type in WHOLE else 3
	return 2

## The words for the entry that leaves a thing open whatever it belongs to.
static func open_words(type: String) -> String:
	return {"cheat": "Everyone, even on a locked tab or in a locked pack", "cheat_tab": "Everyone, even in a locked window"}.get(type, "Everyone, even in a locked pack")

## What an extension adds to has a lock of its own there: {needs, pack}, or {}.
static func written_there(workspace: PackWorkspace, row: Dictionary) -> Dictionary:
	if row.def.mode != "extend" or row.def.fields.has("needs"): return {}
	var db := workspace.preview_content()
	var whole := db.get_def(row.def.type, row.def.id)
	if whole == null or not whole.fields.has("needs"): return {}
	return {"needs": whole.fields["needs"].value, "pack": _pack_name(db.pack_of(whole.path))}

## What locks a thing without a lock of its own, the nearest first as the game
## reads it: {what ("its tab Survival"), needs}, or {} when nothing does.
static func above(workspace: PackWorkspace, row: Dictionary) -> Dictionary:
	if row.def.type in WHOLE: return {}
	var db := workspace.preview_content()
	var chain: Array = []
	if row.def.type == "cheat": chain = CheatSystem.chain({"content": db}, row.def.id).slice(1)
	elif row.def.type == "cheat_tab": chain = db.all_of("cheat_rules").values().slice(0, 1)
	else:
		# The game takes the pack of the thing itself, also for what another pack adds to it.
		var whole := db.get_def(row.def.type, row.def.id)
		chain = [db.pack_of(whole.path if whole != null else row.doc.path).get("def", null)]
	for definition: FscParser.Definition in chain:
		if definition == null or not definition.fields.has("needs"): continue
		var needs: String = definition.fields["needs"].value
		if needs in ["", LockSystem.NOTHING]: return {}
		var what := "the whole Cheats window"
		if definition.type == "cheat_tab": what = "its tab " + db.typed_value("cheat_tab", definition.id, "name", definition.id)
		elif definition.type == "pack": what = "its pack " + _pack_name({"id": definition.id, "def": definition})
		return {"what": what, "needs": needs}
	return {}

static func _pack_name(pack: Dictionary) -> String:
	if pack.is_empty(): return "another pack"
	return str(pack.def.fields["name"].value) if pack.def.fields.has("name") else str(pack.id)

## For whom a lock opens, in words after a colon.
static func _whom(needs: String, workspace: PackWorkspace) -> String:
	return "supporters of the game" if needs == SUPPORTERS else "whoever this holds for: " + BlockCatalog.condition_sentence(needs, workspace)

## Who has it now, in a sentence: its own lock, else the nearest one it is locked with.
static func summary(workspace: PackWorkspace, row: Dictionary) -> String:
	var there := written_there(workspace, row)
	var value: String = there.needs if not there.is_empty() else str(row.doc.field_value(row.def, "needs"))
	match which(value, row.def.type):
		1, 2: return _whom(value, workspace).left(1).to_upper() + _whom(value, workspace).substr(1) + "."
		3: return open_words(row.def.type) + "."
	var over := above(workspace, row)
	return "Everyone." if over.is_empty() else "Locked with %s: %s." % [over.what, _whom(over.needs, workspace)]

func configure(workspace: PackWorkspace, row: Dictionary, value: String, writable: bool) -> void:
	var type: String = row.def.type
	var there := written_there(workspace, row)
	var over := above(workspace, row)
	if not there.is_empty():
		value = there.needs
		writable = false
	var now := which(value, type)
	add_theme_constant_override("separation", 6)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	add_child(line)
	var state := OptionButton.new()
	state.add_item("Everyone" if over.is_empty() else "No lock of its own")
	state.add_item("Supporters of the game")
	state.add_item("Whoever this holds for…")
	if type not in WHOLE: state.add_item(open_words(type))
	state.select(now)
	state.disabled = not writable
	state.item_selected.connect(func(index: int) -> void:
		if index == 2:
			# Shown as chosen once there is a condition: the builder can be closed without one.
			state.select(now)
			asked.emit()
		else: chosen.emit(["", SUPPORTERS, "", LockSystem.NOTHING][index]))
	line.add_child(state)
	if now == 2:
		var words := AuthoringLayout.label(BlockCatalog.condition_sentence(value, workspace), 14)
		words.theme_type_variation = "AccentLabel"
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(words)
		var change := Button.new()
		change.text = "Change…"
		change.disabled = not writable
		change.pressed.connect(func() -> void: asked.emit())
		line.add_child(change)
	if not there.is_empty(): add_child(AuthoringLayout.label("Set in %s, where this was made. What adds to it cannot change it." % there.pack, 13, true))
	if now == 0 and not over.is_empty(): add_child(AuthoringLayout.label("Locked with %s: %s. Choose “%s” to leave it open." % [over.what, _whom(over.needs, workspace), open_words(type)], 13, true))
	var means: String = MEANS.get(type, "")
	if not means.is_empty(): add_child(AuthoringLayout.label(means, 13, true))
