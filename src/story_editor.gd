class_name StoryEditor
extends VBoxContainer
## The side editor: one story as a list of blocks an author can read, move,
## change and add to. Every change goes through exact source ranges.

signal changed(row: Dictionary)
signal problem(message: String)
signal validated
signal open_requested(type: String, id: String)
signal try_requested(row: Dictionary)
## The author chose blocks here: the board outlines the part of the flow they belong to.
signal blocks_chosen(keys: Array)

const OUTCOMES := {"won": "If the player wins", "lost": "If the player loses", "fled": "If the player flees", "won by seduction": "If the player wins by seduction", "lost by submitting": "If the player gives in"}
const STORY_NAMES := {"": "Story", "play": "Event story", "talk": "Conversation", "use": "Use story", "encounter": "Encounter", "victory": "If the creature wins", "defeated": "If the creature is defeated", "intro": "Opening", "enter": "On entering", "do": "What happens"}

var workspace: PackWorkspace
var row: Dictionary = {}
var snapshot := ""
var heading: Label
var blocks: VBoxContainer
var block_scroll: ScrollContainer
var show_line: CheckButton
var try_button: Button
var preview: StoryPreview
var folded: Dictionary = {}
var entries: Array[Dictionary] = []
var selection: Array[String] = []
var panels: Dictionary = {}
var badges: Dictionary = {}
var chooser: BlockChooser
var conditions: ConditionDialog
var response_dialog: ConfirmationDialog
var response_fields: Dictionary = {}
var explain: AcceptDialog
var pending: Callable
var check_timer: Timer
var checked_revision := -1
var writer: WritingWindow
var writing: WritingWindow
var writer_text: TextEdit
var writer_done: Callable
var focus_line := -1
## The side editor follows the board: with `part_only` it lists the blocks of the
## part chosen there and nothing else. `part_line` is the first line of that part
## (0: none is chosen, the whole story is listed); the part is found again in the
## story's flow after every change.
var part_only := true
var part_line := 0
var part_button: Button
var whole_button: Button
var _part: Dictionary = {}
## The window that asks for the name of a story made from blocks.
var _name_dialog: ConfirmationDialog
var _name_edit: LineEdit
var _name_then: Callable
## Blocks were made a story of their own: the ID of the new scene.
signal made_story(id: String)
## The responses, answers and results of the part shown: they start folded, as on the board.
var _part_folds: Dictionary = {}
var drawn_revision := -1
## Blocks copied last, for displays without a system clipboard.
static var clipboard := ""

func _ready() -> void:
	custom_minimum_size.x = 340
	var top := HBoxContainer.new()
	add_child(top)
	heading = AuthoringLayout.label("Choose a story", 18)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.clip_text = true
	top.add_child(heading)
	try_button = Button.new()
	try_button.text = "▶ Try it"
	try_button.theme_type_variation = "Ghost"
	try_button.tooltip_text = "Play this story in the real game, for the sample player of the preview. The game opens in its own window with its own saves."
	try_button.pressed.connect(func() -> void:
		if not row.is_empty(): try_requested.emit(row))
	top.add_child(try_button)
	var views := HBoxContainer.new()
	views.add_theme_constant_override("separation", 4)
	add_child(views)
	part_only = EditorPrefs.read("authoring", "part_view", true)
	var view_group := ButtonGroup.new()
	part_button = Button.new()
	part_button.text = "This part"
	part_button.tooltip_text = "List only the blocks of the part chosen on the board. Choose a part there first."
	whole_button = Button.new()
	whole_button.text = "Whole story"
	whole_button.tooltip_text = "List every block of the story, from its first line to its last."
	for button: Button in [part_button, whole_button]:
		button.toggle_mode = true
		button.button_group = view_group
		button.theme_type_variation = "StepButton"
		views.add_child(button)
	whole_button.button_pressed = true
	part_button.disabled = true
	part_button.pressed.connect(_set_part_only.bind(true))
	whole_button.pressed.connect(_set_part_only.bind(false))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	views.add_child(gap)
	show_line = CheckButton.new()
	show_line.text = "Show the line"
	show_line.tooltip_text = "Show the line of the content format under each block."
	show_line.button_pressed = EditorPrefs.read("authoring", "show_line", false)
	show_line.toggled.connect(func(enabled: bool) -> void:
		EditorPrefs.write("authoring", "show_line", enabled)
		refresh())
	views.add_child(show_line)
	var split := VSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	block_scroll = ScrollContainer.new()
	block_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	block_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	block_scroll.custom_minimum_size.y = 220
	split.add_child(block_scroll)
	blocks = VBoxContainer.new()
	blocks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blocks.add_theme_constant_override("separation", 5)
	block_scroll.add_child(blocks)
	preview = StoryPreview.new()
	preview.custom_minimum_size.y = 170
	split.add_child(preview)
	preview.line_selected.connect(_focus_line)
	preview.rendered.connect(_show_badges)
	chooser = BlockChooser.new()
	add_child(chooser)
	chooser.chosen.connect(func(line: String, keep_open: bool) -> void:
		if pending.is_valid(): pending.call(line, keep_open))
	conditions = ConditionDialog.new()
	add_child(conditions)
	conditions.applied.connect(func(condition: String) -> void:
		if pending.is_valid(): pending.call(condition, false))
	writing = WritingWindow.new()
	add_child(writing)
	writing.visibility_changed.connect(func() -> void:
		if not writing.visible: writer = null)
	explain = AcceptDialog.new()
	explain.title = "About this block"
	add_child(explain)
	_build_response_dialog()
	check_timer = Timer.new()
	check_timer.one_shot = true
	check_timer.wait_time = 0.3
	check_timer.timeout.connect(func() -> void:
		var before := _problem_mark()
		workspace.check_after_edit()
		checked_revision = workspace.revision
		if _problem_mark() != before: refresh()
		validated.emit())
	add_child(check_timer)

## The problems of the story's file, as text: the blocks are drawn again only when it changes.
func _problem_mark() -> String:
	if workspace == null or row.is_empty(): return ""
	var out: PackedStringArray = []
	for item: Dictionary in workspace.diagnostics:
		if item.path == row.doc.path and item.severity == "error": out.append("%d %s" % [int(item.line), item.message])
	return "\n".join(out)

var _drawn_problems := ""

## The window's check came back: mark the blocks it found problems in.
func problems_changed() -> void:
	if workspace == null or row.is_empty() or writer != null: return
	if _problem_mark() != _drawn_problems: refresh()

func show_story(value: PackWorkspace, selected: Dictionary) -> void:
	var same: bool = not (row.is_empty() or selected.is_empty() or row.doc.path != selected.doc.path or row.def.id != selected.def.id or row.get("script_field", "") != selected.get("script_field", ""))
	# Already drawn for this very state of the pack: nothing to do.
	if same and workspace == value and drawn_revision == value.revision and writer == null: return
	if not same:
		folded.clear()
		selection.clear()
		part_line = 0
	workspace = value
	row = selected
	refresh()

static func story_name(story: Dictionary) -> String:
	var key: String = story.get("script_field", "")
	if key.is_empty() and story.def.type not in ["scene", "text", "menu"]: key = StoryBlocks.script_key(story)
	if story.def.type == "menu" and not story.has("script_field"): return "Conversation"
	if story.def.type == "cheat" and CheatForm.STORIES.has(key): return CheatForm.story_name(story.def, key)
	return STORY_NAMES.get(key, AuthoringCatalog.INTERACTIONS.get(key, [key.capitalize()])[0])

# Long stories are drawn in two steps: the blocks in view at once, the rest
# over the next frames, a few milliseconds at a time. A block not drawn yet
# is an empty slot of the height it had last time.
var waiting: Array[Dictionary] = []
var _slots: Array[VBoxContainer] = []
var _heights: Dictionary = {}
var _eager_from := 0
var _eager_to := 0
var _eager_left := 0
var _drawn_path := ""

## What a block is made from, as a number: the same lines give the same block.
func _signature(entry: Dictionary) -> int:
	return (str(entry.indent) + "\n".join(row.doc.lines().slice(int(entry.line) - 1, int(entry.end_line) - 1))).hash()

## The source lines of the blocks in view now, or (0, 0) when none are drawn.
func _lines_in_view() -> Vector2i:
	var view := block_scroll.get_global_rect()
	var first := 0
	var last := 0
	for slot: VBoxContainer in _slots:
		if not is_instance_valid(slot) or not slot.is_inside_tree(): continue
		var span: Vector2i = slot.get_meta("lines")
		if slot.custom_minimum_size.y == 0 and slot.size.y > 0: _heights[slot.get_meta("signature")] = slot.size.y
		if not view.intersects(slot.get_global_rect()): continue
		if first == 0 or span.x < first: first = span.x
		if span.y > last: last = span.y
	return Vector2i(first, last)

func _process(_delta: float) -> void:
	if waiting.is_empty():
		set_process(false)
		return
	var began := Time.get_ticks_usec()
	while not waiting.is_empty() and Time.get_ticks_usec() - began < 5000: _draw_pending(waiting.pop_front())
	if waiting.is_empty():
		_show_selection()
		_show_badges()

func _draw_pending(unit: Dictionary) -> void:
	var slot: VBoxContainer = unit.slot
	if not is_instance_valid(slot): return
	slot.custom_minimum_size.y = 0
	_block(unit.entry, slot, unit.in_fight)

## Draws every block that is still waiting (before looking one up).
func complete() -> void:
	while not waiting.is_empty(): _draw_pending(waiting.pop_front())
	_eager_left = 0

