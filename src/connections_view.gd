class_name ConnectionsView
extends VBoxContainer
## How one piece of content is connected: on the left what leads to it or uses
## it, in the middle the content itself with what it is, on the right what it
## uses. Every card says in plain words what the connection is, in every
## loaded pack. With nothing chosen it lists the working pack's loose ends:
## content nothing leads to yet. A card is chosen to look at its connections in
## turn, and opened where the connection is written. Nothing here changes a file.

signal focus_requested(row: Dictionary)
signal open_requested(row: Dictionary, line: int)

## Cards drawn on each side at first; the rest follow on request.
const SHOWN := 40

var workspace: PackWorkspace
var focus: Dictionary = {}
var stale := false
## What was found for the focus: [{row, uses}] each (see ContentLinks).
var leads: Array[Dictionary] = []
var used: Array[Dictionary] = []
var left_cards: Array[Control] = []
var right_cards: Array[Control] = []
var centre_card: Control
var _stage: Control
var _wires: Control
var _left_scroll: ScrollContainer
var _right_scroll: ScrollContainer
var _left_all := false
var _right_all := false

func _exit_tree() -> void:
	ContentLinks.settle()

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	resized.connect(func() -> void:
		if _wires != null: _wires.queue_redraw())

## Shows the connections of `row` ({} for the pack's loose ends). Drawn at once
## when the page is looked at, else when it next is (`draw_if_stale`).
func show_content(next_workspace: PackWorkspace, row: Dictionary, looked_at: bool) -> void:
	workspace = next_workspace
	if not is_same(focus, row) and not _same(focus, row):
		_left_all = false
		_right_all = false
	focus = row
	stale = true
	if looked_at: draw_if_stale()

func draw_if_stale() -> void:
	if not stale or workspace == null: return
	stale = false
	ContentLinks.prepare(workspace)
	var timing := Perf.start()
	_build()
	Perf.stop("connections: drawn", timing)

static func _same(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and a.has("def") and b.has("def") and a.doc.path == b.doc.path and a.def.type == b.def.type and a.def.id == b.def.id and a.def.mode == b.def.mode

func _build() -> void:
	AuthoringLayout.clear(self)
	left_cards.clear()
	right_cards.clear()
	centre_card = null
	_wires = null
	leads.clear()
	used.clear()
	if focus.is_empty() or not focus.has("def") or focus.def.type in ["file"]:
		_build_overview()
		return
	var timing := Perf.start()
	leads = ContentLinks.incoming(workspace, focus)
	Perf.stop("connections: what leads here", timing)
	timing = Perf.start()
	used = ContentLinks.outgoing(workspace, focus)
	Perf.stop("connections: what it uses", timing)
	var note := AuthoringLayout.label("Left: what leads to it or uses it.   Middle: what you chose.   Right: what it uses.   Choose a card to follow the connections; ↗ opens it where the connection is written.", 13, true)
	add_child(note)
	_stage = Control.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	add_child(_stage)
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	columns.add_theme_constant_override("separation", 40)
	_stage.add_child(columns)
	timing = Perf.start()
	_left_scroll = _column(columns, "Leads here or uses it", leads, left_cards, true)
	Perf.stop("connections: left cards", timing)
	var middle := VBoxContainer.new()
	middle.custom_minimum_size.x = 250
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	columns.add_child(middle)
	centre_card = _centre()
	middle.add_child(centre_card)
	timing = Perf.start()
	_right_scroll = _column(columns, "It uses", used, right_cards, false)
	Perf.stop("connections: right cards", timing)
	_wires = Control.new()
	_wires.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_wires.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wires.draw.connect(_draw_wires)
	_stage.add_child(_wires)
	for scroll: ScrollContainer in [_left_scroll, _right_scroll]:
		scroll.get_v_scroll_bar().value_changed.connect(func(_value: float) -> void: _wires.queue_redraw())
	# The cards have their places a frame after they are added.
	_redraw_soon()

func _redraw_soon() -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	if _wires != null and is_instance_valid(_wires): _wires.queue_redraw()
	await get_tree().process_frame
	if _wires != null and is_instance_valid(_wires): _wires.queue_redraw()

## One side: a heading with its count, then the cards under the kinds they are.
func _column(parent: Control, title: String, links: Array[Dictionary], cards: Array[Control], leading: bool) -> ScrollContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)
	var heading := AuthoringLayout.label("%s  ·  %d" % [title, links.size()], 16)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	box.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 5)
	scroll.add_child(list)
	if links.is_empty():
		list.add_child(AuthoringLayout.label(_nothing(leading), 14, true))
		return scroll
	var sorted := links.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var first := Wording.order(a.row.def.type)
		var second := Wording.order(b.row.def.type)
		if first != second: return first < second
		if a.row.def.type != b.row.def.type: return str(a.row.def.type) < str(b.row.def.type)
		if a.row.doc.writable != b.row.doc.writable: return a.row.doc.writable
		return Wording.title(a.row).naturalnocasecmp_to(Wording.title(b.row)) < 0)
	var everything: bool = _left_all if leading else _right_all
	var kind := ""
	var drawn := 0
	for link: Dictionary in sorted:
		if not everything and drawn >= SHOWN: break
		if link.row.def.type != kind:
			kind = link.row.def.type
			var count := sorted.filter(func(other: Dictionary) -> bool: return other.row.def.type == kind).size()
			var group := AuthoringLayout.label("%s  %s  ·  %d" % [Wording.icon(kind), Wording.plural(kind), count], 13, true)
			group.autowrap_mode = TextServer.AUTOWRAP_OFF
			group.add_theme_color_override("font_color", EditorTheme.category_color(kind))
			list.add_child(group)
		var card := _card(link, leading)
		list.add_child(card)
		cards.append(card)
		drawn += 1
	if drawn < sorted.size():
		var more := Button.new()
		more.text = "Show the other %d" % (sorted.size() - drawn)
		more.pressed.connect(func() -> void:
			if leading: _left_all = true
			else: _right_all = true
			stale = true
			draw_if_stale())
		list.add_child(more)
	return scroll

