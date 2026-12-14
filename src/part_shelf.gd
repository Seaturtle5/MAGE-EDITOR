class_name PartShelf
extends VBoxContainer
## The parts a story is built from, above the library. Drag one onto the board
## (onto a part, or onto a line) or between the blocks; a click adds it after
## the chosen part. The last entries are actions: the ones used last, then the
## common ones.

## A part was clicked: {mage_kind, part, action, title}, as it is dragged.
signal chosen(part: Dictionary)

## [kind, sign, name, what it is]. The signs are the board's.
const KINDS := [
	["text", "❝", "Text", "Speech or narration."],
	["action", "⚙", "Action", "Something happens: give an item, change a value, move the player…"],
	["check", "◇", "Check", "“Only if…”: a condition with blocks inside."],
	["response", "☰", "Response", "Something the player can choose."],
	["fight", "⚔", "Fight", "A fight with a creature, and what follows each result."],
	["pause", "‖", "Pause", "Wait until the player continues."],
	["picture", "▣", "Picture", "Show a picture."],
	["goto", "↗", "Go on", "Continue with another story."],
	["play", "▶", "Play", "Play another story, then come back."],
]
## How many actions have a part of their own.
const ACTIONS := 3

var title: Button
var body: VBoxContainer
var kinds: GridContainer
var open := true
var actions: VBoxContainer
var _listed := ""

## A button that can be dragged as the part it stands for.
class PartButton extends Button:
	var part: Dictionary = {}

	func _get_drag_data(_position: Vector2) -> Variant:
		var shown := Label.new()
		shown.text = text
		if get_viewport().gui_is_dragging(): set_drag_preview(shown)
		else: shown.free()
		return part

func _ready() -> void:
	add_theme_constant_override("separation", 3)
	title = Button.new()
	title.theme_type_variation = "Ghost"
	title.add_theme_font_size_override("font_size", 13)
	title.alignment = HORIZONTAL_ALIGNMENT_LEFT
	open = EditorPrefs.read("authoring", "parts_open", true)
	title.tooltip_text = "The parts a story is built from. Drag one onto the board or between the blocks, or click it to add it after the chosen part."
	title.pressed.connect(func() -> void:
		open = not open
		EditorPrefs.write("authoring", "parts_open", open)
		_fold())
	add_child(title)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 2)
	add_child(body)
	kinds = GridContainer.new()
	kinds.columns = 3
	kinds.add_theme_constant_override("h_separation", 2)
	kinds.add_theme_constant_override("v_separation", 2)
	body.add_child(kinds)
	for kind: Array in KINDS:
		var button := _button(DragPayload.part(str(kind[0]), str(kind[2])), "%s %s" % [kind[1], kind[2]], str(kind[3]))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		kinds.add_child(button)
	actions = VBoxContainer.new()
	actions.add_theme_constant_override("separation", 2)
	body.add_child(actions)
	_fold()
	refresh()

func _fold() -> void:
	title.text = ("▾" if open else "▸") + " PARTS"
	body.visible = open

func _button(part: Dictionary, text: String, about: String) -> PartButton:
	var button := PartButton.new()
	button.part = part
	button.text = text
	button.theme_type_variation = "Ghost"
	button.add_theme_font_size_override("font_size", 13)
	button.tooltip_text = about + "\nDrag it onto the board or between the blocks, or click to add it after the chosen part."
	button.pressed.connect(func() -> void: chosen.emit(part))
	return button

## Lists the actions with a part of their own again: the ones used last come first.
func refresh() -> void:
	if actions == null: return
	var ids: Array[String] = []
	for id: String in EditorPrefs.read("recent_blocks", "action", []) + BlockChooser.COMMON["action"]:
		if id in ids or BlockCatalog.by_id(id).is_empty(): continue
		ids.append(id)
		if ids.size() >= ACTIONS: break
	if "|".join(ids) == _listed: return
	_listed = "|".join(ids)
	AuthoringLayout.clear(actions)
	for id: String in ids:
		var candidate := BlockCatalog.by_id(id)
		var words := BlockCatalog.plain(candidate)
		var button := _button(DragPayload.part("action", words, id), "%s %s" % [candidate.icon, words], str(candidate.help) if not str(candidate.help).is_empty() else words + ".")
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		actions.add_child(button)