func refresh() -> void:
	if blocks == null or workspace == null: return
	drawn_revision = workspace.revision
	if writing == null or not writing.visible: writer = null
	var view := _lines_in_view() if not row.is_empty() and _drawn_path == str(row.doc.path) + "#" + str(row.def.id) + "#" + str(row.get("script_field", "")) else Vector2i.ZERO
	if _heights.size() > 4000: _heights.clear()
	waiting.clear()
	_slots.clear()
	# The list is built away from the window and put in at once: adding
	# blocks one by one to what is on screen costs far more.
	var scrolled := block_scroll.scroll_vertical
	block_scroll.remove_child(blocks)
	blocks.queue_free()
	blocks = VBoxContainer.new()
	blocks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blocks.add_theme_constant_override("separation", 5)
	panels.clear()
	badges.clear()
	entries = []
	if not row.is_empty():
		var current := workspace.find_row(row.doc.path, row.def.type, row.def.id, row.def.mode, row.get("ordinal", 0))
		if not current.is_empty() and row.has("script_field"):
			# Rows are shared: the part of the content that is shown goes on a copy.
			current = current.duplicate()
			current.script_field = row.script_field
		row = current
	try_button.visible = not row.is_empty() and Playtest.problem().is_empty() and not Playtest.story_id(row).is_empty()
	if row.is_empty():
		part_line = 0
		_part = {}
		_show_views()
		heading.text = "Choose a story"
		blocks.add_child(AuthoringLayout.label("Choose a story card on the board, or an entry in the library, to see its blocks here.", 15, true))
		block_scroll.add_child(blocks)
		preview.show_story(workspace, row)
		return
	snapshot = row.doc.text
	_drawn_problems = _problem_mark()
	heading.text = Wording.title(row) + " › " + story_name(row)
	heading.tooltip_text = heading.text
	entries = StoryGraph.structure(row)
	selection = selection.filter(func(key: String) -> bool: return not _entry(key).is_empty())
	if not row.doc.writable:
		blocks.add_child(AuthoringLayout.label("This story belongs to the pack “%s” and cannot be changed here. Blocks can still be copied." % row.pack, 13, true))
	elif entries.is_empty():
		blocks.add_child(AuthoringLayout.label("Nothing happens here yet. Add the first block, or drop something from the library.", 14, true))
	_drawn_path = str(row.doc.path) + "#" + str(row.def.id) + "#" + str(row.get("script_field", ""))
	var shown := _find_part()
	_eager_left = 48
	if not shown.is_empty():
		# A part is a few blocks: all of them are drawn at once.
		_eager_from = 0
		_eager_to = int(shown[-1].end_line) + 1
		_render_part(shown, blocks)
	else:
		# At once: the blocks that were in view (or the first ones), and the one to focus.
		if view == Vector2i.ZERO:
			_eager_from = 0
			_eager_to = int(entries[mini(entries.size(), 16) - 1].end_line) if not entries.is_empty() else 0
		else:
			_eager_from = view.x - 8
			_eager_to = view.y + 16
		if focus_line > 0:
			_eager_from = mini(_eager_from, focus_line - 4)
			_eager_to = maxi(_eager_to, focus_line + 12)
		_render("", blocks, "fight" in StoryBlocks.contexts(row))
	_eager_left = 0
	block_scroll.add_child(blocks)
	set_process(not waiting.is_empty())
	block_scroll.set_deferred("scroll_vertical", scrolled)
	var only: Array = []
	for entry: Dictionary in shown: only.append(entry.node)
	preview.show_story(workspace, row, only)
	if check_timer != null and checked_revision != workspace.revision: check_timer.start()
	if focus_line > 0: _focus_line.call_deferred(focus_line)

func _entry(key: String) -> Dictionary:
	for entry: Dictionary in entries:
		if entry.key == key: return entry
	return {}

# ------------------------------------------------------- the part in view

## The part of the board's flow a line of the story belongs to, or {}.
func _part_at(line: int) -> Dictionary:
	if line <= 0 or row.is_empty(): return {}
	var model := StoryFlow.of(row, workspace)
	return model.node(model.node_at(line))

## Takes the part a line belongs to as the chosen one. Returns whether that is another than before.
func _note_part(line: int) -> bool:
	var found := _part_at(line)
	var first := int(found.line) if not found.is_empty() else 0
	if first == part_line: return false
	part_line = first
	return true

## Finds the chosen part again and returns the blocks to list for it: none when
## the whole story is listed.
func _find_part() -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	_part = {}
	_part_folds.clear()
	var found := _part_at(part_line)
	if found.is_empty(): part_line = 0
	elif part_only:
		for key: String in found.keys:
			var entry := _entry(key)
			# A response is listed in its list of responses, as the board's part shows them together.
			if not entry.is_empty() and entry.node.kind == "response": entry = _entry(str(entry.parent))
			if not entry.is_empty() and not shown.any(func(other: Dictionary) -> bool: return is_same(other, entry)): shown.append(entry)
		if not shown.is_empty(): _part = found
	_show_views()
	return shown

## The two buttons say which view is listed: "This part" cannot be chosen before a part is.
func _show_views() -> void:
	if part_button == null: return
	part_button.disabled = part_line == 0
	part_button.set_pressed_no_signal(not _part.is_empty())
	whole_button.set_pressed_no_signal(_part.is_empty())

func _set_part_only(value: bool) -> void:
	part_only = value
	EditorPrefs.write("authoring", "part_view", value)
	refresh()
	# In the whole story the part's blocks are outlined and brought into view.
	var found := _part_at(part_line)
	if not found.is_empty(): select_blocks(found.keys)

## Lists the blocks of one part: where it stands, its blocks, and a row to add after them.
func _render_part(shown: Array[Dictionary], host: VBoxContainer) -> void:
	var inside := _where(shown[0])
	if not inside.is_empty():
		var crumb := Label.new()
		crumb.text = "Inside " + inside
		crumb.tooltip_text = crumb.text + "\nWhere this part stands in the story. “Whole story” lists it with everything around it."
		crumb.mouse_filter = Control.MOUSE_FILTER_PASS
		crumb.clip_text = true
		crumb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		crumb.theme_type_variation = "MutedLabel"
		crumb.add_theme_font_size_override("font_size", 13)
		host.add_child(crumb)
	var in_fight: bool = "fight" in StoryBlocks.contexts(row) or _inside_fight(_entry(str(shown[0].parent)))
	for entry: Dictionary in shown:
		for kid: Dictionary in StoryBlocks.children(entries, entry.key):
			if kid.node.kind in ["response", "branch", "outcome"] and not StoryBlocks.children(entries, kid.key).is_empty(): _part_folds[kid.key] = true
		_place(entry, host, in_fight)
	var last: Dictionary = shown[-1]
	var parent := _entry(str(last.parent))
	var siblings := StoryBlocks.children(entries, str(last.parent))
	var at_end: bool = not siblings.is_empty() and is_same(siblings[-1], last)
	# What closes a story (its responses, the story it goes on with) stays last: nothing is added after it.
	if at_end and last.node.kind in ["choices", "goto"] and not last.node.has("inline_field"): return
	if at_end: _add_row(host, parent, in_fight)
	else: _add_row(host, parent, in_fight, func() -> Dictionary: return StoryBlocks.after_spot(_unit(last)))

## Where a block stands in the story, in words: the responses, answers and results it is inside of.
func _where(entry: Dictionary) -> String:
	var names: PackedStringArray = []
	var at := _entry(str(entry.parent))
	while not at.is_empty():
		match str(at.node.kind):
			"response": names.append("“" + str(at.node.label) + "”")
			"branch":
				var words: String = str(at.node.get("condition", ""))
				names.append("Otherwise" if words.is_empty() else "If " + _lower(BlockCatalog.condition_sentence(words, workspace)))
			"outcome": names.append(str(OUTCOMES.get(str(at.node.label), str(at.node.label).capitalize())))
			"fight": names.append("Fight")
		at = _entry(str(at.parent))
	names.reverse()
	return " › ".join(names)

## Whether a block that holds others is folded: as its fold button was left, or as the view starts it.
func _closed(key: String) -> bool:
	return bool(folded.get(key, _part_folds.has(key)))

func _siblings(entry: Dictionary) -> Array[Dictionary]:
	return StoryBlocks.children(entries, str(entry.parent)).filter(func(other: Dictionary) -> bool: return other.node.kind not in ["choices", "branch", "outcome"] or other.node.kind == entry.node.kind)

# ------------------------------------------------------------------ drawing

func _render(parent_key: String, host: VBoxContainer, in_fight: bool) -> void:
	var kids := StoryBlocks.children(entries, parent_key)
	var parent := _entry(parent_key)
	var closing: bool = not kids.is_empty() and kids[-1].node.kind in ["choices", "goto"] and not kids[-1].node.has("inline_field")
	# A list of responses inside other content holds responses only: no text or actions beside them.
	var responses_only: bool = parent_key.is_empty() and row.has("script_field") and ContentDB.SCHEMA.get(row.def.type, {}).get(row.script_field, "") == "menu"
	for entry: Dictionary in kids:
		if closing and is_same(entry, kids[-1]) and not responses_only: _add_row(host, parent, in_fight)
		_place(entry, host, in_fight)
	if responses_only and kids.is_empty() and row.doc.writable:
		var first := _ghost("+ Response", "Add the first response the player can choose here.", "AddRow")
		first.pressed.connect(func() -> void: _insert({"field": row.script_field}, "* New response", "Add a response"))
		host.add_child(first)
	elif not closing and not responses_only: _add_row(host, parent, in_fight)

## Gives a block its slot, and draws it now if it is in view.
func _place(entry: Dictionary, host: VBoxContainer, in_fight: bool) -> void:
	var slot := VBoxContainer.new()
	slot.add_theme_constant_override("separation", 5)
	var signature := _signature(entry)
	slot.set_meta("signature", signature)
	slot.set_meta("lines", Vector2i(int(entry.line), int(entry.end_line)))
	host.add_child(slot)
	_slots.append(slot)
	if _eager_left > 0 and int(entry.end_line) > _eager_from and int(entry.line) <= _eager_to:
		_eager_left -= 1
		_block(entry, slot, in_fight)
	else:
		slot.custom_minimum_size.y = _heights.get(signature, 34.0 * maxi(1, int(entry.end_line) - int(entry.line)))
		waiting.append({"entry": entry, "slot": slot, "in_fight": in_fight})

func _block(entry: Dictionary, host: VBoxContainer, in_fight: bool) -> void:
	match str(entry.node.kind):
		"choices":
			host.add_child(AuthoringLayout.label("The player chooses:", 13, true))
			for response: Dictionary in StoryBlocks.children(entries, entry.key): _container(response, host, in_fight)
			if row.doc.writable:
				var add := _ghost("+ Response", "Add another response the player can choose.", "AddRow")
				add.pressed.connect(func() -> void: _insert({"line": entry.end_line, "indent": entry.indent}, "* New response", "Add a response"))
				host.add_child(add)
		"if":
			for branch: Dictionary in StoryBlocks.children(entries, entry.key): _container(branch, host, in_fight)
		"fight":
			_container(entry, host, true)
		_: _leaf(entry, host)

## A condition with more letters than this is written under "Only if", not beside it.
const LONG_CONDITION := 26

