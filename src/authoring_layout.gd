class_name AuthoringLayout
extends VBoxContainer
## A section bar, focused page and persistent overview, as on MAGE's New Game screen.

signal section_requested(key: String)

var navigation: HFlowContainer
var page: VBoxContainer
var sheet: VBoxContainer
var page_scroll: ScrollContainer
var sheet_scroll: ScrollContainer
var columns: BoxContainer
var footer: HBoxContainer
var back: Button
var next: Button
var counter: Label
var sections: Array[Dictionary] = []
var active := ""
var numbered := true

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	navigation = HFlowContainer.new()
	add_child(navigation)
	columns = BoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	add_child(columns)
	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_child(page_scroll)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	page_scroll.add_child(page)
	var summary_panel := PanelContainer.new()
	summary_panel.name = "Overview"
	columns.add_child(summary_panel)
	sheet_scroll = ScrollContainer.new()
	sheet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet_scroll.custom_minimum_size.x = 205
	sheet_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	summary_panel.add_child(sheet_scroll)
	sheet = VBoxContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet_scroll.add_child(sheet)
	footer = HBoxContainer.new()
	add_child(footer)
	back = Button.new()
	back.text = "‹ Back"
	back.pressed.connect(_relative.bind(-1))
	footer.add_child(back)
	counter = Label.new()
	counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.theme_type_variation = "MutedLabel"
	footer.add_child(counter)
	next = Button.new()
	next.theme_type_variation = "PrimaryButton"
	next.pressed.connect(_relative.bind(1))
	footer.add_child(next)
	resized.connect(_adapt)

func _adapt() -> void:
	var stacked := size.x < 620
	columns.vertical = stacked
	sheet_scroll.custom_minimum_size = Vector2(0, 125) if stacked else Vector2(205, 0)
	columns.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL if stacked else Control.SIZE_FILL

## Shows a dialog at a chosen size, centred, never larger than the window.
## Wrapping labels first measure far too tall; the size is set again once
## the dialog has its width.
static func popup(dialog: Window, wanted: Vector2i) -> void:
	var host := dialog.get_parent().get_window() if dialog.get_parent() != null else null
	var limit := Vector2i(room(host) * 0.92) if host != null else wanted
	var size := Vector2i(mini(wanted.x, limit.x), mini(wanted.y, limit.y))
	dialog.size = size
	dialog.popup_centered(size)
	for _frame in 2:
		if not dialog.is_inside_tree(): return
		await dialog.get_tree().process_frame
		if not is_instance_valid(dialog) or not dialog.visible: return
		dialog.size = size
		dialog.move_to_center()

## The room a window has for what is shown in it, in the measure its dialogs
## are sized in. At a larger interface size that is less than its pixels.
static func room(window: Window) -> Vector2:
	return window.get_visible_rect().size

static func clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

const WRAP_WIDTH := 420.0

static func label(text: String, size: int = 16, muted: bool = false) -> Label:
	var result := Label.new()
	result.text = text
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Wrapped text without a width is first laid out one letter per line,
	# which is slow for anything long: start it at a likely width.
	result.size.x = WRAP_WIDTH
	result.add_theme_font_size_override("font_size", size)
	if muted: result.theme_type_variation = "MutedLabel"
	return result

static func type_name(type: String) -> String:
	return {"scene": "Story", "menu": "Conversation", "location": "Place", "values": "Saved values"}.get(type, type.capitalize())

## A card to choose: a title, and under it in smaller, quieter words what it is for.
static func choice(title: String, description: String) -> Button:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 64
	button.theme_type_variation = "ChoiceCard"
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 16
	box.offset_right = -16
	box.offset_top = 9
	box.offset_bottom = -9
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var head := label(title, 16)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	if not description.is_empty():
		var words := label(description, 13, true)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(words)
	# The card grows with its words when they wrap.
	box.minimum_size_changed.connect(func() -> void: button.custom_minimum_size.y = maxf(64.0, box.get_combined_minimum_size().y + 20.0))
	return button

func set_sections(values: Array[Dictionary], selected: String) -> void:
	sections = values
	active = selected
	clear(navigation)
	var index := 0
	for entry: Dictionary in sections:
		var button := Button.new()
		button.text = "%d  %s" % [index + 1, entry.title] if numbered else str(entry.title)
		button.toggle_mode = true
		button.button_pressed = entry.key == active
		button.theme_type_variation = "StepButton"
		button.pressed.connect(func() -> void: section_requested.emit(entry.key))
		navigation.add_child(button)
		index += 1
	var at := _index()
	back.disabled = at <= 0
	counter.text = "%d of %d" % [at + 1, sections.size()]
	next.text = "Next: " + str(sections[at + 1].title) + " ›" if at + 1 < sections.size() else "Overview"
	_adapt()

func _index() -> int:
	for index in sections.size():
		if sections[index].key == active: return index
	return 0

func _relative(offset: int) -> void:
	var index := _index() + offset
	if index >= sections.size(): index = 0
	if index >= 0: section_requested.emit(sections[index].key)