func _nothing(leading: bool) -> String:
	var type: String = focus.def.type
	if not leading: return "It does not use anything else yet."
	if type in ContentLinks.SELF_STARTING or str(type).ends_with("_rules"): return "Nothing needs to lead here: the game starts %s by itself." % ("it" if type not in ["event", "hook"] else "an " + Wording.name(type))
	for key: String in ["lives at", "found in", "found by"]:
		if focus.def.fields.has(key): return "Nothing else mentions it. The player meets it through “%s” on its Details page." % AuthoringCatalog.property(type, key, "text").title
	var how := Wording.reached(type)
	return "Nothing leads here yet, so a player never meets it." + ("\n\n" + how if not how.is_empty() else "")

## A connected piece of content: its name, the pack it is from when that is
## another one, and what the connection is.
func _card(link: Dictionary, leading: bool) -> Control:
	var row: Dictionary = link.row
	var button := Button.new()
	button.theme_type_variation = "ChoiceCard"
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.set_meta("row", row)
	button.set_meta("kind", row.def.type)
	var uses: Array = link.uses
	# The lines that connect are written in the content on the left of each pair.
	var writer: Dictionary = row if leading else focus
	var words: Array[String] = []
	for index in mini(uses.size(), 2): words.append(ContentLinks.describe(workspace, writer, str(uses[index].text)))
	if uses.size() > 2: words.append("… and %d more" % (uses.size() - 2))
	button.tooltip_text = "Look at the connections of “%s”." % Wording.title(row)
	button.pressed.connect(func() -> void: focus_requested.emit(row))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 8)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 1)
	line.add_child(column)
	var title := AuthoringLayout.label("%s  %s" % [Wording.icon(row.def.type), Wording.title(row)], 15)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	column.add_child(title)
	var relation := AuthoringLayout.label("\n".join(words) + ("" if row.doc.writable else "\nfrom the pack “%s”" % str(row.get("pack", ""))), 12, true)
	relation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relation.max_lines_visible = 6
	relation.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(relation)
	var open := Button.new()
	open.text = "↗"
	open.theme_type_variation = "Ghost"
	open.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	open.tooltip_text = "Open “%s” where this is written." % Wording.title(writer)
	open.pressed.connect(func() -> void: open_requested.emit(writer, int(uses[0].line)))
	line.add_child(open)
	# The card is as tall as what it holds: a button does not grow with its children by itself.
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right"]: margin.add_theme_constant_override(side, 12)
	for side: String in ["margin_top", "margin_bottom"]: margin.add_theme_constant_override(side, 8)
	margin.add_child(line)
	button.add_child(margin)
	button.custom_minimum_size.y = 46 + 16 * (words.size() + (0 if row.doc.writable else 1))
	# Wrapped lines make the text taller once the card has its width: follow it.
	var fit := func() -> void:
		var tall := margin.get_combined_minimum_size().y
		if absf(button.custom_minimum_size.y - tall) > 0.5: button.custom_minimum_size.y = tall
	margin.minimum_size_changed.connect(fit)
	relation.resized.connect(fit)
	return button