func _panel(entry: Dictionary, host: VBoxContainer, container: bool) -> VBoxContainer:
	var panel := DropPanel.new()
	panel.split = not container
	panel.theme_type_variation = "BlockSelected" if entry.key in selection else "Block"
	panel.focus_mode = Control.FOCUS_ALL
	panel.set_meta("source_line", entry.line)
	panel.accepts = func(data: Dictionary) -> bool:
		if not row.doc.writable: return false
		if DragPayload.is_part(data): return true
		if data.get("mage_kind") == "block": return data.get("path") == row.doc.path and data.get("snapshot") == snapshot and data.get("key") != entry.key
		return not DragPayload.resolve(workspace, data).is_empty()
	panel.dropped.connect(func(data: Dictionary, upper: bool) -> void:
		var spot := StoryBlocks.end_spot(row, entries, entry) if container else StoryBlocks.before_spot(_unit(entry)) if upper else StoryBlocks.after_spot(_unit(entry))
		_dropped(data, spot))
	panel.gui_input.connect(_block_input.bind(entry))
	host.add_child(panel)
	panels[entry.key] = panel
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	panel.add_child(body)
	for diagnostic: Dictionary in workspace.problems_at(row.doc.path, int(entry.line)):
		if diagnostic.severity == "error":
			if entry.key not in selection: panel.theme_type_variation = "BlockProblem"
			var hint := AuthoringLayout.label("⚠ " + str(diagnostic.message), 13)
			hint.theme_type_variation = "ErrorLabel"
			body.add_child(hint)
	return body

func _bar(entry: Dictionary, body: VBoxContainer, icon: String) -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	body.add_child(bar)
	var unit := _unit(entry)
	var movable: bool = row.doc.writable and not unit.node.has("inline_field") and unit.node.kind not in ["outcome", "choices"] and (entry.node.kind != "branch" or is_same(_first_branch(unit), entry))
	var handle := BlockHandle.new()
	handle.text = "⠿"
	handle.disabled = not movable
	handle.tooltip_text = "Drag to move. Hold Ctrl to copy. The ⋯ menu moves blocks from the keyboard." if movable else "This part stays with its block."
	handle.payload = {"mage_kind": "block", "path": row.doc.path, "snapshot": snapshot, "key": unit.key}
	# The handle and the icon stay at the block's first line: beside a long passage they would
	# otherwise sit in its middle, out of sight.
	handle.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bar.add_child(handle)
	var symbol := Label.new()
	symbol.text = icon
	symbol.custom_minimum_size = Vector2(22, 26)
	symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	symbol.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bar.add_child(symbol)
	return bar

func _finish(entry: Dictionary, body: VBoxContainer, bar: HBoxContainer) -> void:
	var more := _icon("⋯", "More: edit, duplicate, move, wrap in a condition, remove, explain.")
	more.pressed.connect(func() -> void: _open_menu(entry, more))
	more.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bar.add_child(more)
	if show_line.button_pressed:
		var raw := AuthoringLayout.label(row.doc.lines()[int(entry.line) - 1].strip_edges(), 12)
		raw.theme_type_variation = "CodeLabel"
		body.add_child(raw)

func _ghost(text: String, tooltip: String = "", variation: String = "Ghost") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.theme_type_variation = variation
	button.focus_mode = Control.FOCUS_NONE
	return button

func _icon(text: String, tooltip: String = "") -> IconButton:
	var button := IconButton.new()
	button.text = text
	button.tooltip_text = tooltip
	return button

func _add_button(text: String, tooltip: String) -> AddButton:
	var button := AddButton.new()
	button.text = text
	button.tooltip_text = tooltip
	button.theme_type_variation = "AddRow"
	button.focus_mode = Control.FOCUS_NONE
	return button

func _link(text: String, action: Callable, tooltip: String = "") -> Label:
	var label := AuthoringLayout.label(text, 15)
	label.theme_type_variation = "AccentLabel"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_STOP
	label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	label.tooltip_text = tooltip
	label.gui_input.connect(func(input: InputEvent) -> void:
		if input is InputEventMouseButton and input.pressed and input.button_index == MOUSE_BUTTON_LEFT and row.doc.writable: action.call())
	return label

func _plain(text: String, muted: bool = false) -> Label:
	var label := AuthoringLayout.label(text, 15, muted)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## The entry that moves as one: an "if" for its first branch, else the entry itself.
func _unit(entry: Dictionary) -> Dictionary:
	return _entry(str(entry.parent)) if entry.node.kind == "branch" else entry

func _first_branch(block: Dictionary) -> Dictionary:
	var branches := StoryBlocks.children(entries, str(block.key))
	return branches[0] if not branches.is_empty() else {}

func _leaf(entry: Dictionary, host: VBoxContainer) -> void:
	var node: Dictionary = entry.node
	var writable: bool = row.doc.writable
	var body := _panel(entry, host, false)
	match str(node.kind):
		"text":
			var bar := _bar(entry, body, "💬")
			var prose := RichTextLabel.new()
			prose.bbcode_enabled = not show_line.button_pressed
			prose.fit_content = true
			prose.scroll_active = false
			prose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			prose.selection_enabled = false
			prose.add_theme_font_override("normal_font", EditorTheme.font("Literata.ttf"))
			prose.add_theme_font_override("italics_font", EditorTheme.font("Literata-Italic.ttf"))
			prose.add_theme_font_override("bold_font", EditorTheme.font("Literata.ttf"))
			prose.add_theme_font_size_override("normal_font_size", 15)
			prose.add_theme_font_size_override("italics_font_size", 15)
			prose.add_theme_font_size_override("bold_font_size", 15)
			prose.add_theme_color_override("default_color", EditorTheme.color("text"))
			# A width before the text: without one a long paragraph is first laid out one letter per line.
			prose.size.x = maxf(240.0, block_scroll.size.x - 90.0 - 14.0 * str(entry.indent).length() / 4.0)
			prose.text = str(node.text) if show_line.button_pressed else Wording.marked(str(node.text), workspace)
			prose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			prose.mouse_filter = Control.MOUSE_FILTER_PASS
			prose.tooltip_text = "Double-click to write here. Coloured words change with the game: a name, a condition, one of several versions."
			bar.add_child(prose)
			if writable:
				var write := _icon("✎", "Write (or double-click the text)")
				write.pressed.connect(func() -> void: _write(entry))
				write.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				bar.add_child(write)
			_finish(entry, body, bar)
		"effect":
			var read := BlockCatalog.read_line(str(node.text))
			var bar := _bar(entry, body, str(read.entry.icon) if not read.is_empty() else "🔒")
			if read.is_empty():
				var kept := AuthoringLayout.label("Kept as written: " + str(node.text), 14, true)
				kept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				kept.tooltip_text = "The editor cannot show this action as a sentence yet. It is kept exactly as it is and still runs in the game."
				bar.add_child(kept)
			else:
				var view := SentenceView.new()
				view.event = row.def.id if row.def.type == "event" else ""
				view.show_sentence(workspace, read.entry, read.slots, writable)
				if read.quiet: view.words("(without telling the player)", "MutedLabel")
				view.slot_changed.connect(func(name: String, value: String) -> void:
					var slots: Dictionary = read.slots.duplicate()
					slots[name] = value
					_set_action(entry, read.entry, slots, read.quiet))
				bar.add_child(view)
			_finish(entry, body, bar)
		"goto", "play":
			var target: String = str(node.target) if node.kind == "goto" else StoryGraph.play_target(node)
			var bar := _bar(entry, body, {"back": "↩", "end": "⏹"}.get(target, "➜") if node.kind == "goto" else "▶")
			var flow := HFlowContainer.new()
			flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(flow)
			flow.add_child(_plain("Then" if node.kind == "goto" else "Play"))
			var picker := _story_picker(node.kind == "goto")
			picker.set_value(target)
			picker.disabled = not writable or (node.kind == "play" and target.is_empty())
			picker.picked.connect(func(next: String) -> void:
				_perform("Change where this leads", func() -> String:
					return StoryBlocks.set_line(row, entry, "-> " + next, snapshot) if node.kind == "goto" else StoryGraph.set_play_target(row, node, next)))
			flow.add_child(picker)
			if node.kind == "play":
				var rest := str(node.target).substr(target.length()).strip_edges()
				flow.add_child(_plain((rest + ", " if not rest.is_empty() else "") + "then come back", true))
			if not target.is_empty() and target not in ["back", "end"]:
				var jump := _icon("↗", "Open that story")
				jump.pressed.connect(func() -> void: open_requested.emit("scene", target))
				bar.add_child(jump)
			_finish(entry, body, bar)
		"show":
			var bar := _bar(entry, body, "🖼")
			var flow := HFlowContainer.new()
			flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(flow)
			flow.add_child(_plain("Show the picture"))
			var picture := SlotControl.make(workspace, {"name": "image", "kind": "image", "default": "", "hidden": false, "optional": false}, str(node.image) if not str(node.image).is_empty() else "nothing")
			picture.picker.disabled = not writable
			picture.edited.connect(func() -> void: _perform("Change the picture", func() -> String: return StoryBlocks.set_line(row, entry, "show " + picture.value(), snapshot)))
			flow.add_child(picture)
			_finish(entry, body, bar)
		"page_break":
			var bar := _bar(entry, body, "⏸")
			var pause := _plain("Pause until the player continues", true)
			pause.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(pause)
			_finish(entry, body, bar)
		_:
			var bar := _bar(entry, body, "🔒")
			var kept := _plain("Kept block", true)
			kept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(kept)
			_finish(entry, body, bar)

func _story_picker(with_endings: bool) -> PickerButton:
	var picker := PickerButton.new()
	picker.placeholder = "Choose a story…"
	picker.workspace = workspace
	picker.drop_kinds = ["scene", "menu"]
	picker.allow_typing = true
	picker.label_for = func(id: String) -> String: return {"back": "go back to the list of responses", "end": "the story ends here"}.get(id, ("continue with " if with_endings else "") + BlockCatalog.content_label("scene", id, workspace))
	picker.options = func() -> Array:
		var result: Array = []
		if with_endings:
			result.append({"value": "back", "label": "go back to the list of responses"})
			result.append({"value": "end", "label": "the story ends here"})
		for other: Dictionary in workspace.rows:
			if other.def.type in ["scene", "menu"] and other.def.mode != "extend":
				result.append({"value": other.def.id, "label": Wording.title(other), "detail": "" if other.doc.writable else str(other.pack)})
		return result
	return picker

