class_name GroupRows
extends VBoxContainer
## Rows of words that belong together, one group per line, the words of a line
## separated by commas ("torso, back, arms, legs"). Each row shows its words as
## chips and adds one from the words SPECS offers. What a field is comes from SPECS.

signal edited(text: String)

## "type/field" -> the words offered, the caption of a row, the add button's words.
const SPECS := {
	"survival_rules/corruption parts": {"words": BodySystem.PARTS, "row": "Counted together", "add": "+ Add a group", "none": "No groups: every body part counts on its own."},
}

var writable := true
var spec: Dictionary = {}
var _rows: Array = []

static func has_rows(type: String, key: String) -> bool:
	return SPECS.has(type + "/" + key)

## The field as [[word, ...], ...]; `ok` is false when it is written another
## way (a value on the field's own line, deeper lines, notes between the lines),
## which is then left alone.
static func read(doc: PackDocument, field: FscParser.Field) -> Dictionary:
	var groups: Array = []
	if field == null: return {"ok": true, "groups": groups}
	if not field.value.is_empty(): return {"ok": false, "groups": groups}
	var lines := doc.lines()
	if not field.children.is_empty():
		for index in range(field.line, field.children[-1].number):
			if index < lines.size() and lines[index].strip_edges().begins_with("//"): return {"ok": false, "groups": groups}
	for child: FscParser.Line in field.children:
		if child.is_blank(): continue
		if child.indent != 4 or ":" in child.text: return {"ok": false, "groups": groups}
		var group: Array = []
		for word: String in child.text.split(",", false):
			if not word.strip_edges().is_empty(): group.append(word.strip_edges())
		if group.is_empty(): return {"ok": false, "groups": groups}
		groups.append(group)
	return {"ok": true, "groups": groups}

func configure(groups: Array, can_write: bool, rules: Dictionary) -> void:
	writable = can_write
	spec = rules
	_rows = groups.duplicate(true)
	_build()

func text() -> String:
	return "\n".join(_rows.filter(func(group: Array) -> bool: return not group.is_empty()).map(func(group: Array) -> String: return ", ".join(group)))

func count() -> int:
	return _rows.size()

func add_word(index: int, word: String) -> void:
	word = word.strip_edges().to_lower()
	if index < 0 or index >= _rows.size() or word.is_empty() or "," in word or word in _rows[index]: return
	_rows[index].append(word)
	edited.emit(text())

func remove_word(index: int, word: String) -> void:
	if index < 0 or index >= _rows.size(): return
	_rows[index].erase(word)
	if _rows[index].is_empty(): _rows.remove_at(index)
	edited.emit(text())

func add_group(word: String) -> void:
	if word.strip_edges().is_empty(): return
	_rows.append([word.strip_edges().to_lower()])
	edited.emit(text())

func remove(index: int) -> void:
	if index < 0 or index >= _rows.size(): return
	_rows.remove_at(index)
	edited.emit(text())

func move(index: int, by: int) -> void:
	var to := index + by
	if index < 0 or index >= _rows.size() or to < 0 or to >= _rows.size(): return
	var held: Array = _rows[index]
	_rows[index] = _rows[to]
	_rows[to] = held
	edited.emit(text())

## The words not used in any row yet, for a new chip.
func _free_words() -> Array:
	var used: Array = []
	for group: Array in _rows: used.append_array(group)
	return Array(spec.get("words", [])).filter(func(word: String) -> bool: return word not in used)

func _adder(index: int) -> PickerButton:
	var add := PickerButton.new()
	add.placeholder = "+ Add…" if index >= 0 else str(spec.get("add", "+ Add a group"))
	add.text = add.placeholder
	add.theme_type_variation = "AddRow"
	add.allow_typing = true
	add.disabled = not writable
	add.options = func() -> Array:
		return _free_words().map(func(word: String) -> Dictionary: return {"value": word, "label": word.replace("_", " ")})
	add.picked.connect(func(word: String) -> void:
		if index >= 0: add_word(index, word)
		else: add_group(word))
	return add

func _build() -> void:
	for child: Node in get_children(): child.queue_free()
	add_theme_constant_override("separation", 6)
	if _rows.is_empty(): add_child(AuthoringLayout.label(str(spec.get("none", "Nothing yet.")), 14, true))
	for index in _rows.size():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		line.set_meta("group", index)
		var caption := AuthoringLayout.label(str(spec.get("row", "Group")), 12, true)
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.add_child(caption)
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for word: String in _rows[index]:
			var chip := Button.new()
			chip.theme_type_variation = "Chip"
			chip.text = word.replace("_", " ") + ("  ✕" if writable else "")
			chip.tooltip_text = "Remove “" + word + "”"
			chip.disabled = not writable
			chip.pressed.connect(remove_word.bind(index, word))
			flow.add_child(chip)
		if writable: flow.add_child(_adder(index))
		line.add_child(flow)
		if writable:
			for step: Array in [["▲", -1, "Move up"], ["▼", 1, "Move down"]]:
				var mover := IconButton.new()
				mover.text = step[0]
				mover.tooltip_text = step[2]
				mover.disabled = index + int(step[1]) < 0 or index + int(step[1]) >= _rows.size()
				mover.pressed.connect(move.bind(index, int(step[1])))
				line.add_child(mover)
			var take := IconButton.new()
			take.text = "×"
			take.tooltip_text = "Remove this group"
			take.pressed.connect(remove.bind(index))
			line.add_child(take)
		add_child(line)
	if writable:
		var more := _adder(-1)
		more.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		add_child(more)