## The chosen content: what it is called, what such a thing is, and where to go from here.
func _centre() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", EditorTheme.box("raised", "accent", 14, 8))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var type: String = focus.def.type
	var symbol := AuthoringLayout.label(Wording.icon(type), 30)
	symbol.autowrap_mode = TextServer.AUTOWRAP_OFF
	symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	symbol.add_theme_color_override("font_color", EditorTheme.category_color(type))
	box.add_child(symbol)
	var title := AuthoringLayout.label(Wording.title(focus), 19)
	title.custom_minimum_size.x = 220
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var kind := AuthoringLayout.label(Wording.name(type).capitalize() + ("  ·  in your pack" if focus.doc.writable else "  ·  from the pack “%s”" % str(focus.get("pack", ""))), 13, true)
	kind.custom_minimum_size.x = 220
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kind)
	var about := Wording.about(type)
	if not about.is_empty():
		var explained := AuthoringLayout.label(about, 13, true)
		explained.custom_minimum_size.x = 220
		box.add_child(explained)
	var open := Button.new()
	open.text = "Open it"
	open.theme_type_variation = "PrimaryButton"
	open.tooltip_text = "Go to “%s” to change it." % Wording.title(focus)
	open.pressed.connect(func() -> void: open_requested.emit(focus, 0))
	box.add_child(open)
	var overview := Button.new()
	overview.text = "Loose ends in your pack"
	overview.theme_type_variation = "Ghost"
	overview.tooltip_text = "What nothing leads to yet in your pack."
	overview.pressed.connect(func() -> void: focus_requested.emit({}))
	box.add_child(overview)
	return panel

## Lines from each card on the left to the chosen content, and from it to each on the right.
func _draw_wires() -> void:
	if centre_card == null or not is_instance_valid(centre_card): return
	var origin := _wires.get_global_rect().position
	var middle := centre_card.get_global_rect()
	for side: Array in [[left_cards, _left_scroll, true], [right_cards, _right_scroll, false]]:
		var view: Rect2 = (side[1] as ScrollContainer).get_global_rect()
		for card: Control in side[0]:
			if not is_instance_valid(card): continue
			var rect := card.get_global_rect()
			var y := rect.position.y + rect.size.y / 2.0
			if y < view.position.y or y > view.end.y: continue
			var from := Vector2(rect.end.x, y) if side[2] else Vector2(middle.end.x, middle.position.y + middle.size.y / 2.0)
			var to := Vector2(middle.position.x, middle.position.y + middle.size.y / 2.0) if side[2] else Vector2(rect.position.x, y)
			_wire(from - origin, to - origin, EditorTheme.category_color(str(card.get_meta("kind"))))

func _wire(from: Vector2, to: Vector2, color: Color) -> void:
	var bend := maxf(18.0, (to.x - from.x) * 0.5)
	var points := PackedVector2Array()
	for step in 17:
		var t := step / 16.0
		points.append(from.bezier_interpolate(from + Vector2(bend, 0), to - Vector2(bend, 0), to, t))
	color.a = 0.75
	_wires.draw_polyline(points, color, 1.6, true)
	# An arrowhead where the line arrives: the way the connection leads.
	_wires.draw_colored_polygon(PackedVector2Array([to, to + Vector2(-8, -4), to + Vector2(-8, 4)]), color)

## With nothing chosen: what this page is for, and the pack's loose ends.
func _build_overview() -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	body.add_child(AuthoringLayout.label("How your content is connected", 19))
	body.add_child(AuthoringLayout.label("A game is made of pieces that point at each other: a story gives an item, a response needs a feat, an event starts a fight with a creature. Choose anything in the library on the left to see what leads to it and what it uses, in your pack and in the packs it builds on.", 14, true))
	if workspace.target.is_empty(): return
	var timing := Perf.start()
	var loose := ContentLinks.loose_ends(workspace)
	Perf.stop("connections: loose ends found", timing)
	body.add_child(AuthoringLayout.label("Loose ends in your pack  ·  %d" % loose.size(), 17))
	if loose.is_empty():
		body.add_child(AuthoringLayout.label("None: everything in your pack that needs something to lead to it has that." if workspace.rows.any(func(row: Dictionary) -> bool: return row.doc.writable and row.def.type != "pack") else "Your pack is empty so far.", 14, true))
		return
	body.add_child(AuthoringLayout.label("Nothing in your pack leads to these yet, so a player never meets them. That is how everything starts out; choose one to see how to connect it.", 14, true))
	var kind := ""
	var sorted := loose.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if Wording.order(a.def.type) != Wording.order(b.def.type): return Wording.order(a.def.type) < Wording.order(b.def.type)
		if a.def.type != b.def.type: return str(a.def.type) < str(b.def.type)
		return Wording.title(a).naturalnocasecmp_to(Wording.title(b)) < 0)
	var drawn := 0
	for row: Dictionary in sorted:
		if drawn >= 150:
			body.add_child(AuthoringLayout.label("… and %d more." % (sorted.size() - drawn), 13, true))
			break
		if row.def.type != kind:
			kind = row.def.type
			var group := AuthoringLayout.label("%s  %s" % [Wording.icon(kind), Wording.plural(kind)], 14)
			group.add_theme_color_override("font_color", EditorTheme.category_color(kind))
			body.add_child(group)
			var how := Wording.reached(kind)
			if not how.is_empty(): body.add_child(AuthoringLayout.label(how, 12, true))
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.theme_type_variation = "Ghost"
		button.text = "%s  %s" % [Wording.icon(kind), Wording.title(row)]
		button.tooltip_text = "Look at the connections of “%s”." % Wording.title(row)
		button.set_meta("row", row)
		button.pressed.connect(func() -> void: focus_requested.emit(row))
		body.add_child(button)
		drawn += 1