func _container(entry: Dictionary, host: VBoxContainer, in_fight: bool) -> void:
	var node: Dictionary = entry.node
	var writable: bool = row.doc.writable
	var body := _panel(entry, host, true)
	var kids := StoryBlocks.children(entries, entry.key)
	var closed := _closed(str(entry.key))
	var icon: String = {"response": "›", "fight": "⚔", "outcome": "⚑"}.get(node.kind, "◇")
	var bar := _bar(entry, body, icon)
	var fold := _icon("▸" if closed else "▾", "Fold or unfold")
	fold.pressed.connect(func() -> void:
		folded[entry.key] = not closed
		refresh())
	fold.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	bar.add_child(fold)
	bar.move_child(fold, 1)
	match str(node.kind):
		"response":
			var column := VBoxContainer.new()
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			column.add_theme_constant_override("separation", 2)
			bar.add_child(column)
			var label := _link("“" + str(node.label) + "”", func() -> void: _edit_response(entry), "Change this response")
			label.theme_type_variation = "StoryLabel"
			column.add_child(label)
			var notes: Array[String] = []
			if not str(node.get("description", "")).is_empty(): notes.append(str(node.description))
			if not str(node.get("condition", "")).is_empty(): notes.append("Only if " + _lower(BlockCatalog.condition_sentence(str(node.condition), workspace)))
			if node.get("then_leave", false): notes.append("Then the conversation ends")
			if node.get("always_shown", false): notes.append("Shown greyed out when it cannot be chosen")
			if node.get("not_implemented", false): notes.append("Not yet implemented: shown greyed out and never chosen")
			var limit := StoryBlocks.limit_words(int(node.get("uses", 0)), int(node.get("every", 0)))
			if not limit.is_empty(): notes.append(limit)
			if not notes.is_empty(): column.add_child(AuthoringLayout.label(" · ".join(notes), 13, true))
		"branch":
			var words: String = str(node.get("condition", ""))
			var first: bool = is_same(_first_branch(_unit(entry)), entry)
			if words.is_empty():
				var otherwise := _plain("Otherwise")
				otherwise.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bar.add_child(otherwise)
			else:
				var sentence := _lower(BlockCatalog.condition_sentence(words, workspace))
				var link := _link(sentence, func() -> void: _edit_condition(entry), "Change this condition")
				if sentence.length() > LONG_CONDITION:
					# A long condition gets the line below "Only if" to itself, at the box's whole width.
					var column := VBoxContainer.new()
					column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					column.add_theme_constant_override("separation", 0)
					column.add_child(_plain("Only if" if first else "Otherwise, if", true))
					column.add_child(link)
					bar.add_child(column)
				else:
					bar.add_child(_plain("Only if" if first else "Otherwise, if", true))
					bar.add_child(link)
			var badge := Label.new()
			badge.add_theme_font_size_override("font_size", 12)
			bar.add_child(badge)
			badges[int(entry.line)] = badge
		"fight":
			var flow := HFlowContainer.new()
			flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(flow)
			flow.add_child(_plain("Fight"))
			if node.has("zones"): flow.add_child(_plain("a random creature of " + ", ".join(node.zones.map(func(id: String) -> String: return BlockCatalog.content_label("zone", id, workspace)))))
			elif node.has("creatures"): flow.add_child(_plain(", ".join(node.creatures.map(func(id: String) -> String: return BlockCatalog.content_label("creature", id, workspace))) + ", one after another"))
			elif "." in str(node.creature):
				# `fight picked.creature:` fights the creature a value holds; with none held the story goes on.
				flow.add_child(_plain("the creature kept in “" + str(node.creature).replace("_", " ") + "”"))
			else:
				var creature := SlotControl.make(workspace, {"name": "creature", "kind": "creature", "default": "", "hidden": false, "optional": false}, str(node.creature))
				creature.picker.disabled = not writable
				creature.edited.connect(func() -> void: _perform("Change the creature to fight", func() -> String:
					var line: String = row.doc.lines()[int(entry.line) - 1].strip_edges()
					return StoryBlocks.set_line(row, entry, "fight " + creature.value() + line.substr(6 + str(node.creature).length()), snapshot)))
				flow.add_child(creature)
				if not str(node.get("variant", "")).is_empty(): flow.add_child(_plain("(" + str(node.variant) + ")", true))
				if node.has("times"): flow.add_child(_plain(str(node.times) + " times in a row", true))
			# How the creature's own texts play (its encounter, vore offer, trophies, beaten and winning scenes), and where it is met.
			var texts := OptionButton.new()
			var ways: Array[String] = ["", "quietly", "with its texts"]
			texts.add_item("with its own texts")
			texts.add_item("quietly, without its own texts")
			texts.add_item("with its texts, also in an event found by exploring")
			texts.tooltip_text = "Quietly leaves out the creature's encounter, vore offer, trophies and loot and its scenes after the fight; this story tells what happens. In events found by exploring, hunting or scavenging every fight is quiet unless it keeps its texts."
			texts.select(1 if node.get("quiet", false) else 2 if node.get("texts", false) else 0)
			texts.disabled = not writable
			var away := CheckBox.new()
			away.text = "away from home"
			away.tooltip_text = "The creature is met away from its usual place; its texts can tell (“fight is away from home”)."
			away.button_pressed = node.get("away", false)
			away.disabled = not writable
			var rewrite := func(label: String) -> void:
				_perform(label, func() -> String:
					var line: String = row.doc.lines()[int(entry.line) - 1]
					return StoryBlocks.set_line(row, entry, StoryBlocks.fight_line(line, away.button_pressed, ways[texts.selected]), snapshot))
			texts.item_selected.connect(func(_index: int) -> void: rewrite.call("Change how the creature's texts play"))
			away.toggled.connect(func(_on: bool) -> void: rewrite.call("Change where the creature is met"))
			flow.add_child(texts)
			flow.add_child(away)
		"outcome":
			var title := _plain(OUTCOMES.get(str(node.label), str(node.label).capitalize()))
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(title)
	if closed: bar.add_child(_plain("%d inside" % kids.size(), true))
	_finish(entry, body, bar)
	if closed: return
	var nest := MarginContainer.new()
	nest.add_theme_constant_override("margin_left", 14)
	body.add_child(nest)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 5)
	nest.add_child(inner)
	if node.kind == "fight":
		for outcome: Dictionary in kids: _container(outcome, inner, true)
	else: _render(entry.key, inner, in_fight)

static func _lower(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)

class AddHere extends HBoxContainer:
	signal dropped(data: Dictionary)
	var accepts: Callable

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and accepts.is_valid() and accepts.call(data)

	func _drop_data(_position: Vector2, data: Variant) -> void:
		dropped.emit(data)

## A button of an "add here" row: what is dropped on it lands in its row.
class AddButton extends Button:
	func _can_drop_data(position: Vector2, data: Variant) -> bool:
		return (get_parent() as AddHere)._can_drop_data(position, data)

	func _drop_data(position: Vector2, data: Variant) -> void:
		(get_parent() as AddHere)._drop_data(position, data)

func _add_row(host: VBoxContainer, parent: Dictionary, in_fight: bool, where: Callable = Callable()) -> void:
	if not row.doc.writable: return
	var spot: Callable = where if where.is_valid() else func() -> Dictionary: return StoryBlocks.end_spot(row, entries, parent)
	var bar := AddHere.new()
	bar.add_theme_constant_override("separation", 4)
	bar.accepts = func(data: Dictionary) -> bool:
		if DragPayload.is_part(data): return true
		if data.get("mage_kind") == "block": return data.get("path") == row.doc.path and data.get("snapshot") == snapshot
		return not DragPayload.resolve(workspace, data).is_empty()
	bar.dropped.connect(func(data: Dictionary) -> void: _dropped(data, spot.call()))
	host.add_child(bar)
	var text := _add_button("+ Text", "Add speech or narration here (Ctrl+Enter). Library entries can be dropped here.")
	text.pressed.connect(func() -> void: _write({}, spot.call(), bar))
	bar.add_child(text)
	var action := _add_button("+ Action", "Add something that happens: give an item, change a counter, move the player… Library entries can be dropped here.")
	action.pressed.connect(func() -> void: _choose_action(spot.call(), in_fight))
	bar.add_child(action)
	# At the story's own level the button says what it holds; inside a block it stays short.
	var more := _add_button("+ Condition, response, fight… ▾" if parent.is_empty() else "+ More ▾", "Conditions, responses, links to other stories, pictures, pauses and fights.")
	more.pressed.connect(func() -> void: _open_add_menu(more, spot.call(), in_fight))
	bar.add_child(more)
	bar.set_meta("spot", spot)

# ----------------------------------------------------------------- changing

func _perform(label: String, operation: Callable) -> bool:
	if row.is_empty() or row.doc.text != snapshot:
		problem.emit("This story changed. Choose it again before editing.")
		return false
	var timing := Perf.start()
	var error := workspace.transaction(label, func() -> String:
		var result: String = operation.call()
		if not result.is_empty(): return result
		var parsed: FscParser.Result = row.doc.parsed()
		if not parsed.ok(): return str(parsed.diagnostics[0].message)
		return "")
	if not error.is_empty():
		problem.emit(error)
		return false
	Perf.stop("story editor: change the text", timing)
	timing = Perf.start()
	refresh()
	Perf.stop("story editor: draw the blocks", timing)
	timing = Perf.start()
	changed.emit(row)
	Perf.stop("story editor: the rest of the window", timing)
	return true

func _insert(spot: Dictionary, content: String, label: String) -> bool:
	return _perform(label, func() -> String: return StoryBlocks.insert(row, spot, content, snapshot))

func _require(line: String) -> String:
	var read := BlockCatalog.read_line(line)
	if read.is_empty(): return ""
	for slot: Dictionary in read.entry.slots:
		var value: String = read.slots.get(slot.name, "")
		if value.is_empty(): continue
		var issue := ""
		if str(slot.kind).begins_with("value"): issue = workspace.require_value(value)
		elif slot.kind in PackWorkspace.types(): issue = workspace.require_content(slot.kind, value)
		if not issue.is_empty(): return issue
	return ""

func _set_action(entry: Dictionary, candidate: Dictionary, slots: Dictionary, quiet: bool) -> void:
	var line := BlockCatalog.action_line(candidate, slots, quiet)
	var compiled := Effect.compile(line)
	if compiled.has("error"):
		problem.emit("The engine cannot read this: " + str(compiled.error))
		return
	_perform("Change “" + BlockCatalog.sentence(line, workspace) + "”", func() -> String:
		var issue := StoryBlocks.set_line(row, entry, "~ " + line, snapshot)
		return issue if not issue.is_empty() else _require(line))

