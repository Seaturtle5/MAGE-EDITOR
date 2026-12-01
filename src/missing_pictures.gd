class_name MissingPictures
extends AcceptDialog
## Pack › Content without a picture…: the characters, creatures, places and
## items that show no picture in the game, in your pack or in every loaded
## pack (for a pack of pictures made for another pack's content). A row opens
## its content; the list can be copied as text, to hand to an artist.
## A picture is found as the game finds it, art packs included.

## A piece of content was chosen to be opened.
signal chosen(row: Dictionary)

const KINDS := ["character", "creature", "location", "item"]

var workspace: PackWorkspace
var scope: OptionButton
var kind_boxes: Dictionary = {}  ## type -> CheckBox
var summary: Label
var list: ItemList
var found: Array = []  ## the rows listed, in the list's order
var copy_button: Button

func _init() -> void:
	title = "Content without a picture"
	ok_button_text = "Close"
	var body := VBoxContainer.new()
	body.custom_minimum_size = Vector2(560, 440)
	body.add_theme_constant_override("separation", 6)
	add_child(body)
	var tools := HFlowContainer.new()
	tools.add_theme_constant_override("h_separation", 12)
	body.add_child(tools)
	scope = OptionButton.new()
	scope.add_item("In your pack")
	scope.add_item("In every loaded pack")
	scope.tooltip_text = "Every loaded pack: for a pack of pictures made for other packs' content."
	scope.item_selected.connect(func(_index: int) -> void: refresh())
	tools.add_child(scope)
	for type: String in KINDS:
		var box := CheckBox.new()
		box.text = Wording.plural(type).capitalize()
		box.button_pressed = type != "item"  # few games draw every item
		box.toggled.connect(func(_on: bool) -> void: refresh())
		tools.add_child(box)
		kind_boxes[type] = box
	summary = Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.custom_minimum_size.x = 540
	body.add_child(summary)
	list = ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.tooltip_text = "Double-click to open it. Its picture is chosen on its page (or with the small 🖼 beside its name, for another pack's content)."
	list.item_activated.connect(func(index: int) -> void:
		if index < 0 or index >= found.size(): return
		hide()
		chosen.emit(found[index]))
	body.add_child(list)
	copy_button = add_button("Copy the list", true, "copy")
	custom_action.connect(func(action: StringName) -> void:
		if action == &"copy": DisplayServer.clipboard_set(as_text()))

func open(for_workspace: PackWorkspace) -> void:
	workspace = for_workspace
	scope.visible = workspace.pack_paths.size() > 1
	if not scope.visible: scope.select(0)
	refresh()
	popup_centered()

## The content of the chosen kinds that shows no picture, as rows.
static func find(in_workspace: PackWorkspace, types: Array, every_pack: bool) -> Dictionary:
	var content := in_workspace.preview_content()
	var out := {"rows": [], "all": 0}
	for type: String in types:
		for row: Dictionary in in_workspace.rows_of_type(type):
			if row.def.mode == "extend" or (not every_pack and not row.doc.writable): continue
			# Content another pack replaces is listed once, as the game has it.
			var now: FscParser.Definition = content.get_def(type, str(row.def.id))
			if now != null and now.path != row.doc.path: continue
			out.all += 1
			var picture := content.image_of(type, str(row.def.id))
			if picture.is_empty() or content.image_file(picture).is_empty(): out.rows.append(row)
	return out

func chosen_kinds() -> Array:
	return KINDS.filter(func(type: String) -> bool: return (kind_boxes[type] as CheckBox).button_pressed)

func refresh() -> void:
	if workspace == null: return
	var every := scope.selected == 1
	var result := find(workspace, chosen_kinds(), every)
	found = result.rows
	list.clear()
	var content := workspace.preview_content()
	for row: Dictionary in found:
		var named := content.image_of(str(row.def.type), str(row.def.id))
		list.add_item("%s  %s%s%s" % [Wording.icon(row.def.type), Wording.title(row), "   ·   " + str(row.pack) if every and not row.doc.writable else "", "" if named.is_empty() else "   ·   names the picture “%s”, which is not there" % named])
		list.set_item_tooltip(list.item_count - 1, "%s %s" % [Wording.name(row.def.type), row.def.id])
	var all := int(result.all)
	if all == 0: summary.text = "There is no content of these kinds %s." % ("in the loaded packs" if every else "in your pack yet")
	elif found.is_empty(): summary.text = "All %d have a picture." % all
	else: summary.text = "%d of %d have no picture. Double-click one to open it; a picture named like a piece of content (%s.png) is given to it when you import it." % [found.size(), all, str(found[0].def.id)]
	copy_button.disabled = found.is_empty()

## The list as text, one line for each: its kind, its name and its ID.
func as_text() -> String:
	var lines: PackedStringArray = []
	for row: Dictionary in found: lines.append("%s: %s (%s)" % [Wording.name(row.def.type).capitalize(), Wording.title(row), row.def.id])
	return "\n".join(lines) + ("\n" if not lines.is_empty() else "")