func _choose_action(spot: Dictionary, in_fight: bool, offers: Array = []) -> void:
	var place := [spot]
	pending = func(line: String, keep_open: bool) -> void:
		var before: int = row.doc.text.count("\n")
		var done := _perform("Add “" + BlockCatalog.sentence(line, workspace) + "”", func() -> String:
			var issue := StoryBlocks.insert(row, place[0], "~ " + line, snapshot)
			return issue if not issue.is_empty() else _require(line))
		# "Add & next" keeps adding below what was just added.
		if done and keep_open and place[0].has("line"): place[0] = {"line": int(place[0].line) + row.doc.text.count("\n") - before, "indent": place[0].indent}
		elif done and keep_open: place[0] = StoryBlocks.end_spot(row, entries, {})
	chooser.open(workspace, "action", StoryBlocks.contexts(row, in_fight), offers, {}, row.def.id if row.def.type == "event" else "")

func _edit_action(entry: Dictionary, in_fight: bool) -> void:
	var read := BlockCatalog.read_line(str(entry.node.text))
	if read.is_empty(): return
	pending = func(line: String, _keep_open: bool) -> void:
		_perform("Change “" + BlockCatalog.sentence(line, workspace) + "”", func() -> String:
			var issue := StoryBlocks.set_line(row, entry, "~ " + line, snapshot)
			return issue if not issue.is_empty() else _require(line))
	chooser.open(workspace, "action", StoryBlocks.contexts(row, in_fight), [], read, row.def.id if row.def.type == "event" else "")

func _ask_condition(text: String, title: String, then: Callable) -> void:
	pending = func(condition: String, _keep_open: bool) -> void: then.call(condition)
	conditions.open(workspace, text, StoryBlocks.contexts(row), row.def.id if row.def.type == "event" else "", title)

func _edit_condition(entry: Dictionary) -> void:
	_ask_condition(str(entry.node.condition), "Change the condition", func(condition: String) -> void:
		_perform("Change a condition", func() -> String:
			var issue := StoryGraph.set_branch_condition(row, entry.node, condition)
			return issue if not issue.is_empty() else workspace.require_condition(Condition.compile(condition))))

func _wrap(targets: Array[Dictionary]) -> void:
	_ask_condition("", "Only if…", func(condition: String) -> void:
		_perform("Put %s inside “Only if”" % ("a block" if targets.size() == 1 else "%d blocks" % targets.size()), func() -> String:
			var ordered := targets.duplicate()
			ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.line) < int(b.line))
			for index in range(1, ordered.size()):
				if int(ordered[index].line) != int(ordered[index - 1].end_line): return "Choose blocks that follow each other."
			var whole := {"node": {"kind": "group"}, "line": ordered[0].line, "end_line": ordered[-1].end_line, "indent": ordered[0].indent}
			var issue := StoryGraph.wrap_in_condition(row, whole, condition, snapshot)
			return issue if not issue.is_empty() else workspace.require_condition(Condition.compile(condition))))

## Asks for a name and makes the blocks a story of their own, played from where they stood.
func make_story(targets: Array[Dictionary]) -> void:
	if targets.is_empty(): return
	if _name_dialog == null:
		_name_dialog = ConfirmationDialog.new()
		_name_dialog.title = "A story of its own"
		_name_dialog.ok_button_text = "Make the story"
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		var note := Label.new()
		note.custom_minimum_size.x = 420
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.text = "The blocks become a story of their own, written after this one in the same file. Here the story plays it and comes back. Other stories can then lead to it too."
		box.add_child(note)
		_name_edit = LineEdit.new()
		_name_edit.placeholder_text = "Name of the new story"
		_name_edit.text_changed.connect(func(text: String) -> void: _name_dialog.get_ok_button().disabled = text.strip_edges().is_empty())
		box.add_child(_name_edit)
		_name_dialog.add_child(box)
		_name_dialog.register_text_enter(_name_edit)
		_name_dialog.confirmed.connect(func() -> void:
			var named := _name_edit.text.strip_edges()
			if not named.is_empty() and _name_then.is_valid(): _name_then.call(named))
		add_child(_name_dialog)
	_name_then = func(named: String) -> void:
		var id := workspace.unique_id(named, "scene")
		if _perform("Make a story of its own", func() -> String: return StoryBlocks.make_story(row, targets, id, snapshot)): made_story.emit(id)
	_name_edit.text = ""
	_name_dialog.get_ok_button().disabled = true
	AuthoringLayout.popup(_name_dialog, Vector2i(480, 220))
	_name_edit.grab_focus()

func _dropped(data: Dictionary, spot: Dictionary) -> void:
	if DragPayload.is_part(data):
		if not row.doc.writable: problem.emit("This story belongs to another pack: it can be read here, not changed.")
		else: _add_kind(str(data.get("part", "")), spot, _fight_at(spot), str(data.get("action", "")))
		return
	if data.get("mage_kind") == "block":
		var moving: Array[Dictionary] = []
		for key: String in (selection if data.key in selection else [data.key]):
			var entry := _entry(key)
			if not entry.is_empty(): moving.append(entry)
		if not spot.has("line"):
			problem.emit("Add a first block here before moving others in.")
			return
		_perform("Copy blocks" if data.get("copy", false) else "Move blocks", func() -> String: return StoryBlocks.move_many(row, moving, int(spot.line), str(spot.indent), snapshot, data.get("copy", false)))
		return
	var content := DragPayload.resolve(workspace, data)
	if content.is_empty(): return
	var offers := drop_offers(content)
	if offers.is_empty():
		problem.emit("Nothing can be done with " + Wording.title(content) + " inside a story yet. Drop it on a matching chip instead.")
		return
	var menu := PopupMenu.new()
	for index in offers.size(): menu.add_item(str(offers[index].label), index)
	menu.add_separator()
	menu.add_item("Something else with " + Wording.title(content) + "…", 1000)
	menu.id_pressed.connect(func(id: int) -> void:
		if id == 1000:
			_choose_action(spot, false, offers.filter(func(offer: Dictionary) -> bool: return offer.has("entry")))
			return
		var offer: Dictionary = offers[id]
		if offer.has("content"): _insert(spot, str(offer.content), str(offer.label))
		elif offer.get("complete", false):
			var line := BlockCatalog.action_line(offer.entry, chooser._starting(offer.entry, offer.slots))
			_perform(str(offer.label), func() -> String:
				var issue := StoryBlocks.insert(row, spot, "~ " + line, snapshot)
				return issue if not issue.is_empty() else _require(line))
		else:
			_choose_action(spot, false, [offer])
			chooser._show_form(offer.entry, offer.slots, false))
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(_pointer(), Vector2i.ZERO))

## What dropping a piece of library content into a story can mean.
func drop_offers(content: Dictionary) -> Array:
	var id: String = content.def.id
	var name := Wording.title(content)
	var offers: Array = []
	var catalog := func(entry_id: String, slots: Dictionary, complete: bool) -> void:
		var candidate := BlockCatalog.by_id(entry_id)
		offers.append({"entry": candidate, "slots": slots, "complete": complete, "label": BlockCatalog.describe(candidate, chooser._starting(candidate, slots), workspace)})
	match str(content.def.type):
		"item":
			catalog.call("give", {"item": id}, true)
			catalog.call("take", {"item": id}, true)
		"location":
			catalog.call("go", {"place": id}, true)
			catalog.call("discover", {"place": id}, true)
			catalog.call("move", {"place": id}, false)
		"character":
			catalog.call("companion.add", {"who": id}, true)
			catalog.call("move", {"who": id}, false)
			catalog.call("trait.add", {"who": id}, false)
		"form":
			catalog.call("infect", {"form": id}, true)
			catalog.call("transform", {"form": id}, true)
		"creature":
			offers.append({"label": "Fight " + name, "content": "fight " + id + ":\n    won:\n    lost:"})
			catalog.call("infect", {"form": id}, true)
		"condition": catalog.call("condition", {"condition": id}, true)
		"event":
			catalog.call("activate.on", {"event": id}, true)
			catalog.call("resolve.other", {"event": id}, true)
			catalog.call("outcome_of", {"event": id}, false)
		"quest": catalog.call("quest", {"quest": id}, false)
		"feat": catalog.call("feat.add", {"feat": id}, true)
		"door":
			catalog.call("lock.unlock", {"door": id}, true)
			catalog.call("lock.lock", {"door": id}, true)
		"ending":
			catalog.call("trigger_ending", {"ending": id}, true)
			catalog.call("ending", {"ending": id}, true)
		"image": offers.append({"label": "Show the picture " + name, "content": "show " + id})
		"scene", "menu":
			offers.append({"label": "Play " + name + ", then come back", "content": "play " + id})
			offers.append({"label": "Continue with " + name, "content": "-> " + id})
	return offers

# -------------------------------------------------------------------- menus

func _targets(entry: Dictionary) -> Array[Dictionary]:
	var unit := _unit(entry)
	var chosen: Array[Dictionary] = []
	if unit.key in selection:
		for key: String in selection:
			var other := _entry(key)
			if not other.is_empty(): chosen.append(other)
	else: chosen.append(unit)
	return chosen

## What the board asks for the blocks of one of its parts: what their own keys
## and menu do here. "open" changes the first of them that can be changed.
func act_on(keys: Array, what: String) -> void:
	select_blocks(keys)
	if selection.is_empty(): return
	var chosen: Array[Dictionary] = []
	for key: String in selection: chosen.append(_entry(key))
	var first: Dictionary = chosen[0]
	if what in ["open", "remove", "cut", "paste", "duplicate"] and not row.doc.writable:
		problem.emit("This story belongs to another pack: it can be read here, not changed.")
		return
	match what:
		"open":
			for entry: Dictionary in chosen:
				if entry.node.kind == "text":
					_write(entry)
					return
			var branch := _first_branch(first) if first.node.kind == "if" else {}
			if first.node.kind == "effect" and not BlockCatalog.read_line(str(first.node.text)).is_empty(): _edit_action(first, _inside_fight(first))
			elif first.node.kind == "response": _edit_response(first)
			elif not branch.is_empty() and not str(branch.node.get("condition", "")).is_empty(): _edit_condition(branch)
			else: _open_menu(first, null)
		"menu": _open_menu(first, null)
		"copy": _copy(_targets(first))
		"cut": _cut(_targets(first))
		"remove": _remove(_targets(first))
		"paste": _paste(StoryBlocks.after_spot(_unit(chosen[-1])))
		"duplicate":
			var group := _targets(first)
			var last: Dictionary = group[0]
			for other: Dictionary in group:
				if int(other.end_line) > int(last.end_line): last = other
			_perform("Duplicate blocks", func() -> String: return StoryBlocks.move_many(row, group, int(last.end_line), str(_unit(first).indent), snapshot, true))

## A library entry or blocks dropped on a part of the board: they land after the part's last block.
func drop_after(keys: Array, data: Dictionary) -> void:
	drop_on({"after": keys}, data)

## The menu of a block, under `anchor` or, without one, at the pointer.
func _open_menu(entry: Dictionary, anchor: Control) -> void:
	var menu := PopupMenu.new()
	var actions: Array[Callable] = []
	var add := func(label: String, action: Callable, enabled: bool = true) -> void:
		menu.add_item(label, actions.size())
		menu.set_item_disabled(menu.item_count - 1, not enabled)
		actions.append(action)
	var node: Dictionary = entry.node
	var unit := _unit(entry)
	var writable: bool = row.doc.writable
	var in_fight: bool = "fight" in StoryBlocks.contexts(row) or _inside_fight(entry)
	var siblings := _siblings(unit)
	var index := siblings.find(unit)
	var movable: bool = writable and not unit.node.has("inline_field") and unit.node.kind not in ["outcome", "choices"]
	var whole: bool = node.kind != "branch" or is_same(_first_branch(unit), entry)
	match str(node.kind):
		"text": add.call("✎  Write…", func() -> void: _write(entry), writable)
		"effect": add.call("✎  Change every part…", func() -> void: _edit_action(entry, in_fight), writable and not BlockCatalog.read_line(str(node.text)).is_empty())
		"response": add.call("✎  Change the response…", func() -> void: _edit_response(entry), writable)
		"branch":
			if not str(node.get("condition", "")).is_empty(): add.call("✎  Change the condition…", func() -> void: _edit_condition(entry), writable)
			if whole:
				add.call("+  Add “Otherwise, if…”", func() -> void:
					_ask_condition("", "Otherwise, if…", func(condition: String) -> void:
						_perform("Add “Otherwise, if”", func() -> String: return StoryBlocks.add_branch(row, entries, unit, condition, snapshot))), writable)
				add.call("+  Add “Otherwise”", func() -> void: _perform("Add “Otherwise”", func() -> String: return StoryBlocks.add_branch(row, entries, unit, "", snapshot)), writable and unit.node["else"] == null)
				add.call("Remove the condition, keep what is inside", func() -> void: _perform("Remove a condition", func() -> String: return StoryBlocks.unwrap(row, entries, unit, snapshot)), writable and StoryBlocks.children(entries, unit.key).size() == 1)
			else: add.call("Remove this part", func() -> void: _perform("Remove part of a condition", func() -> String: return StoryBlocks.remove_branch(row, entries, entry, snapshot)), writable)
		"fight":
			for outcome: String in OUTCOMES:
				if not node.outcomes.has(outcome): add.call("+  Add “" + str(OUTCOMES[outcome]) + "”", func() -> void: _perform("Add a fight result", func() -> String: return StoryBlocks.add_outcome(row, entries, entry, outcome, snapshot)), writable)
	if whole and node.kind != "outcome":
		menu.add_separator()
		add.call("Add above…", func() -> void: _open_add_menu(anchor, StoryBlocks.before_spot(unit), in_fight), movable)
		add.call("Add below…", func() -> void: _open_add_menu(anchor, StoryBlocks.after_spot(unit), in_fight), movable and unit.node.kind != "goto")
		add.call("Duplicate", func() -> void: _perform("Duplicate blocks", func() -> String:
			var group := _targets(entry)
			var last: Dictionary = group[0]
			for other: Dictionary in group:
				if int(other.end_line) > int(last.end_line): last = other
			return StoryBlocks.move_many(row, group, int(last.end_line), str(unit.indent), snapshot, true)), movable)
		add.call("Move up", func() -> void: _perform("Move a block up", func() -> String: return StoryBlocks.move_many(row, [unit], int(siblings[index - 1].line), str(unit.indent), snapshot)), movable and index > 0)
		add.call("Move down", func() -> void: _perform("Move a block down", func() -> String: return StoryBlocks.move_many(row, [unit], int(siblings[index + 1].end_line), str(unit.indent), snapshot)), movable and index >= 0 and index + 1 < siblings.size())
		if node.kind != "response": add.call("Only if…  (put inside a condition)", func() -> void: _wrap(_targets(entry)), movable)
		if node.kind != "response": add.call("Make it a story of its own…", func() -> void: make_story(_targets(entry)), movable)
		menu.add_separator()
		add.call("Copy", func() -> void: _copy(_targets(entry)))
		add.call("Cut", func() -> void: _cut(_targets(entry)), movable)
		add.call("Paste below", func() -> void: _paste(StoryBlocks.after_spot(unit)), writable and not unit.node.has("inline_field"))
		menu.add_separator()
		add.call("Remove", func() -> void: _remove(_targets(entry)), movable)
	menu.add_separator()
	add.call("Explain", func() -> void: _explain(entry))
	menu.id_pressed.connect(func(id: int) -> void: actions[id].call())
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(anchor.get_screen_position()) + Vector2i(0, int(anchor.size.y)) if anchor != null else Vector2i(DisplayServer.mouse_get_position()), Vector2i.ZERO))

## A choice of a `fight actions:` list itself (not one inside an action's story).
func _is_fight_action(entry: Dictionary) -> bool:
	if str(row.get("script_field", "")) != "fight actions": return false
	# A response's parent is its list of choices; the list of the actions themselves stands at the top.
	var parent := str(entry.get("parent", ""))
	for other: Dictionary in entries:
		if str(other.get("key", "")) == parent: return other.node.kind == "choices" and str(other.get("parent", "")) == ""
	return parent == ""

func _inside_fight(entry: Dictionary) -> bool:
	var current := entry
	while not current.is_empty():
		if current.node.kind in ["fight", "outcome"]: return true
		current = _entry(str(current.parent))
	return false

func _open_add_menu(anchor: Control, spot: Dictionary, in_fight: bool) -> void:
	var menu := PopupMenu.new()
	var kinds: Array[String] = []
	for kind: String in ["text", "action", "check", "response", "", "goto", "play", "picture", "pause", "fight"]:
		if kind.is_empty(): menu.add_separator()
		else:
			menu.add_item(str(ADD_LABELS[kind]), kinds.size())
			kinds.append(kind)
	menu.add_separator()
	menu.add_item("Paste", kinds.size())
	menu.id_pressed.connect(func(id: int) -> void:
		if id == kinds.size(): _paste(spot)
		else: _add_kind(kinds[id], spot, in_fight))
	menu.popup_hide.connect(menu.queue_free)
	add_child(menu)
	menu.popup(Rect2i(Vector2i(anchor.get_screen_position()) + Vector2i(0, int(anchor.size.y)) if anchor != null else Vector2i(DisplayServer.mouse_get_position()), Vector2i.ZERO))

const ADD_LABELS := {
	"text": "💬  Text: speech or narration", "action": "⚡  Action: something happens…", "check": "◇  Only if…: a condition with blocks inside",
	"response": "›  Response: something the player can choose", "goto": "➜  Continue with another story…", "play": "▶  Play a story, then come back…",
	"picture": "🖼  Show a picture…", "pause": "⏸  Pause until the player continues", "fight": "⚔  Fight a creature…",
}

## Adds a part of one kind at a spot, asking for what it needs first. `action`
## names an action of the catalog to start its form with.
func _add_kind(kind: String, spot: Dictionary, in_fight: bool, action: String = "") -> void:
	match kind:
		"text": _write({}, spot)
		"action":
			var candidate := BlockCatalog.by_id(action) if not action.is_empty() else {}
			if candidate.is_empty(): _choose_action(spot, in_fight)
			else:
				_choose_action(spot, in_fight, [{"entry": candidate, "slots": {}}])
				chooser._show_form(candidate, {}, false)
		"check":
			_ask_condition("", "Only if…", func(condition: String) -> void:
				_perform("Add “Only if”", func() -> String:
					var issue := StoryBlocks.insert(row, spot, "if " + condition + ":", snapshot)
					return issue if not issue.is_empty() else workspace.require_condition(Condition.compile(condition))))
		"response":
			if row.def.type == "menu" and not row.has("script_field") and not spot.has("line"): _perform("Add a response", func() -> String: return StoryGraph.add_choice(row))
			else: _insert(spot, "* New response", "Add a response")
		"goto": _pick_story(null, true, func(target: String) -> void: _insert(spot, "-> " + target, "Add a link to a story"))
		"play": _pick_story(null, false, func(target: String) -> void: _insert(spot, "play " + target, "Play a story"))
		"picture":
			var picture := SlotControl.make(workspace, {"name": "image", "kind": "image", "default": "", "hidden": false, "optional": false}, "")
			picture.hide()
			add_child(picture)
			picture.edited.connect(func() -> void:
				_insert(spot, "show " + picture.value(), "Show a picture")
				picture.queue_free())
			picture.picker.open(_pointer())
		"pause": _insert(spot, "---", "Add a pause")
		"fight":
			var creature := SlotControl.make(workspace, {"name": "creature", "kind": "creature", "default": "", "hidden": false, "optional": false}, "")
			creature.hide()
			add_child(creature)
			creature.edited.connect(func() -> void:
				_insert(spot, "fight " + creature.value() + ":\n    won:\n    lost:", "Add a fight")
				creature.queue_free())
			creature.picker.open(_pointer())

## Whether a spot is inside a fight: other actions are offered there.
func _fight_at(spot: Dictionary) -> bool:
	if "fight" in StoryBlocks.contexts(row): return true
	if not spot.has("line"): return false
	for entry: Dictionary in entries:
		if entry.node.kind in ["fight", "outcome"] and int(entry.line) < int(spot.line) and int(spot.line) <= int(entry.end_line) and str(spot.get("indent", "")).length() > str(entry.indent).length(): return true
	return false

## The spot a place on the board stands for (see `StoryCanvas.place_at`), or {} when it is gone.
func _spot_of(where: Dictionary) -> Dictionary:
	if where.has("end"): return StoryBlocks.end_spot(row, entries, {})
	if where.has("start"):
		var top := StoryBlocks.children(entries, "")
		return StoryBlocks.before_spot(_unit(top[0])) if not top.is_empty() and not top[0].node.has("inline_field") else StoryBlocks.end_spot(row, entries, {})
	for name: String in ["inside", "into"]:
		if not where.has(name): continue
		var holder := _entry(str(where[name]))
		if holder.is_empty(): return {}
		var kids := StoryBlocks.children(entries, str(holder.key))
		return StoryBlocks.before_spot(_unit(kids[0])) if name == "into" and not kids.is_empty() else StoryBlocks.end_spot(row, entries, holder)
	var found: Dictionary = {}
	var before: bool = where.has("before")
	for key: String in where.get("before", where.get("after", [])):
		var entry := _entry(key)
		if entry.is_empty(): continue
		if found.is_empty() or (before and int(entry.line) < int(found.line)) or (not before and int(entry.end_line) > int(found.end_line)): found = entry
	if found.is_empty(): return {}
	if before: return StoryBlocks.before_spot(_unit(found))
	# What closes a story (its responses, the story it goes on with) stays last: after it means before it.
	var siblings := StoryBlocks.children(entries, str(_unit(found).parent))
	if not siblings.is_empty() and is_same(siblings[-1], _unit(found)) and found.node.kind in ["choices", "goto"]: return StoryBlocks.end_spot(row, entries, _entry(str(found.parent)))
	# After a response means inside it: blocks do not stand between responses.
	if found.node.kind == "response": return StoryBlocks.end_spot(row, entries, found)
	return StoryBlocks.after_spot(_unit(found))

## Something dropped on a place of the board: a library entry, blocks, or a part from the list of parts.
func drop_on(where: Dictionary, data: Dictionary) -> void:
	var spot := _spot_of(where)
	if spot.is_empty(): return
	_dropped(data, spot)

## A part of the board was dragged onto a line: its blocks are moved to that place.
func move_to(keys: Array, where: Dictionary) -> void:
	if row.is_empty() or not row.doc.writable:
		problem.emit("This story belongs to another pack: it can be read here, not changed.")
		return
	var moving: Array[Dictionary] = []
	for key: String in keys:
		var entry := _entry(key)
		if not entry.is_empty(): moving.append(_unit(entry))
	var spot := _spot_of(where)
	if moving.is_empty() or not spot.has("line"):
		problem.emit("This part cannot be moved there.")
		return
	_perform("Move a part", func() -> String: return StoryBlocks.move_many(row, moving, int(spot.line), str(spot.indent), snapshot))

## A way out of a part was dragged onto the empty board: what should happen there is asked.
func ask_at(where: Dictionary) -> void:
	if row.is_empty() or not row.doc.writable:
		problem.emit("This story belongs to another pack: it can be read here, not changed.")
		return
	var spot := _spot_of(where)
	if not spot.is_empty(): _open_add_menu(null, spot, _fight_at(spot))

## A part chosen in the list of parts (a click, not a drag): it is added after
## the chosen blocks, after the part listed, or at the story's end.
func add_part(part: Dictionary) -> void:
	if row.is_empty() or not row.doc.writable:
		problem.emit("Open a story of your own pack to add to it." if row.is_empty() else "This story belongs to another pack: it can be read here, not changed.")
		return
	var keys: Array = selection.duplicate()
	if keys.is_empty() and not _part.is_empty(): keys = (_part.keys as Array).duplicate()
	var spot := _spot_of({"after": keys} if not keys.is_empty() else {"end": true})
	# A response chosen takes a new response after it, not inside it.
	if str(part.get("part", "")) == "response" and not keys.is_empty() and not _entry(str(keys[-1])).is_empty() and _entry(str(keys[-1])).node.kind == "response": spot = StoryBlocks.after_spot(_entry(str(keys[-1])))
	if spot.is_empty(): spot = StoryBlocks.end_spot(row, entries, {})
	_add_kind(str(part.get("part", "")), spot, _fight_at(spot), str(part.get("action", "")))

func _pick_story(_anchor: Control, with_endings: bool, then: Callable) -> void:
	var picker := _story_picker(with_endings)
	picker.hide()
	add_child(picker)
	picker.picked.connect(func(target: String) -> void:
		then.call(target)
		picker.queue_free())
	picker.open(_pointer())

func _explain(entry: Dictionary) -> void:
	var node: Dictionary = entry.node
	var text := ""
	match str(node.kind):
		"text": text = "Text the player reads: speech or narration. Double-click to write. Square brackets hold words that change, such as a name."
		"effect":
			var read := BlockCatalog.read_line(str(node.text))
			text = (BlockCatalog.sentence(str(node.text), workspace) + "\n\n" + str(read.entry.help)) if not read.is_empty() else "An action the editor cannot show as a sentence yet. It is kept exactly as written and still runs in the game."
		"branch": text = "The blocks inside happen only when the condition holds. “Otherwise” parts are tried in order when it does not."
		"response": text = "Something the player can choose. The blocks inside happen when it is chosen."
		"fight", "outcome": text = "A fight with the creature. Each result of the fight has its own blocks."
		"goto": text = "The story continues somewhere else and does not come back here."
		"play": text = "Another story plays, and then this one continues with the next block."
		"show": text = "Changes the picture shown with the story."
		"page_break": text = "The game waits here until the player continues."
	explain.dialog_text = text + "\n\nIn the content format, line %d:\n%s" % [int(entry.line), row.doc.lines()[int(entry.line) - 1].strip_edges()]
	AuthoringLayout.popup(explain, Vector2i(520, 260))

# ---------------------------------------------------------------- clipboard

func _copy(targets: Array[Dictionary]) -> void:
	var ordered := targets.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.line) < int(b.line))
	var parts: Array[String] = []
	for entry: Dictionary in ordered: parts.append(StoryBlocks.source(row, entry))
	clipboard = "\n".join(parts)
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD): DisplayServer.clipboard_set(clipboard)

func _cut(targets: Array[Dictionary]) -> void:
	_copy(targets)
	_remove(targets)

func _paste(spot: Dictionary) -> void:
	var system := DisplayServer.clipboard_get() if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD) else ""
	var text := (system if not system.strip_edges().is_empty() else clipboard).replace("\r\n", "\n").strip_edges(false, true)
	if text.strip_edges().is_empty():
		problem.emit("Nothing to paste. Copy a block first.")
		return
	var lines := text.split("\n")
	var common := 1000
	for line: String in lines:
		if not line.strip_edges().is_empty(): common = mini(common, StoryGraph._indent(line).length())
	var cleaned: Array[String] = []
	for line: String in lines: cleaned.append(line.substr(mini(common, line.length())))
	_insert(spot, "\n".join(cleaned), "Paste blocks")

func _remove(targets: Array[Dictionary]) -> void:
	_perform("Remove %s" % ("a block" if targets.size() == 1 else "%d blocks" % targets.size()), func() -> String:
		var ordered := targets.duplicate()
		ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.line) > int(b.line))
		for entry: Dictionary in ordered:
			var issue := StoryGraph.remove_block(row, entry, row.doc.text)
			if not issue.is_empty(): return issue
		return "")

# ----------------------------------------------------------------- selection

func _block_input(input: InputEvent, entry: Dictionary) -> void:
	var unit := _unit(entry)
	if input is InputEventMouseButton and input.pressed:
		if input.button_index == MOUSE_BUTTON_RIGHT:
			_open_menu(entry, panels[entry.key])
			return
		if input.button_index != MOUSE_BUTTON_LEFT: return
		if input.double_click and entry.node.kind == "text" and row.doc.writable:
			_write(entry)
			return
		if input.ctrl_pressed or input.meta_pressed:
			if unit.key in selection: selection.erase(unit.key)
			else: selection.append(unit.key)
		elif input.shift_pressed and not selection.is_empty():
			var siblings := _siblings(unit)
			var from := siblings.find(_entry(selection[-1]))
			var to := siblings.find(unit)
			if from >= 0 and to >= 0:
				selection.clear()
				for index in range(mini(from, to), maxi(from, to) + 1): selection.append(siblings[index].key)
		else: selection = [unit.key]
		_show_selection()
		panels[entry.key].grab_focus()
		# In the whole story the block chosen names the part "This part" would list.
		if _part.is_empty() and not selection.is_empty() and _note_part(int(_entry(selection[0]).get("line", 0))): _show_views()
		blocks_chosen.emit(selection.duplicate())
	elif input is InputEventKey and input.pressed and not input.echo:
		var targets := _targets(entry)
		var command: bool = input.ctrl_pressed or input.meta_pressed
		if input.keycode == KEY_DELETE: _remove(targets)
		elif command and input.keycode == KEY_C: _copy(targets)
		elif command and input.keycode == KEY_X: _cut(targets)
		elif command and input.keycode == KEY_V: _paste(StoryBlocks.after_spot(unit))
		elif command and input.keycode == KEY_D: _perform("Duplicate a block", func() -> String: return StoryBlocks.move_many(row, [unit], int(unit.end_line), str(unit.indent), snapshot, true))
		elif command and input.keycode == KEY_ENTER: _write({}, StoryBlocks.after_spot(unit))
		elif input.keycode == KEY_ENTER and entry.node.kind == "text": _write(entry)
		elif input.keycode == KEY_ENTER and entry.node.kind == "effect": _edit_action(entry, _inside_fight(entry))
		elif input.keycode == KEY_MENU or (input.shift_pressed and input.keycode == KEY_F10) or input.keycode == KEY_ENTER: _open_menu(entry, panels[entry.key])
		elif input.keycode in [KEY_LEFT, KEY_RIGHT] and not StoryBlocks.children(entries, entry.key).is_empty():
			if _closed(str(entry.key)) == (input.keycode == KEY_LEFT): return
			folded[entry.key] = input.keycode == KEY_LEFT
			focus_line = int(entry.line)
			refresh()
		elif input.alt_pressed and input.keycode in [KEY_UP, KEY_DOWN]:
			var siblings := _siblings(unit)
			var index := siblings.find(unit)
			var goal := index + (-1 if input.keycode == KEY_UP else 1)
			if index >= 0 and goal >= 0 and goal < siblings.size():
				focus_line = int(siblings[goal].line) if input.keycode == KEY_UP else int(unit.line) + int(siblings[goal].end_line) - int(siblings[goal].line)
				_perform("Move a block", func() -> String: return StoryBlocks.move_many(row, [unit], int(siblings[goal].line) if input.keycode == KEY_UP else int(siblings[goal].end_line), str(unit.indent), snapshot))
		else: return
		accept_event()

func _show_selection() -> void:
	for key: String in panels:
		var panel: PanelContainer = panels[key]
		var entry := _entry(key)
		var chosen: bool = _unit(entry).key in selection
		if chosen: panel.theme_type_variation = "BlockSelected"
		elif panel.theme_type_variation == "BlockSelected": panel.theme_type_variation = "Block"

func _focus_line(line: int) -> void:
	focus_line = -1
	# The part the line belongs to is listed first: what is folded depends on it.
	if _note_part(line):
		if part_only: refresh()
		else: _show_views()
	var opened := false
	for entry: Dictionary in entries:
		# What the view itself starts folded opens for a line inside it, not for its own line.
		if int(entry.line) <= line and line < int(entry.end_line) and _closed(str(entry.key)) and (folded.get(entry.key, false) or line > int(entry.line)):
			folded[entry.key] = false
			opened = true
	if opened: refresh()
	complete()
	var best: Control = null
	for key: String in panels:
		var entry := _entry(key)
		if int(entry.line) <= line and line < maxi(int(entry.end_line), int(entry.line) + 1): best = panels[key]
	if best == null: return
	_reveal.call_deferred(best)

## Where the pointer is, in the coordinates popups are placed in (the same
## as a control's screen position, whether or not windows are embedded).
func _pointer() -> Vector2i:
	return Vector2i(get_screen_position() + get_local_mouse_position())

func _reveal(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_inside_tree() or not block_scroll.is_ancestor_of(control): return
	block_scroll.ensure_control_visible(control)
	if control.focus_mode != Control.FOCUS_NONE and control.is_visible_in_tree(): control.grab_focus()

## Outlines the blocks a part of the board's flow stands for and brings the
## first into view; with no blocks (the story's own card) nothing is outlined
## and the story is shown from its start.
func select_blocks(keys: Array) -> void:
	var line := 0
	for key: String in keys:
		var chosen := _entry(key)
		if not chosen.is_empty() and (line == 0 or int(chosen.line) < line): line = int(chosen.line)
	# The part is listed first: what is folded depends on it.
	if _note_part(line):
		if part_only: refresh()
		else: _show_views()
	var opened := false
	for key: String in keys:
		var entry := _entry(key)
		while not entry.is_empty() and not str(entry.parent).is_empty():
			entry = _entry(str(entry.parent))
			if not entry.is_empty() and _closed(str(entry.key)):
				folded[entry.key] = false
				opened = true
	if opened: refresh()
	complete()
	selection.clear()
	for key: String in keys:
		if not _entry(key).is_empty(): selection.append(key)
	_show_selection()
	if selection.is_empty():
		block_scroll.scroll_vertical = 0
		return
	var first: Control = panels.get(selection[0], null)
	if first != null: _reveal_from.call_deferred(first)

## Scrolls so a block stands at the top of the list, with what follows it in view.
func _reveal_from(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_inside_tree() or not block_scroll.is_ancestor_of(control): return
	block_scroll.scroll_vertical = int(maxf(0.0, control.get_global_rect().position.y - blocks.get_global_rect().position.y - 6.0))

## Opens the block that holds a line of this story's file (from a problem or a search).
func focus_source_line(line: int) -> void:
	_focus_line(line)

func _show_badges() -> void:
	for line: int in badges:
		var label: Label = badges[line]
		if not is_instance_valid(label): continue
		label.text = ""
		for entry: Dictionary in preview.last_entries:
			if entry.kind == "branch" and int(entry.line) == line:
				label.text = "✓ taken" if entry.taken else "✗ skipped"
				label.theme_type_variation = "GoodLabel" if entry.taken else "MutedLabel"
				label.tooltip_text = "For the sample player in the preview. Asked: " + str(entry.reason)

# ------------------------------------------------------------------ writing

## Opens the writing window on a passage (entry) or for a new one at a spot.
func _write(entry: Dictionary, spot: Dictionary = {}, _replace: Control = null) -> void:
	if not row.doc.writable: return
	var original := StoryBlocks.source(row, entry) if not entry.is_empty() else ""
	var taken := snapshot
	var story := row
	writer = writing
	writer_text = writing.input
	writer_done = writing.apply
	writing.open(workspace, {
		"title": ("Write · " if entry.is_empty() else "Change the text · ") + heading.text,
		"text": original,
		"placeholder": "Write what the player reads. An empty line starts a new paragraph.",
		"context": StoryBlocks.contexts(row),
		"event": row.def.id if row.def.type == "event" else "",
		"sample": preview.preset,
		"check": func(value: String) -> String: return "" if value.strip_edges().is_empty() else _prose_only(value),
		"apply": func(value: String) -> String:
			if not entry.is_empty() and value.strip_edges() == original.strip_edges(): return ""
			if story.doc.text != taken: return "This story changed meanwhile. Copy your text, then choose the story again."
			var error := workspace.transaction("Write text", func() -> String:
				var issue := StoryBlocks.set_text(story, entry, value, taken) if not entry.is_empty() else StoryBlocks.insert(story, spot, value.replace("\r\n", "\n").strip_edges(), taken) if _prose_only(value).is_empty() else _prose_only(value)
				if not issue.is_empty(): return issue
				var parsed := FscParser.parse(story.doc.text, story.doc.path)
				return str(parsed.diagnostics[0].message) if not parsed.ok() else "")
			if not error.is_empty(): return error
			writer = null
			refresh()
			changed.emit(story)
			return ""})

static func _prose_only(value: String) -> String:
	if value.strip_edges().is_empty(): return "Write some text first."
	for line: String in value.split("\n"):
		if StoryGraph._is_statement(line.strip_edges()): return "A line here starts like an action or a response. Add those with “Action” or “More” instead."
	return ""

# ---------------------------------------------------------------- responses

func _build_response_dialog() -> void:
	response_dialog = ConfirmationDialog.new()
	response_dialog.title = "Response"
	response_dialog.ok_button_text = "Apply"
	response_dialog.dialog_hide_on_ok = false
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 520
	response_dialog.add_child(body)
	body.add_child(AuthoringLayout.label("What the player can choose", 14, true))
	var label := LineEdit.new()
	label.placeholder_text = "Ask about the camp"
	body.add_child(label)
	body.add_child(AuthoringLayout.label("A short note shown under it (optional)", 14, true))
	var description := LineEdit.new()
	body.add_child(description)
	var condition := AuthoringLayout.label("", 14)
	body.add_child(condition)
	var buttons := HBoxContainer.new()
	body.add_child(buttons)
	var change := Button.new()
	change.text = "Only if…"
	buttons.add_child(change)
	var clear := Button.new()
	clear.text = "Always offer it"
	buttons.add_child(clear)
	var leaves := CheckBox.new()
	leaves.text = "After this response, the conversation ends"
	body.add_child(leaves)
	var always := CheckBox.new()
	always.text = "Show it greyed out when it cannot be chosen"
	body.add_child(always)
	var unfinished := CheckBox.new()
	unfinished.text = "Not yet implemented: show it greyed out, never chosen"
	unfinished.tooltip_text = "For a response that leads to something not written yet. The player sees it with “Not yet implemented” under it."
	body.add_child(unfinished)
	# A fight action's use limits (only for the choices of a `fight actions:` list).
	var limits := VBoxContainer.new()
	body.add_child(limits)
	limits.add_child(AuthoringLayout.label("How often it can be used in a fight", 14, true))
	var limit_row := GridContainer.new()
	limit_row.columns = 2
	limit_row.add_theme_constant_override("h_separation", 10)
	limits.add_child(limit_row)
	var line_label := func(text: String) -> Label:
		var result := AuthoringLayout.label(text, 14)
		result.autowrap_mode = TextServer.AUTOWRAP_OFF  # a short line beside its number
		return result
	limit_row.add_child(line_label.call("Times per fight (0: no limit)"))
	var uses := SpinBox.new()
	uses.min_value = 0
	uses.max_value = 99
	uses.tooltip_text = "0: as often as the player likes. Once used up, it is shown greyed out with “(used)”."
	limit_row.add_child(uses)
	limit_row.add_child(line_label.call("Usable again after this many rounds (0: every round)"))
	var every := SpinBox.new()
	every.min_value = 0
	every.max_value = 99
	every.tooltip_text = "0: every round. 3: used in round 1, it can be used again in round 4; meanwhile it shows “(ready in N)”."
	limit_row.add_child(every)
	var error := AuthoringLayout.label("", 14)
	error.theme_type_variation = "ErrorLabel"
	body.add_child(error)
	response_fields = {"label": label, "description": description, "condition": condition, "leaves": leaves, "always": always, "unfinished": unfinished, "limits": limits, "uses": uses, "every": every, "error": error, "text": "", "entry": {}}
	var show := func() -> void:
		var text: String = response_fields.text
		condition.text = "Offered only if " + _lower(BlockCatalog.condition_sentence(text, workspace)) if not text.is_empty() else "Always offered."
		clear.visible = not text.is_empty()
	response_fields.show = show
	change.pressed.connect(func() -> void:
		_ask_condition(str(response_fields.text), "Offer this response only if…", func(next: String) -> void:
			response_fields.text = next
			show.call()))
	clear.pressed.connect(func() -> void:
		response_fields.text = ""
		show.call())
	response_dialog.confirmed.connect(func() -> void:
		var entry: Dictionary = response_fields.entry
		if label.text.strip_edges().is_empty() or "[" in label.text and "]" not in label.text:
			error.text = "Write what the player can choose."
			return
		var number: Variant = entry.node.get("number")
		var extra: String = " [number %d to %d]" % [number[0], number[1]] if number is Array else ""
		if int(every.value) == 1:
			error.text = "Choose 2 rounds or more to wait, or 0 to allow it every round."
			return
		# Limits are kept as written where they cannot be changed here.
		extra += StoryBlocks.limit_tags(int(uses.value), int(every.value)) if limits.visible else StoryBlocks.limit_tags(int(entry.node.get("uses", 0)), int(entry.node.get("every", 0)))
		var text: String = response_fields.text
		if not _perform("Change a response", func() -> String:
			var issue := StoryBlocks.set_line(row, entry, StoryBlocks.response_line(label.text, description.text, text, leaves.button_pressed, always.button_pressed, extra, unfinished.button_pressed), snapshot)
			return issue if not issue.is_empty() or text.is_empty() else workspace.require_condition(Condition.compile(text))): return
		response_dialog.hide())
	label.text_submitted.connect(func(_text: String) -> void: response_dialog.get_ok_button().pressed.emit())
	add_child(response_dialog)

func _edit_response(entry: Dictionary) -> void:
	var node: Dictionary = entry.node
	response_fields.entry = entry
	response_fields.label.text = str(node.label)
	response_fields.description.text = str(node.get("description", ""))
	response_fields.text = str(node.get("condition", ""))
	response_fields.leaves.button_pressed = node.get("then_leave", false)
	response_fields.always.button_pressed = node.get("always_shown", false)
	response_fields.unfinished.button_pressed = node.get("not_implemented", false)
	response_fields.limits.visible = _is_fight_action(entry)
	response_fields.uses.value = int(node.get("uses", 0))
	response_fields.every.value = int(node.get("every", 0))
	response_fields.error.text = ""
	response_fields.show.call()
	AuthoringLayout.popup(response_dialog, Vector2i(560, 450 if response_fields.limits.visible else 380))
	response_fields.label.grab_focus()
	response_fields.label.select_all()
