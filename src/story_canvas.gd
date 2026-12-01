class_name StoryCanvas
extends VBoxContainer
## A conversation canvas that edits individual source passages and responses.

signal changed(row: Dictionary)
signal problem(message: String)
signal details_requested(row: Dictionary)
signal new_story_requested
signal next_story_requested(row: Dictionary, option: Dictionary)
## A part of the flow was chosen: the side editor outlines the blocks it stands
## for (`keys`, none for the story's own card) and shows the first, on `line`.
signal block_requested(line: int, keys: Array)

var workspace: PackWorkspace
var graph: GraphEdit
var graph_rows: Dictionary = {}
var graph_options: Dictionary = {}
var graph_play_links: Dictionary = {}
var graph_continuations: Dictionary = {}
var positions: Dictionary = {}
var layout_target := ""
var focused_script: Dictionary = {}
var focused_definition: Dictionary = {}
var focused_id := ""
var show_everything := false
var focus_only := false
## Cards with their own writing controls, as before the side editor. Off: summary cards.
var detailed_cards := false
signal context_changed(row: Dictionary)
var shown_context := ""
var scope_button: Button
var context_label: Label
var context_row: Dictionary = {}
var picker_image: TextureRect
var picker: ConfirmationDialog
var picker_search: LineEdit
var picker_layout: AuthoringLayout
var picker_category := "All"
var picker_categories: Array[Dictionary] = []
var picker_preview: Label
var picker_error: Label
var picker_amount: SpinBox
var picker_amount_label: Label
var picker_new_story: Button
var picker_list: ItemList
var picker_entries: Array[Dictionary] = []
var picker_row: Dictionary = {}
var picker_option: Dictionary = {}
var picker_mode := ""
var picker_original := ""
var picker_action: Dictionary = {}
var picker_branch: Dictionary = {}
var picker_passage: Dictionary = {}
var remove_kind := "response"
var remove_action: Dictionary = {}
var remove_dialog: ConfirmationDialog
var remove_row: Dictionary = {}
var remove_option: Dictionary = {}
var writing_window: WritingWindow
var writing_text: TextEdit
var writing_count: Label
var writing_error: Label
var writing_row: Dictionary = {}
var writing_passage: Dictionary = {}
var writing_original := ""
var writing_new_field := ""
var writing_discard: ConfirmationDialog
## The story in focus, drawn as a flow beside its own card (see StoryFlow).
var flow: StoryFlow
## The flow's nodes on the board, by name.
var flow_names: Dictionary = {}
## The card of the story in focus: what starts it, and where its flow begins.
var focus_card := StringName()
var _flow_drawn := false
## Which row of a node of the flow each of its ways out is, by the node's name.
var flow_ports: Dictionary = {}
## The lines around the story in focus, as the board is asked to draw them: [node it leaves, way out, node it enters, leaves at its dot].
var wires: Array = []
## The flow of the story in focus as it was read last, and what it was read from.
var _model: StoryFlow
var _model_mark := ""
## Whether a story leads to another, by what it holds and the other's ID.
var _leads: Dictionary = {}
var _start_slot := 0
## Whether the nodes on the board have been laid out since they were made. Until
## then nothing asks a node where its dots are: a node asked too early keeps
## answering that it has none.
var _laid_out := false
var help_label: Label
## Bubbles that float along the lines the way they lead (arrowheads with Reduce motion).
var bubbles: FlowBubbles
const FLOW_ORIGIN := Vector2(16, 16)
## A node of the flow is never drawn smaller than this share of its size: its words stay readable.
const SMALLEST := 0.85
## How round a line's turn is, and how far before a column the lines to it and from it turn.
const TURN := 8.0
## The lines to the right turn in lanes of their own before the next column, the
## upper way out nearest to it, so they neither cover nor cross each other.
const SIDE_LANE := 8.0
const LANE_STEP := 7.0
const LANES := 5
## A line around what stands under its node turns down before the node's own column.
const DOWN_LANE := 4.0
const FLOW_TINTS := {"start": "event", "run": "scene", "if": "values", "choices": "item", "fight": "creature", "end": "quest", "stop": "quest", "more": "pack"}

func _ready() -> void:
	var toolbar := HFlowContainer.new()
	add_child(toolbar)
	context_label = Label.new()
	context_label.text = "Choose a story to start writing."
	context_label.theme_type_variation = "MutedLabel"
	context_label.add_theme_font_size_override("font_size", 13)
	context_label.clip_text = true
	context_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	context_label.custom_minimum_size.x = 150
	context_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	context_label.mouse_filter = Control.MOUSE_FILTER_PASS
	toolbar.add_child(context_label)
	var create := Button.new()
	create.text = "+ Story"
	create.tooltip_text = "Write a new story. It gets a card of its own, which other stories can lead to."
	create.pressed.connect(func() -> void: new_story_requested.emit())
	toolbar.add_child(create)
	scope_button = Button.new()
	scope_button.text = "All stories"
	scope_button.tooltip_text = "Every story as a card, without the flow of one of them."
	scope_button.pressed.connect(func() -> void:
		show_everything = not show_everything
		scope_button.text = "One story" if show_everything else "All stories"
		refresh())
	toolbar.add_child(scope_button)
	var arrange := Button.new()
	arrange.text = "Tidy up"
	arrange.tooltip_text = "Put everything back in its place: the story from the top down, the stories around it beside it."
	arrange.pressed.connect(tidy)
	toolbar.add_child(arrange)
	var focused := CheckButton.new()
	focused.text = "Focus only"
	focused.tooltip_text = "Only this story, without the cards of the stories around it."
	focused.toggled.connect(func(enabled: bool) -> void:
		focus_only = enabled
		scope_button.disabled = enabled
		refresh())
	toolbar.add_child(focused)
	help_label = Label.new()
	help_label.text = "Read it from the top down. A check's answers and the player's responses lead to the right. Click a part to find its blocks; click another story's card to open it."
	help_label.tooltip_text = help_label.text + "\nOrange dots are ways you can lead elsewhere: drag one to another story's card. Right-click a line to remove its link. Blue lines follow from the blocks themselves."
	help_label.mouse_filter = Control.MOUSE_FILTER_PASS
	help_label.theme_type_variation = "MutedLabel"
	help_label.add_theme_font_size_override("font_size", 12)
	help_label.clip_text = true
	help_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(help_label)
	graph = DropSurface.new()
	graph.workspace = workspace
	graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph.get_menu_hbox().hide()
	graph.minimap_enabled = false
	graph.minimap_size = Vector2(170, 110)
	graph.right_disconnects = true
	graph.line_maker = line_between
	graph.visibility_changed.connect(_looked_at)
	graph.connection_request.connect(_connect_response)
	graph.disconnection_request.connect(_disconnect_response)
	graph.node_selected.connect(_node_selected)
	add_child(graph)
	bubbles = FlowBubbles.new()
	bubbles.graph = graph
	bubbles.still = bool(EditorPrefs.read("appearance", "reduce_motion", false))
	graph.add_child(bubbles)
	_build_picker()
	_build_long_writer()
	remove_dialog = ConfirmationDialog.new()
	remove_dialog.title = "Remove response"
	remove_dialog.dialog_text = "Remove this response and its story actions? Comments and attribution will be kept."
	remove_dialog.ok_button_text = "Remove response"
	remove_dialog.confirmed.connect(_remove_response)
	add_child(remove_dialog)

func configure(value: PackWorkspace) -> void:
	workspace = value

## Arranges the board again: the story in focus from the top down, or, with
## every story shown, the cards left to right as the stories lead to each other.
func tidy() -> void:
	if _flow_drawn:
		_place_focus()
		_show_context()
		return
	var incoming: Dictionary = {}
	var outgoing: Dictionary = {}
	for name: StringName in graph_rows:
		incoming[name] = 0
		outgoing[name] = []
	for link: Dictionary in graph.get_connection_list():
		if link.from_node == link.to_node or not outgoing.has(link.from_node) or not incoming.has(link.to_node): continue
		outgoing[link.from_node].append(link.to_node)
		incoming[link.to_node] += 1
	var depth: Dictionary = {}
	var queue: Array = []
	for name: StringName in graph_rows:
		if incoming[name] == 0:
			depth[name] = 0
			queue.append(name)
	if queue.is_empty() and not graph_rows.is_empty():
		depth[graph_rows.keys()[0]] = 0
		queue.append(graph_rows.keys()[0])
	while not queue.is_empty():
		var name: StringName = queue.pop_front()
		for next: StringName in outgoing[name]:
			if depth.has(next): continue
			depth[next] = int(depth[name]) + 1
			queue.append(next)
	var heights: Dictionary = {}
	for name: StringName in graph_rows:
		var column: int = depth.get(name, 0)
		var card := graph.get_node(NodePath(name)) as GraphNode
		var top: float = heights.get(column, 40.0)
		card.position_offset = Vector2(40 + column * 360, top)
		heights[column] = top + maxf(120.0, card.get_combined_minimum_size().y) + 36.0
		positions[_row_key(graph_rows[name])] = card.position_offset
	_save_layout()

## At most this many cards are drawn: a board of every story of sixty packs helps nobody.
const MAX_CARDS := 150
var card_marks: Dictionary = {}
var card_keys: Array[String] = []
var destinations: Dictionary = {}

## What a card shows, as text: a card is drawn again only when this changes.
func _card_mark(row: Dictionary) -> String:
	var d: FscParser.Definition = row.def
	var mark: String = str(row.sort) + "|" + str(row.get("script_field", "")) + "|" + str(str(row.doc.block(d)).hash()) + "|" + str(detailed_cards) + "|" + str(EditorTheme.light)
	if row.doc.writable and d.type in ["scene", "menu"]: mark += "|" + str(workspace.is_used(d.id))
	return mark

func refresh() -> void:
	if workspace == null or graph == null:
		return
	var timing := Perf.start()
	context_row = _fresh_row(focused_script) if not focused_script.is_empty() else (_fresh_row(focused_definition) if not focused_definition.is_empty() else {})
	var which := "All loaded stories" if show_everything and not focus_only else ("Choose a story to start writing." if context_row.is_empty() else "%s › %s › %s" % [context_row.pack, EventTriggers.title_for(workspace, context_row.def.type, context_row.def.id), str(context_row.get("script_field", "Story")).capitalize()])
	context_label.text = which
	var visible_rows: Array = []
	if focus_only and not context_row.is_empty():
		visible_rows = [context_row]
	elif not show_everything and not focused_id.is_empty():
		# The story in focus, the content's own stories, and the stories it is
		# linked with: found through the workspace's indexes, however many
		# packs are loaded. Those without a line to it are left out further down.
		var relevant := {focused_id: true}
		for candidate: Dictionary in workspace.rows_under(focused_id.get_slice(".", 0)): relevant[candidate.def.id] = true
		var frontier: Array = relevant.keys()
		for _step in 1:
			var next: Array = []
			for id: String in frontier:
				for link: Dictionary in workspace.links_touching(id):
					for other: String in [str(link.from.def.id), str(link.target)]:
						if not relevant.has(other):
							relevant[other] = true
							next.append(other)
			frontier = next
		var seen: Dictionary = {}
		for id: String in relevant:
			for candidate: Dictionary in workspace.rows_with_id(id):
				if not seen.has(candidate.sort):
					seen[candidate.sort] = true
					visible_rows.append(candidate)
		visible_rows.sort_custom(PackWorkspace._row_order)
		if not focused_script.is_empty():
			var focused := _fresh_row(focused_script)
			if not focused.is_empty(): visible_rows.push_front(focused)
	elif show_everything:
		visible_rows = workspace.rows.duplicate()
		if not focused_script.is_empty():
			var focused := _fresh_row(focused_script)
			if not focused.is_empty(): visible_rows.push_front(focused)
	else:
		# Nothing is in focus: the stories of the working pack, not those of every pack loaded beside it.
		for path: String in workspace._own_rows: visible_rows.append_array(workspace._own_rows[path].rows)
		visible_rows.sort_custom(PackWorkspace._row_order)
	if focus_only or show_everything or context_row.is_empty(): context_label.text += " · " + ("This interaction only" if focus_only else ("All packs" if show_everything else "The stories of your pack"))
	var shown: Array = []
	for row: Dictionary in visible_rows:
		if row.def.type in ["scene", "menu", "event", "character"] or row.has("script_field"): shown.append(row)
	Perf.stop("board: which stories", timing)
	timing = Perf.start()
	# The story in focus comes first, as a flow. Beside it stand only the stories
	# with a line to it: the ones it leads to, and the ones that lead to it.
	var with_flow: bool = not show_everything and not context_row.is_empty()
	if with_flow:
		var focus_key := _row_key(context_row)
		var mark := focus_key + _card_mark(context_row)
		if _model == null or mark != _model_mark:
			_model = StoryFlow.build(context_row, workspace)
			_model_mark = mark
		var targets := _model.targets()
		var is_story: bool = context_row.def.type in ["scene", "menu"] and not context_row.has("script_field")
		var first: Array = []
		var next: Dictionary = {}
		var before: Array = []
		var focus_story := _story_key(context_row)
		for row: Dictionary in shown:
			var id := str(row.def.id)
			if _row_key(row) == focus_key:
				if first.is_empty(): first.append(row)
			# The same story under its content's own name (an event and its "play") is not drawn twice.
			elif _story_key(row) == focus_story: continue
			elif row.def.type in ["scene", "menu"] and not row.has("script_field") and id in targets:
				# A story written in one pack and added to in others has one card: the one it is written in.
				if not next.has(id) or row.def.mode == "define": next[id] = row
			elif is_story and _leads_to(row, str(context_row.def.id)): before.append(row)
		if first.is_empty(): first.append(context_row)
		shown = first + next.values() + before
	var more := maxi(0, shown.size() - MAX_CARDS)
	if more > 0: shown = shown.slice(0, MAX_CARDS)
	var keys: Array[String] = []
	for row: Dictionary in shown: keys.append(_row_key(row))
	if keys == card_keys and graph_rows.size() == shown.size() and with_flow == _flow_drawn:
		# The same cards as before: only those whose content changed are drawn again.
		var redraw_flow := false
		for index in shown.size():
			var name := StringName("story_" + str(index))
			var row: Dictionary = shown[index]
			var mark := _card_mark(row)
			graph_rows[name] = row
			if card_marks.get(name, "") == mark: continue
			var card := graph.get_node(NodePath(name)) as GraphNode
			card.clear_all_slots()
			for child: Node in card.get_children():
				card.remove_child(child)
				child.queue_free()
			_fill_card(card, row, index)
			card_marks[name] = mark
			card.reset_size.call_deferred()
			if name == focus_card: redraw_flow = true
		if redraw_flow:
			_build_flow()
			_settle_cards.call_deferred()
	else:
		graph.clear_connections()
		for child: Node in graph.get_children():
			if child is GraphNode:
				graph.remove_child(child)
				child.queue_free()
		graph_rows.clear()
		graph_options.clear()
		graph_play_links.clear()
		graph_continuations.clear()
		card_marks.clear()
		destinations.clear()
		flow_names.clear()
		flow_ports.clear()
		wires.clear()
		_laid_out = false
		flow = null
		focus_card = StringName()
		_flow_drawn = with_flow
		card_keys = keys
		var y_offsets := [60.0, 60.0, 60.0]
		for index in shown.size():
			var row: Dictionary = shown[index]
			var card := GraphNode.new()
			card.name = "story_" + str(index)
			card.custom_minimum_size.x = 300.0 if detailed_cards else (StoryFlow.WIDTH if with_flow else 270.0)
			var column := index % 3
			card.position_offset = positions.get(keys[index], Vector2(45 + column * 380, y_offsets[column]))
			card.dragged.connect(_moved.bind(keys[index]))
			graph.add_child(card)
			graph_rows[card.name] = row
			_fill_card(card, row, index)
			card_marks[card.name] = _card_mark(row)
			y_offsets[column] += maxf(250.0, card.get_combined_minimum_size().y + 100.0)
		if with_flow: _build_flow()
		_settle_cards.call_deferred()
	Perf.stop("board: cards and flow", timing)
	timing = Perf.start()
	var context_key := _row_key(context_row) if not context_row.is_empty() else ""
	if context_key != shown_context:
		shown_context = context_key
		if not context_row.is_empty(): context_changed.emit(context_row)
		_show_context.call_deferred()
	Perf.stop("board: the story's blocks", timing)
	timing = Perf.start()
	# Placed first: the board reads a node's dots as soon as a node with a line is moved.
	if with_flow: _place_focus()
	_connect_cards()
	var around := graph_rows.size() - (1 if with_flow else 0)
	# What there is to see comes first: the line is cut where the buttons begin.
	if with_flow: context_label.text = ("No other story leads here or follows" if around == 0 else "%d stor%s around it" % [around, "y" if around == 1 else "ies"]) + (" · this interaction only" if focus_only else "") + " · " + which
	else: context_label.text += " · %d cards" % graph_rows.size()
	if more > 0: context_label.text += " (%d more not drawn: choose a story to see its neighbours)" % more
	if with_flow and flow != null and flow.folded > 0: context_label.text += " · a long story: %d blocks further in are only in the side editor" % flow.folded
	context_label.tooltip_text = context_label.text
	help_label.visible = with_flow
	Perf.stop("board: lines", timing)

## Puts a card's content in: its title, summary and the dots its links start from.
func _fill_card(card: GraphNode, row: Dictionary, index: int) -> void:
	var d: FscParser.Definition = row.def
	card.title = d.id + (" · " + str(row.script_field).capitalize() if row.has("script_field") else "") + (" · " + d.mode if d.mode != "define" else "")
	if d.type in ["scene", "menu"] and not row.has("script_field") and (not destinations.has(d.id) or d.mode == "define"):
		destinations[d.id] = card.name
	if _flow_drawn and index == 0 and not detailed_cards:
		# The story in focus: its card says what starts it, and its flow follows.
		focus_card = card.name
		_build_start(card, row)
		graph_options[card.name] = []
		graph_continuations[card.name] = false
		graph_play_links[card.name] = []
		return
	_build_card(card, row)
	graph_options[card.name] = StoryGraph.choices(row)

## The colour of a kind of node, on its title bar.
func _tint(card: GraphNode, kind: String) -> void:
	var colour := EditorTheme.category_color(FLOW_TINTS.get(kind, "pack"))
	for state: String in ["titlebar", "titlebar_selected"]:
		var bar := EditorTheme.box("raised", "accent" if state == "titlebar_selected" else "", 10)
		if state == "titlebar_selected": bar.set_border_width_all(2)
		bar.bg_color = EditorTheme.color("raised").lerp(colour, 0.3 if not EditorTheme.light else 0.22)
		card.add_theme_stylebox_override(state, bar)

## One line of a flow node: what the player reads and what leads on get two
## rows of words, the rest one, cut where the node ends.
func _flow_line(text: String, tip: String, muted: bool = false, prose: bool = false, wraps: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.custom_minimum_size = Vector2(StoryFlow.WIDTH - 34.0, 23.0)
	label.add_theme_font_size_override("font_size", 13)
	if prose or wraps:
		# A width first, or it is laid out a letter per line.
		label.size.x = StoryFlow.WIDTH - 34.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 2
	else: label.clip_text = true
	label.tooltip_text = tip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	if muted: label.theme_type_variation = "MutedLabel"
	elif prose: label.theme_type_variation = "StoryLabel"
	return label

## The card of the story in focus: what it is, what starts it, and the dot its flow leaves from.
func _build_start(card: GraphNode, row: Dictionary) -> void:
	var d: FscParser.Definition = row.def
	card.title = "⚡ " + Wording.title(row) + (" · " + StoryEditor.story_name(row) if row.has("script_field") else "")
	card.tooltip_text = "What starts this story. Its text, checks and responses follow underneath."
	card.custom_minimum_size.x = StoryFlow.WIDTH
	_fit_title(card)
	_tint(card, "start")
	var top := HBoxContainer.new()
	card.add_child(top)
	var info := Label.new()
	info.text = Wording.icon(d.type) + " " + Wording.name(d.type).capitalize() + ("" if row.doc.writable else " · read-only")
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", EditorTheme.category_color(d.type))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.clip_text = true
	top.add_child(info)
	var open_details := Button.new()
	open_details.text = "Details"
	open_details.theme_type_variation = "Ghost"
	open_details.tooltip_text = "Open everything about this content, also when and where it starts."
	open_details.pressed.connect(func() -> void: details_requested.emit(row))
	top.add_child(open_details)
	card.set_slot(0, d.type in ["scene", "menu"] and not row.has("script_field"), 0, EditorTheme.wire("in"), false, 0, Color.WHITE)
	card.add_child(_flow_line("STARTS", "", true))
	for sentence: String in StoryFlow.starts(row, workspace): card.add_child(_flow_line(sentence, sentence, false, false, true))
	_start_slot = card.get_child_count()
	card.add_child(_flow_line("▼ Then", "The story begins: follow the line.", true))
	# The story goes on underneath: its line leaves the card's lower edge, without a dot at the side.
	card.set_slot(_start_slot, false, 0, Color.WHITE, true, 0, EditorTheme.wire("flow"), null, _blank())

## Draws the flow of the story in focus: one node for each part of it.
func _build_flow() -> void:
	for child: Node in graph.get_children():
		if child is GraphNode and flow_names.has(child.name):
			graph.remove_child(child)
			child.queue_free()
	flow_names.clear()
	flow_ports.clear()
	flow = null
	# Lines to the nodes that went must not be read against the ones that come: they are drawn again after this.
	graph.clear_connections()
	wires.clear()
	_laid_out = false
	if focus_card.is_empty() or not graph_rows.has(focus_card): return
	flow = _model if _model != null else StoryFlow.build(graph_rows[focus_card], workspace)
	# A dot is drawn where a line leaves or enters a node at its side. A line that
	# runs on downwards has none: it leaves the node's lower edge and enters the next from above.
	var leaves: Dictionary = {}
	var enters: Dictionary = {}
	for link: Dictionary in flow.links:
		if link.from != "start" and _at_dot(link):
			leaves[str(link.from) + ":" + str(link.port)] = true
			if link.has("to"): enters[link.to] = true
	for item: Dictionary in flow.nodes:
		var card := GraphNode.new()
		card.name = str(item.name)
		card.title = str(item.icon) + " " + str(item.title)
		card.custom_minimum_size.x = StoryFlow.WIDTH
		card.tooltip_text = "Click to find this in the blocks on the right."
		_fit_title(card)
		_tint(card, str(item.kind))
		var rows: Array = item.rows
		var ports: Array = []
		for index in rows.size():
			var line: Dictionary = rows[index]
			var way: String = line.get("port", {}).get("kind", "")
			card.add_child(_flow_line(str(line.text), str(line.get("tip", "")), line.get("muted", false), line.get("prose", false), not way.is_empty() and not line.get("muted", false)))
			var shown: bool = way in ["response", "continuation", "play"] or leaves.has(str(item.name) + ":" + str(ports.size()))
			card.set_slot(index, index == 0, 0, EditorTheme.wire("flow"), not way.is_empty(), 0, EditorTheme.wire("link") if way in ["response", "continuation", "play"] else EditorTheme.wire("flow"), null if enters.has(item.name) else _blank(), null if shown else _blank())
			if not way.is_empty(): ports.append(index)
		graph.add_child(card)
		flow_names[card.name] = item
		flow_ports[card.name] = ports

## Whether a line of the flow leaves its node at the dot of its way out, at the
## side: one to a node further right, one that can be dragged elsewhere, and
## one to another story's card. Any other runs on downwards.
func _at_dot(link: Dictionary) -> bool:
	if link.from == "start": return false
	return link.has("story") or flow.port(str(link.from), int(link.port)).get("kind", "next") != "next" or int(flow.node(str(link.to)).column) > int(flow.node(str(link.from)).column)

static var _no_dot: ImageTexture

## A picture of nothing: a way out with it has no dot.
static func _blank() -> ImageTexture:
	if _no_dot == null: _no_dot = ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RGBA8))
	return _no_dot

## A long title is cut where the card ends: beside a story every card is as wide as its column.
func _fit_title(card: GraphNode) -> void:
	for child: Node in card.get_titlebar_hbox().get_children():
		if not (child is Label): continue
		(child as Label).clip_text = true
		(child as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		(child as Label).tooltip_text = card.title
		(child as Label).mouse_filter = Control.MOUSE_FILTER_PASS

## How tall a card is drawn.
func _height(card: GraphNode) -> float:
	return maxf(card.size.y, card.get_combined_minimum_size().y)

## Where a card stands and how large it is, in the board's own measure.
func _rect(card: GraphNode) -> Rect2:
	return Rect2(card.position_offset, Vector2(maxf(card.size.x, card.custom_minimum_size.x), _height(card)))

## Puts the story in focus top left with its flow under it, each story it leads
## to where the line to it leaves, and the stories that lead to it on its left.
func _place_focus() -> void:
	if flow == null or focus_card.is_empty(): return
	var start := graph.get_node_or_null(NodePath(focus_card)) as GraphNode
	if start == null: return
	_put(start, FLOW_ORIGIN)
	var measured: Dictionary = {}
	for name: StringName in flow_names:
		var card := graph.get_node(NodePath(name)) as GraphNode
		measured[str(name)] = _height(card)
		# Where its lines enter and leave it, once it has been laid out.
		if not _laid_out: continue
		if card.get_input_port_count() > 0: measured["in:" + str(name)] = card.get_input_port_position(0).y
		for index in card.get_output_port_count(): measured["out:%s:%d" % [name, index]] = card.get_output_port_position(index).y
	for story: String in flow.targets():
		if not destinations.has(story): continue
		var card := graph.get_node(NodePath(destinations[story])) as GraphNode
		measured["story:" + story] = _height(card)
		if _laid_out and card.get_input_port_count() > 0: measured["in:story:" + story] = card.get_input_port_position(0).y
	flow.place(measured)
	var top := FLOW_ORIGIN + Vector2(0.0, _height(start) + StoryFlow.GAP)
	for name: StringName in flow_names:
		var item: Dictionary = flow_names[name]
		_put(graph.get_node(NodePath(name)) as GraphNode, top + Vector2(int(item.column) * StoryFlow.COLUMN, float(item.y)))
	var placed: Dictionary = {}
	for story: String in flow.slots:
		var card := graph.get_node_or_null(NodePath(destinations[story])) as GraphNode
		if card == null: continue
		_put(card, top + Vector2(int(flow.slots[story].column) * StoryFlow.COLUMN, float(flow.slots[story].y)))
		placed[destinations[story]] = true
	var before := FLOW_ORIGIN - Vector2(StoryFlow.COLUMN, 0.0)
	for name: StringName in graph_rows:
		if name == focus_card or placed.has(name): continue
		var card := graph.get_node_or_null(NodePath(name)) as GraphNode
		if card == null: continue
		_put(card, before)
		before.y += _height(card) + StoryFlow.GAP
	if bubbles != null: bubbles.hurry()

## Moves a card only when it stands elsewhere: the board draws a moved card's
## lines again at once, which it cannot do for a node it has not laid out yet.
func _put(card: GraphNode, at: Vector2) -> void:
	if not card.position_offset.is_equal_approx(at): card.position_offset = at

## The line between two dots, as the board draws it: around the story in focus
## the lines run straight and turn at right angles; any other is the board's own curve.
func line_between(from: Vector2, to: Vector2) -> PackedVector2Array:
	var zoom := graph.zoom
	for wire: Array in wires:
		var a: GraphNode = wire[0]
		var b: GraphNode = wire[2]
		if not is_instance_valid(a) or not is_instance_valid(b) or int(wire[1]) >= a.get_output_port_count() or b.get_input_port_count() == 0: continue
		var out := (a.position_offset + a.get_output_port_position(wire[1])) * zoom
		if absf(out.x - from.x) > 1.5 or absf(out.y - from.y) > 1.5: continue
		var into := (b.position_offset + b.get_input_port_position(0)) * zoom
		if absf(into.x - to.x) > 1.5 or absf(into.y - to.y) > 1.5: continue
		var points := _route(a, int(wire[1]), b, wire[3])
		if points.size() < 2: break
		for index in points.size(): points[index] *= zoom
		return points
	return DropSurface.curve(from, to, graph.connection_lines_curvature)

## How a line of the flow runs, in the board's own measure; empty for the board's own curve.
func _route(a: GraphNode, port: int, b: GraphNode, at_dot: bool) -> PackedVector2Array:
	var from_rect := _rect(a)
	var to_rect := _rect(b)
	var out := a.position_offset + a.get_output_port_position(port)
	var into := b.position_offset + b.get_input_port_position(0)
	if to_rect.position.x >= from_rect.end.x - 1.0:
		# To the right: straight when level, or out, along the lane before the column, and in.
		if absf(out.y - into.y) <= 4.0: return PackedVector2Array([out, Vector2(into.x, out.y)])
		var lane := maxf(to_rect.position.x - SIDE_LANE - LANE_STEP * mini(port, LANES), from_rect.end.x + 6.0)
		return _rounded([out, Vector2(lane, out.y), Vector2(lane, into.y), into])
	if at_dot: return PackedVector2Array()
	# Downwards: from the node's lower edge to the top of the next.
	var from := Vector2(from_rect.get_center().x, from_rect.end.y)
	var to := Vector2(to_rect.get_center().x, to_rect.position.y)
	if to.y < from.y + 6.0: return PackedVector2Array()
	# Straight down when the next one stands right under it, also when the two are not equally wide.
	if absf(from.x - to.x) <= 30.0: return PackedVector2Array([Vector2(to.x, from.y), to])
	var meet := to.y - StoryFlow.GAP * 0.5
	if _clear_under(a, from.x, from.y, meet): return _rounded([from, Vector2(from.x, meet), Vector2(to.x, meet), to])
	# Something stands under it: around it, along the lane before its column.
	var lane := from_rect.position.x - DOWN_LANE
	var first := minf(from.y + StoryFlow.GAP * 0.5, meet)
	return _rounded([from, Vector2(from.x, first), Vector2(lane, first), Vector2(lane, meet), Vector2(to.x, meet), to])

## Whether nothing stands right under a node, between two heights.
func _clear_under(card: GraphNode, x: float, from: float, to: float) -> bool:
	for child: Node in graph.get_children():
		if child == card or not (child is GraphNode) or not (child as GraphNode).visible: continue
		var rect := _rect(child as GraphNode)
		if rect.position.x - 4.0 <= x and x <= rect.end.x + 4.0 and rect.position.y < to and rect.end.y > from: return false
	return true

## A line through `points` with its turns rounded.
func _rounded(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array([points[0]])
	for index in range(1, points.size() - 1):
		var before: Vector2 = points[index - 1]
		var corner: Vector2 = points[index]
		var after: Vector2 = points[index + 1]
		var radius := minf(TURN, minf(before.distance_to(corner), corner.distance_to(after)) * 0.5)
		if radius < 1.0:
			if not corner.is_equal_approx(out[-1]): out.append(corner)
			continue
		var enter := corner + (before - corner).normalized() * radius
		var leave := corner + (after - corner).normalized() * radius
		for step in 5:
			var share := step / 4.0
			out.append(enter.lerp(corner, share).lerp(corner.lerp(leave, share), share))
	if not (points[-1] as Vector2).is_equal_approx(out[-1]): out.append(points[-1])
	return out

## Whether a story's card has a line to the story `id`: one of its responses goes
## there, it goes on with it, or it plays it.
func _leads_to(row: Dictionary, id: String) -> bool:
	var key := _row_key(row) + _card_mark(row) + ">" + id
	if _leads.has(key): return _leads[key]
	var found := false
	for option: Dictionary in StoryGraph.choices(row):
		var route := StoryGraph.transition(option)
		if route.editable and route.target == id: found = true
	if not found and StoryGraph.primary_transition(row).get("target", "") == id: found = true
	if not found:
		for passage: Dictionary in StoryGraph.script_nodes(row):
			if passage.kind == "play" and StoryGraph.play_target(passage) == id: found = true
	if _leads.size() > 4000: _leads.clear()
	_leads[key] = found
	return found

var _showing := false

## Outlines the part of the flow that stands for the blocks chosen in the side
## editor, as the side editor outlines the blocks of a chosen part.
func show_blocks(keys: Array) -> void:
	if flow == null or not _flow_drawn: return
	var chosen: Dictionary = {}
	for key: String in keys:
		var name := flow.node_of(key)
		if not name.is_empty(): chosen[name] = true
	_showing = true
	for child: Node in graph.get_children():
		if child is GraphNode: (child as GraphNode).selected = chosen.has(str(child.name))
	_showing = false

## A click on the board: a part of the flow is found in the side editor, and
## another story's card opens that story.
func _node_selected(node: Node) -> void:
	if _showing: return
	if flow_names.has(node.name):
		block_requested.emit(int(flow_names[node.name].line), flow_names[node.name].keys)
		return
	if _flow_drawn and node.name == focus_card: block_requested.emit(0, [])
	if not _flow_drawn or node.name == focus_card or not graph_rows.has(node.name): return
	var card := node as GraphNode
	var at := card.position_offset
	while Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		await get_tree().process_frame
	# A card that was dragged was moved, not chosen.
	if not is_instance_valid(card) or not card.is_inside_tree() or card.position_offset != at or not graph_rows.has(card.name): return
	var row: Dictionary = graph_rows[card.name]
	if row.has("script_field"): focus_script(row, str(row.script_field))
	else: focus_definition(row)

## Draws the lines between the cards again.
func _connect_cards() -> void:
	graph.clear_connections()
	wires.clear()
	if flow != null and _flow_drawn:
		for link: Dictionary in flow.links:
			var from: StringName = focus_card if link.from == "start" else StringName(str(link.from))
			if link.has("to"): _wire(from, int(link.port), StringName(str(link.to)), _at_dot(link))
			elif destinations.has(link.story): _wire(from, int(link.port), destinations[link.story], _at_dot(link))
	for from_name: StringName in graph_rows:
		var row: Dictionary = graph_rows[from_name]
		var options: Array = graph_options[from_name]
		for port in options.size():
			var route := StoryGraph.transition(options[port])
			if route.editable and destinations.has(route.target):
				_wire(from_name, port, destinations[route.target], true)
		var direct := StoryGraph.primary_transition(row)
		var has_continuation: bool = graph_continuations.get(from_name, false)
		if has_continuation and not direct.is_empty() and destinations.has(direct.target):
			_wire(from_name, options.size(), destinations[direct.target], true)
		var calls: Array = graph_play_links.get(from_name, [])
		for i in calls.size():
			var call_target := StoryGraph.play_target(calls[i])
			if destinations.has(call_target):
				_wire(from_name, options.size() + (1 if has_continuation else 0) + i, destinations[call_target], true)

## One line on the board.
func _wire(from: StringName, port: int, to: StringName, at_dot: bool) -> void:
	graph.connect_node(from, port, to, 0)
	if not _flow_drawn: return
	var a := graph.get_node_or_null(NodePath(from)) as GraphNode
	var b := graph.get_node_or_null(NodePath(to)) as GraphNode
	if a != null and b != null: wires.append([a, port, b, at_dot])

## Wrapping labels first measure too tall; each card takes its real height
## once the board is laid out.
func _settle_cards() -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	# A board that is not in view lays nothing out: it is settled when it is looked at (see `_looked_at`).
	if graph == null or not graph.is_visible_in_tree(): return
	for child: Node in graph.get_children():
		if child is GraphNode and not child.is_queued_for_deletion(): (child as GraphNode).reset_size()
	# The nodes now have the heights they are drawn with: each stands right under
	# the one before, and what a way out leads to stands level with it.
	await get_tree().process_frame
	if graph == null or not graph.is_visible_in_tree(): return
	_laid_out = true
	if _flow_drawn and flow != null: _place_focus()

## The board comes into view: what was drawn while it was out of view is settled now.
func _looked_at() -> void:
	if graph == null or not graph.is_visible_in_tree() or _laid_out: return
	_settle_cards()
	_show_context()

## Brings the story in focus into view, once the board has its size.
func _show_context() -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	if graph == null or not graph.is_visible_in_tree(): return
	var target := Vector2.ZERO
	# The small overview helps on a large board; on a narrow one it only covers the story.
	graph.minimap_enabled = graph_rows.size() + flow_names.size() > 8 and graph.size.x >= 640.0
	if _flow_drawn and flow != null:
		# The story's own column and the one beside it fit in the board's width,
		# without making their words too small to read.
		var wide := FLOW_ORIGIN.x * 2.0 + mini(flow.columns, 2) * StoryFlow.COLUMN - (StoryFlow.COLUMN - StoryFlow.WIDTH)
		graph.zoom = clampf((graph.size.x - 20.0) / wide, SMALLEST, 1.0)
	for name: StringName in graph_rows:
		if not context_row.is_empty() and _row_key(graph_rows[name]) == _row_key(context_row):
			var card := graph.get_node_or_null(NodePath(name)) as GraphNode
			if card != null:
				card.selected = true
				target = card.position_offset * graph.zoom - Vector2(14, 14)
	graph.scroll_offset = Vector2(maxf(0.0, target.x), maxf(0.0, target.y))
	if bubbles != null: bubbles.hurry()

## Which story a row is: its content and the part of it that is the story.
func _story_key(row: Dictionary) -> String:
	return "%s|%s|%s|%s|%d|%s" % [row.doc.path, row.def.type, row.def.id, row.def.mode, row.get("ordinal", 0), StoryBlocks.script_key(row)]

func _row_key(row: Dictionary) -> String:
	var identity := "%s|%s|%s|%s|%d|%s" % [row.doc.path, row.def.type, row.def.id, row.def.mode, row.get("ordinal", 0), row.get("script_field", "")]
	return identity.sha256_text()

func _layout_path() -> String:
	return OS.get_user_data_dir().path_join("layouts").path_join(workspace.target.sha256_text() + ".cfg")

func _load_layout() -> void:
	if workspace == null or workspace.target == layout_target:
		return
	layout_target = workspace.target
	positions.clear()
	var config := ConfigFile.new()
	if config.load(_layout_path()) != OK:
		return
	for key: String in config.get_section_keys("nodes"):
		var value: Variant = config.get_value("nodes", key)
		if value is Vector2:
			positions[key] = value

func _moved(_from: Vector2, to: Vector2, key: String) -> void:
	# Around a story in focus the cards are placed by the board: only the board of all stories keeps where they were put.
	if _flow_drawn: return
	positions[key] = to
	_save_layout()

func _save_layout() -> void:
	var folder := OS.get_user_data_dir().path_join("layouts")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		problem.emit("Could not save the story board layout.")
		return
	var config := ConfigFile.new()
	for node_key: String in positions:
		config.set_value("nodes", node_key, positions[node_key])
	if config.save(_layout_path()) != OK:
		problem.emit("Could not save the story board layout.")

## A summary card: what the story is, how it starts, and where it leads.
## The blocks themselves are read and changed in the side editor.
func _build_summary(card: GraphNode, row: Dictionary) -> void:
	var d: FscParser.Definition = row.def
	card.title = Wording.title(row) + (" · " + StoryEditor.story_name(row) if row.has("script_field") else "")
	card.tooltip_text = "Select to see its blocks in the side editor. Drag a response's dot to another story to connect them."
	if _flow_drawn: _fit_title(card)
	var top := HBoxContainer.new()
	card.add_child(top)
	var info := Label.new()
	info.text = Wording.icon(d.type) + " " + Wording.name(d.type).capitalize() + ("" if row.doc.writable else " · " + str(row.pack) + ", read-only")
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", EditorTheme.category_color(d.type))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	var open_details := Button.new()
	open_details.text = "Details"
	open_details.theme_type_variation = "Ghost"
	open_details.tooltip_text = "Open everything about this content."
	open_details.pressed.connect(func() -> void: details_requested.emit(row))
	top.add_child(open_details)
	card.set_slot(0, d.type in ["scene", "menu"], 0, EditorTheme.wire("in"), false, 0, Color.WHITE)
	var entries := StoryGraph.structure(row)
	var first := ""
	var counts := {"text": 0, "effect": 0, "if": 0, "fight": 0}
	var calls: Array = []
	for entry: Dictionary in entries:
		var kind: String = entry.node.kind
		if counts.has(kind): counts[kind] += 1
		if kind == "text" and first.is_empty(): first = Wording.words(str(entry.node.text), workspace)
	for passage: Dictionary in StoryGraph.script_nodes(row):
		if passage.kind == "play" and not StoryGraph.play_target(passage).is_empty(): calls.append(passage)
	var excerpt := AuthoringLayout.label(first if first.length() <= 150 else first.left(148) + "…", 14, first.is_empty())
	if first.is_empty(): excerpt.text = "Nothing written yet."
	else: excerpt.theme_type_variation = "StoryLabel"
	excerpt.custom_minimum_size.x = card.custom_minimum_size.x - 34.0 if _flow_drawn else 250.0
	excerpt.max_lines_visible = 3
	card.add_child(excerpt)
	var facts: Array[String] = []
	for pair: Array in [["text", "passage"], ["effect", "action"], ["if", "condition"], ["fight", "fight"]]:
		if counts[pair[0]] > 0: facts.append("%d %s%s" % [counts[pair[0]], pair[1], "" if counts[pair[0]] == 1 else "s"])
	if not facts.is_empty():
		var summary := AuthoringLayout.label(" · ".join(facts), 12, true)
		card.add_child(summary)
	for option: Dictionary in StoryGraph.choices(row):
		var response := Label.new()
		response.text = "› " + str(option.label) + ("  ◈" if not str(option.condition).is_empty() else "")
		response.tooltip_text = "A response the player can choose." + (" Offered only if " + BlockCatalog.condition_sentence(str(option.condition), workspace).to_lower() + "." if not str(option.condition).is_empty() else "")
		response.mouse_filter = Control.MOUSE_FILTER_PASS
		response.clip_text = true
		response.custom_minimum_size.x = card.custom_minimum_size.x - 34.0 if _flow_drawn else 250.0
		var slot := card.get_child_count()
		card.add_child(response)
		card.set_slot(slot, false, 0, Color.WHITE, true, 0, EditorTheme.wire("link"))
	var direct := StoryGraph.primary_transition(row)
	var is_menu_field: bool = row.has("script_field") and ContentDB.SCHEMA.get(d.type, {}).get(row.script_field, "") == "menu"
	var has_continuation := not direct.is_empty() or (not is_menu_field and (d.type in ["scene", "event", "character"] or row.has("script_field")))
	graph_continuations[card.name] = has_continuation
	if has_continuation:
		var continuation := Label.new()
		continuation.text = "⏹ Ends here" if direct.get("target", "") == "end" else ("↩ Returns to the conversation" if direct.get("target", "") == "back" else "➜ Then continues with…")
		continuation.add_theme_font_size_override("font_size", 12)
		continuation.theme_type_variation = "MutedLabel"
		var slot := card.get_child_count()
		card.add_child(continuation)
		card.set_slot(slot, false, 0, Color.WHITE, true, 0, EditorTheme.wire("flow"))
	graph_play_links[card.name] = calls
	for action: Dictionary in calls:
		var play_label := Label.new()
		play_label.text = "▶ Plays " + BlockCatalog.content_label("scene", StoryGraph.play_target(action), workspace)
		play_label.add_theme_font_size_override("font_size", 12)
		var slot := card.get_child_count()
		card.add_child(play_label)
		card.set_slot(slot, false, 0, Color.WHITE, true, 0, EditorTheme.wire("play"))
	# Beside a story in focus that leads to it, its line says that something does.
	var led_to: bool = _flow_drawn and _model != null and d.id in _model.targets()
	if row.doc.writable and d.type in ["scene", "menu"] and not row.has("script_field") and not led_to and not workspace.is_used(d.id):
		var hint := AuthoringLayout.label("⚠ Nothing leads here yet", 12, true)
		card.add_child(hint)


func _build_card(card: GraphNode, row: Dictionary) -> void:
	if not detailed_cards:
		_build_summary(card, row)
		return
	var d: FscParser.Definition = row.def
	var writable: bool = row.doc.writable
	var info := Label.new()
	info.text = d.type.capitalize() + " · " + str(row.pack) + (" · reference" if not writable else "")
	info.add_theme_font_size_override("font_size", 12)
	card.add_child(info)
	var open_details := Button.new()
	open_details.text = "Content details & interactions"
	open_details.pressed.connect(func() -> void: details_requested.emit(row))
	card.add_child(open_details)
	var image_button := Button.new()
	image_button.text = "Choose opening image…"
	image_button.disabled = not writable or (row.has("script_field") and ContentDB.SCHEMA.get(d.type, {}).get(row.script_field, "") == "menu")
	image_button.pressed.connect(_open_image_picker.bind(row, {}))
	card.add_child(image_button)
	card.set_slot(0, d.type in ["scene", "menu"], 0, EditorTheme.wire("in"), false, 0, Color.WHITE)
	var speech_count := 0
	var calls: Array = []
	for passage: Dictionary in StoryGraph.script_nodes(row):
		match passage.kind:
			"text":
				if not str(passage.text).is_empty():
					_add_bubble(card, row, passage, "STORY / SPEAKER")
					speech_count += 1
			"page_break":
				_add_note(card, "⏸  Wait for the player to continue")
			"effect":
				_add_effect_controls(card, row, {}, passage, writable)
			"play":
				var target := StoryGraph.play_target(passage)
				_add_note(card, "▶  Play " + (target if not target.is_empty() else "another story") + " and return")
				if not target.is_empty():
					calls.append(passage)
			"show":
				_add_image_controls(card, row, passage)
			"if", "fight":
				var branch := VBoxContainer.new()
				_add_branch_preview(branch, row, passage)
				card.add_child(branch)
			"choices":
				_add_note(card, "◇  Player chooses from the responses below")
	if speech_count == 0:
		var add_speech := Button.new()
		add_speech.text = "+ Add speech or narration"
		var menu_field: bool = row.has("script_field") and ContentDB.SCHEMA.get(d.type, {}).get(row.script_field, "") == "menu"
		add_speech.disabled = not writable or menu_field or (d.type not in ["scene", "menu"] and not row.has("script_field"))
		add_speech.pressed.connect(_add_speech.bind(row))
		card.add_child(add_speech)
	var options := StoryGraph.choices(row)
	for option: Dictionary in options:
		var response := VBoxContainer.new()
		response.custom_minimum_size.x = 280
		var label := Label.new()
		label.text = "PLAYER RESPONSE"
		label.add_theme_font_size_override("font_size", 11)
		response.add_child(label)
		var response_line := LineEdit.new()
		response_line.text = str(option.label)
		response_line.placeholder_text = "What the player can say or do"
		response_line.editable = writable
		response_line.focus_exited.connect(_commit_response.bind(row, option, response_line))
		response_line.text_submitted.connect(func(_value: String) -> void: response_line.release_focus())
		response.add_child(response_line)
		var description := LineEdit.new()
		description.text = str(option.description)
		description.placeholder_text = "Optional description shown to the player"
		description.editable = writable
		description.focus_exited.connect(_commit_description.bind(row, option, description))
		description.text_submitted.connect(func(_value: String) -> void: description.release_focus())
		response.add_child(description)
		var exits := CheckButton.new()
		exits.text = "Leave the menu afterwards"
		exits.button_pressed = bool(option.then_leave)
		exits.disabled = not writable
		exits.toggled.connect(_toggle_choice.bind(row, option, "then leave"))
		response.add_child(exits)
		if option.number != null:
			var range_note := Label.new()
			range_note.text = "Player enters a number from %d to %d" % [option.number[0], option.number[1]]
			response.add_child(range_note)
		if not str(option.condition).is_empty():
			var conditional := Label.new()
			conditional.text = "◈ Only if " + _condition_label(Condition.compile(str(option.condition)))
			conditional.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			conditional.custom_minimum_size.x = 260
			conditional.add_theme_font_size_override("font_size", 11)
			response.add_child(conditional)
			var always := CheckButton.new()
			always.text = "Show disabled when unavailable"
			always.button_pressed = bool(option.always_shown)
			always.disabled = not writable
			always.toggled.connect(_toggle_choice.bind(row, option, "always shown"))
			response.add_child(always)
			var clear_condition := Button.new()
			clear_condition.text = "Remove condition"
			clear_condition.disabled = not writable
			clear_condition.pressed.connect(_ask_clear_condition.bind(row, option))
			response.add_child(clear_condition)
		for action: Dictionary in option.body:
			if action.kind == "text":
				_add_bubble(response, row, action, "AFTER THIS RESPONSE")
			elif action.kind == "effect":
				var effect_row := HBoxContainer.new()
				var effect_label := Label.new()
				effect_label.text = "◆ " + _effect_label(str(action.text))
				effect_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				effect_label.add_theme_font_size_override("font_size", 11)
				effect_row.add_child(effect_label)
				var change_action := Button.new()
				change_action.text = "Change"
				change_action.disabled = not writable
				change_action.pressed.connect(_open_existing_effect.bind(row, option, action))
				effect_row.add_child(change_action)
				var remove_action_button := Button.new()
				remove_action_button.text = "Remove"
				remove_action_button.disabled = not writable
				remove_action_button.pressed.connect(_ask_remove_effect.bind(row, option, action))
				effect_row.add_child(remove_action_button)
				response.add_child(effect_row)
			elif action.kind in ["if", "choices", "fight"]:
				var nested := Label.new()
				nested.text = "◇ Additional branching is preserved"
				nested.add_theme_font_size_override("font_size", 11)
				response.add_child(nested)
		var actions := HBoxContainer.new()
		for spec in [["+ Condition", "condition"], ["+ Action", "effect"]]:
			var button := Button.new()
			button.text = spec[0]
			button.disabled = not writable
			button.pressed.connect(_open_picker.bind(row, option, spec[1]))
			actions.add_child(button)
		var remove := Button.new()
		remove.text = "Remove"
		remove.disabled = not writable
		remove.pressed.connect(_ask_remove.bind(row, option))
		actions.add_child(remove)
		response.add_child(actions)
		var route := StoryGraph.transition(option)
		var destination := Button.new()
		destination.text = "Choose next story…" if str(route.get("target", "")).is_empty() else "Next: " + str(route.target).capitalize()
		destination.clip_text = true
		destination.disabled = not writable or not route.editable
		destination.pressed.connect(_open_picker.bind(row, option, "destination"))
		response.add_child(destination)
		if not route.editable:
			var note := Label.new()
			note.text = "Complex branch · links preserved"
			note.add_theme_font_size_override("font_size", 11)
			response.add_child(note)
		var slot := card.get_child_count()
		card.add_child(response)
		card.set_slot(slot, false, 0, Color.WHITE, true, 0, EditorTheme.wire("link"))
	var direct := StoryGraph.primary_transition(row)
	var is_menu_field: bool = row.has("script_field") and ContentDB.SCHEMA.get(d.type, {}).get(row.script_field, "") == "menu"
	var has_continuation := not direct.is_empty() or (not is_menu_field and (d.type in ["scene", "event", "character"] or row.has("script_field")))
	graph_continuations[card.name] = has_continuation
	if has_continuation:
		var continuation := Label.new()
		continuation.text = "Story ends" if direct.get("target", "") == "end" else ("Return to the previous menu" if direct.get("target", "") == "back" else "Then continue automatically")
		continuation.add_theme_font_size_override("font_size", 12)
		var slot := card.get_child_count()
		card.add_child(continuation)
		card.set_slot(slot, false, 0, Color.WHITE, true, 0, EditorTheme.wire("flow"))
	graph_play_links[card.name] = calls
	for action: Dictionary in calls:
		var play_label := Label.new()
		play_label.text = "Play " + StoryGraph.play_target(action) + " and return"
		play_label.add_theme_font_size_override("font_size", 12)
		var slot := card.get_child_count()
		card.add_child(play_label)
		card.set_slot(slot, false, 0, Color.WHITE, true, 0, EditorTheme.wire("play"))
	var story_action := Button.new()
	story_action.text = "+ Add action"
	story_action.disabled = not writable or is_menu_field or (d.type == "menu" and not row.has("script_field"))
	story_action.pressed.connect(_open_picker.bind(row, {}, "effect"))
	card.add_child(story_action)
	var story_steps := HBoxContainer.new()
	var play_button := Button.new()
	play_button.text = "+ Play story"
	play_button.disabled = story_action.disabled
	play_button.pressed.connect(_open_picker.bind(row, {}, "play"))
	story_steps.add_child(play_button)
	var pause_button := Button.new()
	pause_button.text = "+ Pause"
	pause_button.disabled = story_action.disabled
	pause_button.pressed.connect(_add_pause.bind(row))
	story_steps.add_child(pause_button)
	var end_button := Button.new()
	end_button.text = "End story"
	end_button.disabled = story_action.disabled
	end_button.pressed.connect(_end_story.bind(row))
	story_steps.add_child(end_button)
	card.add_child(story_steps)
	var add_response := Button.new()
	add_response.text = "+ Add response"
	add_response.disabled = not writable or (d.type not in ["scene", "menu"] and options.is_empty() and not row.has("script_field"))
	add_response.pressed.connect(_add_response.bind(row))
	card.add_child(add_response)

func _add_bubble(parent: Node, row: Dictionary, passage: Dictionary, caption: String) -> void:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 11)
	parent.add_child(label)
	var dynamic := "[" in str(passage.text) or "]" in str(passage.text)
	var parts := StoryGraph.dynamic_parts(row, passage) if dynamic else []
	if dynamic and not parts.is_empty():
		var group := VBoxContainer.new()
		group.custom_minimum_size.x = 275
		for part: Dictionary in parts:
			if part.kind == "tag":
				_add_note(group, _tag_label(str(part.text)))
			elif not str(part.text).is_empty():
				var fragment := _bubble_edit(str(part.text), row.doc.writable)
				fragment.custom_minimum_size.y = 48
				fragment.focus_exited.connect(_commit_fragment.bind(row, passage, part, fragment))
				group.add_child(fragment)
		parent.add_child(group)
		if str(passage.text).count("[one of]") == 1:
			var alternative := Button.new()
			alternative.text = "+ Alternative"
			alternative.disabled = not row.doc.writable
			alternative.pressed.connect(_add_alternative.bind(row, passage))
			parent.add_child(alternative)
		return
	var box := _bubble_edit(_display_dynamic(str(passage.text)) if dynamic else str(passage.text), row.doc.writable and not dynamic)
	if dynamic:
		box.tooltip_text = "This multi-line dynamic passage is preserved; visual editing is not available yet."
	box.focus_exited.connect(_commit_speech.bind(row, passage, box))
	parent.add_child(box)
	if not dynamic and row.doc.writable:
		var tools := HBoxContainer.new()
		var expand := Button.new()
		expand.text = "Open writing space"
		expand.pressed.connect(_open_long_writer.bind(row, passage))
		tools.add_child(expand)
		parent.add_child(tools)
		tools = HBoxContainer.new()
		var variation := Button.new()
		variation.text = "+ Variations"
		variation.pressed.connect(_make_variation.bind(row, passage))
		tools.add_child(variation)
		var condition := Button.new()
		condition.text = "+ Conditional text"
		condition.pressed.connect(_open_passage_picker.bind(row, passage))
		tools.add_child(condition)
		parent.add_child(tools)

func _build_long_writer() -> void:
	writing_window = WritingWindow.new()
	add_child(writing_window)
	writing_text = writing_window.input
	writing_error = writing_window.error
	writing_count = writing_window.count
	writing_discard = writing_window.discard

func _open_long_writer(row: Dictionary, passage: Dictionary) -> void:
	writing_new_field = ""
	var current := _fresh_row(row)
	if current.is_empty():
		problem.emit("This story changed. Reopen it before editing.")
		return
	var passages: Array = []
	StoryGraph._collect_passages(StoryGraph.script_nodes(current), passages)
	for option: Dictionary in StoryGraph.choices(current):
		StoryGraph._collect_passages(option.body, passages)
	for candidate: Dictionary in passages:
		if candidate.get("line") == passage.get("line"):
			var block := StoryGraph.prose_block(current, candidate)
			if block.has("error"):
				problem.emit(block.error)
				return
			writing_row = current
			writing_passage = candidate
			writing_original = str(block.text)
			writing_window.open(workspace, {"title": "Change the text · " + Wording.title(current), "text": writing_original, "apply": _keep_writing})
			return
	problem.emit("This passage changed. Reopen it before editing.")

## Opens the writing window for a story that does not exist yet (an item's use, a character's talk).
func start_writing(row: Dictionary, field: String) -> void:
	var current := _fresh_row(row)
	if current.is_empty() or not current.doc.writable or current.def.fields.has(field): return
	writing_row = current
	writing_new_field = field
	writing_passage = {}
	writing_original = ""
	writing_window.open(workspace, {"title": "Start writing · %s · %s" % [Wording.title(current), field.capitalize()], "text": "", "placeholder": "Write the beginning of this interaction…", "apply": _keep_writing})

## Keeps what was written in the window; a problem leaves the window open with the draft.
func _keep_writing(value: String) -> String:
	var current := _fresh_row(writing_row)
	if current.is_empty(): return "This story changed. Copy your draft and reopen it before applying."
	var error := StoryGraph.start_script(current, writing_new_field, value) if not writing_new_field.is_empty() else StoryGraph.set_prose_block(current, writing_passage, writing_original, value)
	if not error.is_empty(): return error
	_finish(current, "")
	return ""

func _cancel_long_writer() -> void:
	writing_window.cancel()

func _apply_long_writer() -> void:
	writing_window.apply()

func _bubble_edit(value: String, can_edit: bool) -> TextEdit:
	var box := TextEdit.new()
	box.custom_minimum_size = Vector2(275, 72)
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.text = value
	box.editable = can_edit
	box.theme_type_variation = "StoryBubble"
	return box

func _tag_label(tag: String) -> String:
	var inner := tag.trim_prefix("[").trim_suffix("]")
	if inner.begins_with("if "):
		return "IF " + _condition_label(Condition.compile(inner.substr(3)))
	if inner.begins_with("else if "):
		return "OTHERWISE IF " + _condition_label(Condition.compile(inner.substr(8)))
	match inner:
		"else": return "OTHERWISE"
		"end if": return "CONTINUE"
		"one of": return "ONE OF THESE VARIATIONS"
		"or": return "ANOTHER VARIATION"
		"at random", "purely at random", "in random order": return "CHOOSE RANDOMLY"
		"cycling": return "CYCLE THROUGH VARIATIONS"
		"stopping": return "USE EACH VARIATION ONCE"
		"sticky", "sticky random": return "KEEP THE CHOSEN VARIATION"
		_: return "INSERT " + inner.capitalize()

func _commit_fragment(row: Dictionary, passage: Dictionary, part: Dictionary, editor: TextEdit) -> void:
	if not is_instance_valid(editor) or not editor.editable or editor.text == str(part.text):
		return
	var current := _fresh_row(row)
	if current.is_empty():
		problem.emit("This passage changed. Reopen it before editing.")
		return
	_finish(current, StoryGraph.set_dynamic_fragment(current, passage, part, editor.text))

func _fresh_row(row: Dictionary) -> Dictionary:
	var fresh := workspace.find_row(row.doc.path, row.def.type, row.def.id, row.def.mode, row.get("ordinal", 0))
	if not fresh.is_empty() and row.has("script_field"):
		fresh = fresh.duplicate()
		fresh.script_field = row.script_field
	return fresh

func focus_definition(row: Dictionary) -> void:
	_load_layout()
	focused_script.clear()
	focused_definition = row.duplicate()
	focused_id = str(row.def.id) if not row.is_empty() else ""
	show_everything = false
	if scope_button != null:
		scope_button.text = "All stories"
	if graph != null:
		graph.scroll_offset = Vector2.ZERO
		refresh()

func focus_script(row: Dictionary, field: String) -> void:
	_load_layout()
	focused_id = str(row.def.id)
	show_everything = false
	focused_script = row.duplicate()
	focused_script.script_field = field
	graph.scroll_offset = Vector2.ZERO
	refresh()

func _fresh_option(row: Dictionary, line: int) -> Dictionary:
	for option: Dictionary in StoryGraph.choices(row):
		if int(option.line) == line:
			return option
	return {}

func _finish(row: Dictionary, error: String) -> void:
	if not error.is_empty():
		problem.emit(error)
		return
	workspace.reindex()
	changed.emit(_fresh_row(row))

func _commit_response(row: Dictionary, option: Dictionary, editor: LineEdit) -> void:
	if not is_instance_valid(editor) or editor.text.strip_edges() == str(option.label):
		return
	var current := _fresh_row(row)
	if current.is_empty():
		problem.emit("This response changed. Reopen it before editing.")
		return
	var fresh := _fresh_option(current, int(option.line))
	if fresh.is_empty():
		problem.emit("This response changed. Reopen it before editing.")
		return
	_finish(current, StoryGraph.set_choice_text(current, fresh, editor.text))

func _commit_description(row: Dictionary, option: Dictionary, editor: LineEdit) -> void:
	if not is_instance_valid(editor) or editor.text.strip_edges() == str(option.description):
		return
	var current := _fresh_row(row)
	if current.is_empty():
		problem.emit("This response changed. Reopen it before editing.")
		return
	var fresh := _fresh_option(current, int(option.line))
	if fresh.is_empty():
		problem.emit("This response changed. Reopen it before editing.")
		return
	_finish(current, StoryGraph.set_choice_description(current, fresh, editor.text))

func _toggle_choice(enabled: bool, row: Dictionary, option: Dictionary, tag: String) -> void:
	var current := _fresh_row(row)
	if current.is_empty():
		return
	var fresh := _fresh_option(current, int(option.line))
	if not fresh.is_empty():
		_finish(current, StoryGraph.set_choice_toggle(current, fresh, tag, enabled))

func _commit_speech(row: Dictionary, passage: Dictionary, editor: TextEdit) -> void:
	if not is_instance_valid(editor) or not editor.editable or editor.text == str(passage.text):
		return
	var current := _fresh_row(row)
	if current.is_empty():
		problem.emit("This passage changed. Reopen it before editing.")
		return
	_finish(current, StoryGraph.set_speech(current, passage, editor.text))

func _add_response(row: Dictionary) -> void:
	var current := _fresh_row(row)
	if not current.is_empty():
		_finish(current, StoryGraph.add_choice(current))

func _add_speech(row: Dictionary) -> void:
	var current := _fresh_row(row)
	if not current.is_empty():
		_finish(current, StoryGraph.add_speech(current))

func _ask_remove(row: Dictionary, option: Dictionary) -> void:
	remove_row = row
	remove_option = option
	remove_kind = "response"
	remove_dialog.dialog_text = "Remove this response and its story actions? Comments and attribution will be kept."
	remove_dialog.popup_centered()

func _ask_clear_condition(row: Dictionary, option: Dictionary) -> void:
	remove_row = row
	remove_option = option
	remove_kind = "condition"
	remove_dialog.dialog_text = "Remove all visibility conditions from this response?"
	remove_dialog.popup_centered()

func _ask_remove_effect(row: Dictionary, option: Dictionary, action: Dictionary) -> void:
	remove_row = row
	remove_option = option
	remove_action = action
	remove_kind = "effect"
	remove_dialog.dialog_text = "Remove this action from the response?"
	remove_dialog.popup_centered()

func _remove_response() -> void:
	var current := _fresh_row(remove_row)
	if current.is_empty():
		return
	if remove_kind == "effect" and remove_option.is_empty():
		_finish(current, StoryGraph.set_effect(current, remove_action, ""))
		return
	var option := _fresh_option(current, int(remove_option.line))
	if option.is_empty():
		return
	match remove_kind:
		"condition": _finish(current, StoryGraph.clear_condition(current, option))
		"effect": _finish(current, StoryGraph.set_effect(current, remove_action, ""))
		_: _finish(current, StoryGraph.remove_choice(current, option))

## A way out of the flow is dragged to a story (`to`), or with `to` empty its link is removed.
func _rewire_flow(from: StringName, port: int, to: StringName) -> void:
	var source := _fresh_row(graph_rows.get(focus_card, {}))
	if source.is_empty() or not source.doc.writable:
		problem.emit("Choose a story in your working pack to change its links.")
		return
	if not to.is_empty() and not graph_rows.has(to):
		problem.emit("Drag the dot to the card of another story.")
		return
	var target_id := str(graph_rows[to].def.id) if not to.is_empty() else ""
	var way := flow.port(str(from), port) if flow_names.has(from) else {}
	var error := ""
	match str(way.get("kind", "")):
		"response":
			var option := _fresh_option(source, int(way.line))
			if option.is_empty():
				problem.emit("This response changed. Reopen it before linking.")
				return
			error = StoryGraph.set_transition(source, option, target_id)
		"continuation": error = StoryGraph.set_primary_transition(source, target_id)
		"play": error = StoryGraph.set_play_target(source, way.node, target_id)
		_:
			problem.emit("This way follows from the blocks themselves. To send the story somewhere else from here, add “Go to another story” in the blocks on the right.")
			return
	if error.is_empty() and not to.is_empty() and graph_rows[to].root != workspace.target:
		var dependency_error := workspace.add_requirement(graph_rows[to].pack)
		if not dependency_error.is_empty(): problem.emit("The link was made. Add the reference pack as a dependency: " + dependency_error)
	_finish(source, error)

func _connect_response(from: StringName, port: int, to: StringName, _to_port: int) -> void:
	if _flow_drawn and (flow_names.has(from) or from == focus_card):
		_rewire_flow(from, port, to)
		return
	if not graph_rows.has(from) or not graph_rows.has(to):
		return
	var source: Dictionary = _fresh_row(graph_rows[from])
	var target: Dictionary = graph_rows[to]
	var options: Array = graph_options[from]
	if source.is_empty() or not source.doc.writable:
		problem.emit("Choose a story in your working pack to create a link.")
		return
	var error := ""
	var has_continuation: bool = graph_continuations.get(from, false)
	var play_index := port - options.size() - (1 if has_continuation else 0)
	if port == options.size() and has_continuation:
		error = StoryGraph.set_primary_transition(source, str(target.def.id))
	elif play_index >= 0 and play_index < (graph_play_links.get(from, []) as Array).size():
		error = StoryGraph.set_play_target(source, graph_play_links[from][play_index], str(target.def.id))
	elif port >= 0 and port < options.size():
		var option := _fresh_option(source, int(options[port].line))
		if option.is_empty():
			problem.emit("This response changed. Reopen it before linking.")
			return
		error = StoryGraph.set_transition(source, option, str(target.def.id))
	else:
		return
	if error.is_empty() and target.root != workspace.target:
		var dependency_error := workspace.add_requirement(target.pack)
		if not dependency_error.is_empty():
			problem.emit("The link was made. Add the reference pack as a dependency: " + dependency_error)
	_finish(source, error)

func _disconnect_response(from: StringName, port: int, _to: StringName, _to_port: int) -> void:
	if _flow_drawn and (flow_names.has(from) or from == focus_card):
		_rewire_flow(from, port, StringName())
		return
	if not graph_rows.has(from) or not graph_options.has(from):
		return
	var source: Dictionary = _fresh_row(graph_rows[from])
	var options: Array = graph_options[from]
	if source.is_empty():
		return
	var has_continuation: bool = graph_continuations.get(from, false)
	var play_index := port - options.size() - (1 if has_continuation else 0)
	if port == options.size() and has_continuation:
		_finish(source, StoryGraph.set_primary_transition(source, ""))
	elif play_index >= 0 and play_index < (graph_play_links.get(from, []) as Array).size():
		_finish(source, StoryGraph.set_play_target(source, graph_play_links[from][play_index], ""))
	elif port >= 0 and port < options.size():
		var option := _fresh_option(source, int(options[port].line))
		if not option.is_empty():
			_finish(source, StoryGraph.set_transition(source, option, ""))

func _effect_label(text: String) -> String:
	var readable := AuthoringCatalog.effect_label(text)
	if readable != text: return readable
	var effect := Effect.compile(text)
	match str(effect.get("op", "")):
		"give": return "Give " + str(effect.get("item", "an item"))
		"take": return "Take " + str(effect.get("item", "an item"))
		"quest": return "Update " + str(effect.get("quest", "quest")) + " → " + str(effect.get("stage", ""))
		"schedule": return "Schedule a story"
		"set": return "Set " + str(effect.get("path", "value")) + " to " + _expression_label(effect.get("value", {}))
		"change": return ("Increase " if int(effect.get("sign", 1)) > 0 else "Decrease ") + str(effect.get("path", "value"))
		"spend": return "Pass time"
		_: return "Story action"

func _build_picker() -> void:
	picker = ConfirmationDialog.new()
	picker.title = "Choose an action"
	picker.ok_button_text = "Add"
	picker.dialog_hide_on_ok = false
	picker_layout = AuthoringLayout.new()
	picker_layout.custom_minimum_size = Vector2(720, 420)
	picker.add_child(picker_layout)
	add_child(picker)
	picker_layout.footer.hide()
	picker_layout.numbered = false
	picker_layout.section_requested.connect(func(category: String) -> void:
		picker_category = category
		picker_layout.set_sections(picker_categories, category)
		_filter_picker())
	picker_layout.page.add_child(AuthoringLayout.label("Choose what should happen", 23))
	picker_search = LineEdit.new()
	picker_search.placeholder_text = "Search what you want to happen…"
	picker_search.text_changed.connect(func(_text: String) -> void: _filter_picker())
	picker_layout.page.add_child(picker_search)
	picker_list = ItemList.new()
	picker_list.custom_minimum_size.y = 250
	picker_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picker_list.item_selected.connect(_preview_picker)
	picker_list.item_activated.connect(func(_index: int) -> void: _apply_picker())
	picker_layout.page.add_child(picker_list)
	picker_layout.sheet.add_child(AuthoringLayout.label("YOUR SELECTION", 13, true))
	picker_image = TextureRect.new()
	picker_image.custom_minimum_size.y = 120
	picker_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picker_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picker_layout.sheet.add_child(picker_image)
	picker_image.hide()
	picker_preview = AuthoringLayout.label("Choose an entry to see what it does.", 17)
	picker_layout.sheet.add_child(picker_preview)
	picker_amount_label = AuthoringLayout.label("Amount", 14, true)
	picker_layout.sheet.add_child(picker_amount_label)
	picker_amount = SpinBox.new()
	picker_amount.min_value = 1
	picker_amount.max_value = 1000000
	picker_amount.value = 1
	picker_amount.value_changed.connect(func(_value: float) -> void: _update_picker_preview())
	picker_layout.sheet.add_child(picker_amount)
	picker_layout.sheet.move_child(picker_amount_label, 1)
	picker_layout.sheet.move_child(picker_amount, 2)
	picker_error = AuthoringLayout.label("", 14)
	picker_error.theme_type_variation = "ErrorLabel"
	picker_layout.sheet.add_child(picker_error)
	picker.confirmed.connect(_apply_picker)
	picker_new_story = picker.add_button("+ New story…", false)
	picker_new_story.pressed.connect(func() -> void:
		var current := _fresh_row(picker_row)
		if current.is_empty() or picker_option.is_empty(): return
		var option := _fresh_option(current, int(picker_option.line))
		if option.is_empty(): return
		picker.hide()
		next_story_requested.emit(current, option))

func _open_existing_effect(row: Dictionary, option: Dictionary, action: Dictionary) -> void:
	_open_picker(row, option, "effect")
	picker_action = action
	picker.title = "Change this action"
	var original := Effect.compile(str(action.text))
	var amount: Dictionary = original.get("amount", original.get("times", {}))
	if not amount.is_empty() and (amount.size() != 1 or amount.get("value", {}).get("op", "") != "num" or float(amount.get("value", {}).get("v", 0)) < 1 or float(amount.get("value", {}).get("v", 0)) > picker_amount.max_value):
		picker_preview.text = "Current: " + AuthoringCatalog.effect_label(str(action.text)) + "\n\nChoose a replacement to change this action."
		return
	if original.get("op", "") == "condition" and (int(original.turns) < 1 or int(original.turns) > picker_amount.max_value):
		picker_preview.text = "This duration is outside the guided range. Choose a replacement, or cancel to preserve it."
		return
	var identity := original.duplicate()
	for key: String in ["quiet", "amount", "times", "turns"]: identity.erase(key)
	for entry: Dictionary in picker_entries:
		var candidate := Effect.compile(str(entry.value)).duplicate()
		for key: String in ["quiet", "amount", "times", "turns"]: candidate.erase(key)
		if candidate != identity: continue
		picker_category = str(entry.category)
		picker_layout.set_sections(picker_categories, picker_category)
		_filter_picker()
		for index in picker_list.item_count:
			if picker_list.get_item_metadata(index).value != entry.value: continue
			picker_list.select(index)
			picker_list.ensure_current_is_visible()
			_preview_picker(index)
			if original.get("op", "") == "condition": picker_amount.value = int(original.turns)
			elif not amount.is_empty(): picker_amount.value = float(amount.value.v)
			return
	picker_preview.text = "Current: " + AuthoringCatalog.effect_label(str(action.text)) + "\n\nSpecialized controls for this action are not available yet. Choose a supported replacement, or cancel to keep it."

func _open_picker(row: Dictionary, option: Dictionary, mode: String, initial_category: String = "") -> void:
	picker_action = {}
	picker_branch = {}
	picker_passage = {}
	picker_row = row
	picker_original = row.doc.text
	picker_option = option
	picker_mode = mode
	picker.title = "Choose a condition" if mode in ["condition", "branch_condition", "passage_condition", "event_condition"] else ("Choose the next story" if mode == "destination" else ("Choose a story to play" if mode == "play" else "Choose an action"))
	picker_entries.clear()
	if mode == "image":
		picker.title = "Choose a story image"
		var seen := {}
		# Match the runtime's first pack / extension precedence for image IDs.
		for pack: Dictionary in workspace.preview_content().packs:
			var folder: String = str(pack.path).path_join("images")
			if not DirAccess.dir_exists_absolute(folder): continue
			var ids: Array[String] = []
			for file: String in DirAccess.get_files_at(folder):
				if file.get_extension() in ["png", "jpg", "jpeg", "webp"] and file.get_basename() not in ids: ids.append(file.get_basename())
			for id: String in ids:
				if seen.has(id): continue
				for extension: String in ["png", "jpg", "jpeg", "webp"]:
					var path := folder.path_join(id + "." + extension)
					if not FileAccess.file_exists(path): continue
					seen[id] = true
					var artist := workspace.preview_content().typed_value("image", id, "artist")
					picker_entries.append({"label": id.capitalize() + " · " + str(pack.id), "value": id, "image_path": path, "category": "Images", "help": "Artist: " + (artist if not artist.is_empty() else "No credit entry yet") + "\nChoose Pack → Import pictures to add your own artwork.", "pack": pack.id, "root": pack.path})
					break
	if mode == "effect" or _condition_mode():
		for id: String in workspace.preview_content().all_of("condition"):
			var definition := workspace.preview_content().get_def("condition", id)
			var name := workspace.preview_content().typed_value("condition", id, "name", id)
			var owner := workspace.owner(definition.path)
			var pack: String = workspace.manifest(owner).get("id", "")
			if mode == "effect":
				picker_entries.append({"label": "Apply " + name, "value": "condition " + id + " for 1 turns", "template": "condition " + id + " for {amount} turns", "amount_label": "Duration in turns", "default_amount": 2, "category": "Temporary conditions", "help": "Apply the bonuses once; remove them when the duration ends. Applying again extends the duration without stacking bonuses. Configure bonuses in the condition’s Details → Temporary bonuses.", "pack": pack, "root": owner})
			else:
				for has: bool in [true, false]:
					picker_entries.append({"label": name + (" is active" if has else " is not active"), "value": "player " + ("has" if has else "does not have") + " condition " + id, "category": "Temporary conditions", "help": "Check whether this timed condition or meter stage is active.", "pack": pack, "root": owner})
	if mode == "effect":
		for reaction: Dictionary in AuthoringCatalog.basic_reactions():
			reaction.pack = ""
			reaction.root = ""
			picker_entries.append(reaction)
		for stat: String in ["xp", "score", "strength", "dexterity", "stamina", "charisma", "intelligence", "perception"]:
			for sign: String in ["+", "-"]:
				picker_entries.append({"label": ("Increase " if sign == "+" else "Decrease ") + stat.capitalize(), "value": "player." + stat + " " + sign + " 1", "category": "Attributes", "help": "Change the player's " + stat + ".", "pack": "", "root": ""})
	if mode in ["condition", "branch_condition", "passage_condition", "event_condition"]:
		picker_entries.append({"label": "Player health is below…", "value": "player.hp < 10", "template": "player.hp < {amount}", "amount_label": "Health below", "default_amount": 10, "category": "Health & needs", "help": "This condition passes only below the chosen number of health points.", "pack": "", "root": ""})
	if mode == "effect" and row.def.type == "event" and not ContentDB.found_by(row.doc.field_value(row.def, "found by")).leaving.is_empty():
		picker_entries.append({"label": "Continue the move · let the player leave", "value": "continue moving", "pack": "", "root": ""})
	if mode in ["condition", "branch_condition", "passage_condition", "event_condition"]:
		for time: String in ["day", "night"]:
			picker_entries.append({"label": "It is " + time, "value": "time is " + time, "pack": "", "root": ""})
	if mode in ["play", "destination"]:
		for entry: Dictionary in workspace.rows:
			if entry.def.type in ["scene", "menu"] and entry.def.mode == "define":
				picker_entries.append({"label": "Play " + EventTriggers.title_for(workspace, entry.def.type, entry.def.id) + " · " + str(entry.pack), "value": entry.def.id, "pack": entry.pack, "root": entry.root})
	if mode == "effect":
		for entry: Dictionary in workspace.rows:
			if entry.def.type != "form" or entry.def.mode != "define": continue
			var id: String = entry.def.id
			var name := EventTriggers.title_for(workspace, "form", id)
			picker_entries.append({"label": "Attempt mutation toward " + name, "value": "infect " + id, "template": "infect " + id + " {amount} times", "amount_label": "Mutation attempts", "category": "Body changes", "help": "Attempt gradual mutation; infection rules and resistance apply. To respect food-infection protections, use the item's Food mutation setting.", "pack": entry.pack, "root": entry.root})
			picker_entries.append({"label": "Transform fully into " + name, "value": "transform into " + id, "category": "Body changes", "help": "Transform every defined part at once, bypassing gradual-infection blocking and resistance. The sex, breasts and libido stay as they are.", "pack": entry.pack, "root": entry.root})
	for entry: Dictionary in workspace.rows:
		if mode in ["play", "destination", "image"] or entry.def.type != "item" or entry.def.mode != "define":
			continue
		var id: String = entry.def.id
		var display: String = entry.def.fields["name"].value if entry.def.fields.has("name") else id
		if mode in ["condition", "branch_condition", "passage_condition", "event_condition"]:
			picker_entries.append({"label": "Player has " + display, "value": "player has " + id, "pack": entry.pack, "root": entry.root})
			picker_entries.append({"label": "Player does not have " + display, "value": "player does not have " + id, "pack": entry.pack, "root": entry.root})
		else:
			picker_entries.append({"label": "Give " + display, "value": "give " + id, "pack": entry.pack, "root": entry.root})
			picker_entries.append({"label": "Take " + display, "value": "take " + id, "pack": entry.pack, "root": entry.root})
	if mode not in ["play", "destination", "image"]:
		var content := workspace.preview_content()
		var keys: Array = content.values.keys()
		keys.sort()
		for key: String in keys:
			var declaration: Dictionary = content.values[key]
			var root := workspace.owner(str(declaration.get("path", "")))
			var pack: String = workspace.manifest(root).get("id", "") if not root.is_empty() else ""
			var kind := str(declaration.get("kind", ""))
			if kind == "flag":
				if mode in ["condition", "branch_condition", "passage_condition", "event_condition"]:
					picker_entries.append({"label": key + " is set", "value": key, "pack": pack, "root": root})
					picker_entries.append({"label": key + " is not set", "value": "not " + key, "pack": pack, "root": root})
				else:
					picker_entries.append({"label": "Set " + key, "value": key + " = yes", "pack": pack, "root": root})
					picker_entries.append({"label": "Clear " + key, "value": key + " = no", "pack": pack, "root": root})
			elif kind == "states":
				for state: String in declaration.get("states", []):
					var target := "quest " + key.trim_prefix("quest.") if key.begins_with("quest.") else key
					var label := (key + " is " + state) if mode in ["condition", "branch_condition", "passage_condition", "event_condition"] else ("Set " + key + " to " + state)
					var value := target + (" is " if mode in ["condition", "branch_condition", "passage_condition", "event_condition"] else " = ") + state
					picker_entries.append({"label": label, "value": value, "pack": pack, "root": root})
			elif kind == "number":
				if mode in ["condition", "branch_condition", "passage_condition", "event_condition"]:
					picker_entries.append({"label": key + " is above zero", "value": key + " > 0", "pack": pack, "root": root})
					for comparison: Array in [["is at least", ">="], ["is at most", "<="], ["equals", "="]]:
						picker_entries.append({"label": key + " " + str(comparison[0]), "value": key + " " + str(comparison[1]) + " 1", "template": key + " " + str(comparison[1]) + " {amount}", "amount_label": "Compare with", "min_amount": -1000000, "help": "Check this saved number against the number you choose.", "pack": pack, "root": root})
				else:
					picker_entries.append({"label": "Increase " + key, "value": key + " + 1", "pack": pack, "root": root})
					picker_entries.append({"label": "Decrease " + key, "value": key + " - 1", "pack": pack, "root": root})
			elif kind == "time":
				if mode in ["condition", "branch_condition", "passage_condition", "event_condition"]:
					picker_entries.append({"label": "Time passed since " + key, "value": "since " + key + " >= 1 turns", "template": "since " + key + " >= {amount} turns", "amount_label": "Turns passed", "min_amount": 0, "help": "Check that at least this many turns have passed. An unrecorded time counts as long ago and also passes this check.", "pack": pack, "root": root})
				else:
					picker_entries.append({"label": "Record the current time in " + key, "value": key + " = now", "help": "Remember this moment so a later condition can check the time passed.", "pack": pack, "root": root})
			elif kind == "list" and mode in ["condition", "branch_condition", "passage_condition", "event_condition"]:
				picker_entries.append({"label": key + " is empty", "value": key + " is empty", "pack": pack, "root": root})
				picker_entries.append({"label": key + " has entries", "value": key + " is not empty", "pack": pack, "root": root})
	picker_category = "All" if initial_category.is_empty() else initial_category
	picker_categories = [{"key": "All", "title": "All"}]
	var available: Dictionary = {}
	for entry: Dictionary in picker_entries:
		entry.category = entry.get("category", _entry_category(entry))
		available[entry.category] = true
	for category: String in ["Images", "Temporary conditions", "Health & needs", "Body changes", "Attributes", "Items", "Story progress", "Saved values", "Time & movement", "Stories"]:
		if available.has(category): picker_categories.append({"key": category, "title": category})
	if not available.has(picker_category): picker_category = "All"
	picker_layout.set_sections(picker_categories, picker_category)
	picker_layout.page.get_child(0).text = picker.title
	picker.ok_button_text = "Use condition" if _condition_mode() else ("Connect selected story" if mode == "destination" else ("Play selected story" if mode == "play" else "Add action"))
	if mode == "image": picker.ok_button_text = "Use image"
	picker_new_story.visible = mode == "destination"
	picker_error.text = ""
	picker_search.placeholder_text = "Search artwork by name or pack…" if mode == "image" else "Search what you want to happen…"
	picker_search.text = ""
	_filter_picker()
	picker.popup_centered_clamped(Vector2i(790, 550), 0.9)
	picker_search.grab_focus()

func _condition_mode() -> bool:
	return picker_mode in ["condition", "branch_condition", "passage_condition", "event_condition"]

func _entry_category(entry: Dictionary) -> String:
	if picker_mode in ["play", "destination"]: return "Stories"
	var compiled := Condition.compile(entry.value) if _condition_mode() else Effect.compile(entry.value)
	var op := str(compiled.get("op", ""))
	if op in ["has_item", "give", "take"]: return "Items"
	if op == "quest" or str(compiled.get("path", "")).begins_with("quest."): return "Story progress"
	if op in ["time", "continue_moving", "spend"] or entry.value == "continue moving": return "Time & movement"
	return "Saved values"

func _filter_picker() -> void:
	picker_list.clear()
	var query := picker_search.text.to_lower().strip_edges()
	for entry: Dictionary in picker_entries:
		if picker_category != "All" and entry.get("category", "") != picker_category: continue
		if not query.is_empty() and query not in (str(entry.label) + " " + str(entry.value) + " " + str(entry.get("help", "")) + " " + str(entry.get("keywords", ""))).to_lower(): continue
		picker_list.add_item(entry.label)
		picker_list.set_item_metadata(picker_list.item_count - 1, entry)
	picker.get_ok_button().disabled = true
	picker_preview.text = "No matching choices. Try another category or search." if picker_list.item_count == 0 else "Choose an entry to see what it does."
	picker_amount.hide()
	picker_amount_label.hide()
	picker_image.hide()
	if picker_mode == "image" and picker_list.item_count == 0: picker_preview.text = "No matching artwork. Choose Pack → Import pictures, then reopen this chooser."

func _preview_picker(_index: int) -> void:
	picker_error.text = ""
	var selected := picker_list.get_selected_items()
	if selected.is_empty(): return
	var entry: Dictionary = picker_list.get_item_metadata(selected[0])
	var action := Effect.compile(entry.value) if picker_mode == "effect" else {}
	picker_amount.visible = entry.has("template") or action.get("op", "") in ["give", "take", "change"]
	picker_amount_label.visible = picker_amount.visible
	picker_amount_label.text = str(entry.get("amount_label", "Amount"))
	picker_amount.min_value = float(entry.get("min_amount", 1))
	picker_amount.set_value_no_signal(float(entry.get("default_amount", 1)))
	picker.get_ok_button().disabled = false
	_update_picker_preview()

func _picker_entry() -> Dictionary:
	var indexes := picker_list.get_selected_items()
	if indexes.is_empty(): return {}
	var entry: Dictionary = picker_list.get_item_metadata(indexes[0]).duplicate()
	if entry.has("template"):
		entry.value = str(entry.template).replace("{amount}", str(int(picker_amount.value)))
	elif picker_mode == "effect" and picker_amount.visible:
		var action := Effect.compile(entry.value)
		if action.get("op", "") in ["give", "take"]:
			entry.value = str(action.op) + " " + str(action.item if not str(action.item).is_empty() else action.get("item_path", "")) + " " + str(int(picker_amount.value))
		elif action.get("op", "") == "change":
			entry.value = str(action.path) + (" + " if int(action.sign) > 0 else " - ") + str(int(picker_amount.value))
	if not picker_action.is_empty() and Effect.compile(str(picker_action.text)).get("quiet", false): entry.value = str(entry.value) + " quietly"
	return entry

func _update_picker_preview() -> void:
	var entry := _picker_entry()
	if entry.is_empty(): return
	var context := "Runs before the first set of player responses or final story link, after preceding steps. Earlier branches can skip it."
	if not picker_action.is_empty(): context = "Replaces this action at the same point, keeping its surrounding conditions."
	if picker_mode == "play": context = "Plays another story and returns here. Added before the final story link, after existing steps."
	if picker_mode == "destination": context = "Continues to the selected story after this response."
	picker_image.hide()
	if picker_mode == "image":
		var picture := Image.load_from_file(str(entry.image_path))
		if picture != null:
			picker_image.texture = ImageTexture.create_from_image(picture)
			picker_image.show()
		context = "Shown at the beginning of this interaction, before its text and choices." if picker_passage.is_empty() else "Replaces this image at the same point in the story."
	if picker_mode != "image" and picker_row.def.type == "item" and picker_row.get("script_field", "") == "use":
		context = "When the player uses this item. Added before the first set of player responses or final story link." if picker_action.is_empty() else "When the use story reaches this reaction. Its position and surrounding conditions stay the same."
	if picker_mode != "image" and picker_row.def.type == "condition" and picker_row.get("script_field", "") == "each turn":
		context = "Runs on each active turn before the expiry turn. This is a repeated action; it is not reversed when the condition ends."
	if picker_mode == "event_condition": context = "This event can run only when this requirement passes."
	elif _condition_mode(): context = "This controls when this choice or passage is available."
	elif not picker_option.is_empty(): context = "After the player chooses: “" + str(picker_option.label) + "”"
	picker_preview.text = str(entry.label) + ("\n" + picker_amount_label.text + ": %d" % int(picker_amount.value) if picker_amount.visible else "") + "\n\n" + str(entry.get("help", "")) + "\n\n" + context

func _apply_picker() -> void:
	var entry := _picker_entry()
	if entry.is_empty():
		picker_error.text = "Choose an entry first."
		return
	var current := _fresh_row(picker_row)
	if current.is_empty() or current.doc.text != picker_original:
		picker_error.text = "This story changed. Reopen the chooser before applying."
		return
	var option: Dictionary = {}
	if not picker_option.is_empty():
		option = _fresh_option(current, int(picker_option.line))
		if option.is_empty():
			picker_error.text = "This response changed. Reopen it before editing."
			return
	var before: String = current.doc.text
	var manifest: PackDocument = workspace.documents[workspace.target.path_join("pack.fsc")]
	var manifest_before := manifest.text
	var error := ""
	if picker_mode == "image":
		error = StoryGraph.set_image(current, picker_passage, entry.value)
	elif picker_mode == "event_condition":
		var previous: String = current.doc.field_value(current.def, "requires")
		# Preserve both requirements when adding another condition.
		var condition: String = entry.value if previous.is_empty() else "(" + previous + ") and (" + str(entry.value) + ")"
		if Condition.compile(condition).has("error"):
			picker_error.text = "The existing condition cannot be combined safely and has been preserved."
			return
		error = current.doc.set_field(current.def, "requires", condition)
	elif picker_mode == "passage_condition":
		error = StoryGraph.make_conditional_text(current, picker_passage, entry.value)
	elif picker_mode == "branch_condition":
		error = StoryGraph.set_branch_condition(current, picker_branch, entry.value)
	elif picker_mode == "play":
		error = StoryGraph.add_story_step(current, "play " + str(entry.value))
	elif picker_mode == "destination":
		error = StoryGraph.set_transition(current, option, entry.value)
	elif picker_mode == "condition" and option.is_empty():
		picker_error.text = "Select a response to add a condition."
		return
	elif picker_mode == "condition":
		error = StoryGraph.add_condition(current, option, entry.value)
	elif not picker_action.is_empty():
		error = StoryGraph.set_effect(current, picker_action, entry.value)
	elif option.is_empty():
		error = StoryGraph.add_primary_effect(current, entry.value)
	else:
		error = StoryGraph.add_effect(current, option, entry.value)
	if error.is_empty() and not str(entry.root).is_empty() and entry.root != workspace.target:
		error = workspace.add_requirement(entry.pack)
	if not error.is_empty():
		current.doc.change(before)
		manifest.change(manifest_before)
		workspace.reindex()
		picker_error.text = error
		return
	_finish(current, "")
	picker.hide()

static func _display_dynamic(value: String) -> String:
	var result := value
	result = RegEx.create_from_string("\\[if ([^\\]]+)\\]").sub(result, "\nIf $1: ", true)
	result = RegEx.create_from_string("\\[else if ([^\\]]+)\\]").sub(result, "\nOtherwise if $1: ", true)
	result = result.replace("[else]", "\nOtherwise: ").replace("[end if]", "")
	result = result.replace("[one of]", "").replace("[or]", " / ")
	for ending in ["[at random]", "[purely at random]", "[cycling]", "[stopping]", "[sticky]", "[in random order]"]:
		result = result.replace(ending, "")
	return result.strip_edges()

static func _condition_label(condition: Dictionary) -> String:
	match str(condition.get("op", "")):
		"and": return _condition_label(condition.a) + " and " + _condition_label(condition.b)
		"or": return _condition_label(condition.a) + " or " + _condition_label(condition.b)
		"not": return "not " + _condition_label(condition.a)
		"has_condition": return str(condition.id).capitalize() + (" is not active" if condition.get("neg", false) else " is active")
		"truthy": return str(condition.get("path", "a flag")) + " is set"
		"has_item": return str(condition.get("who", "player")) + (" does not have " if condition.get("neg", false) else " has ") + str(condition.get("item", "an item"))
		"quest": return str(condition.get("quest", "Quest")) + " " + str(condition.get("rel", "is")) + " " + str(condition.get("stage", ""))
		"time": return "time is " + ("not " if condition.get("neg", false) else "") + str(condition.get("slot", ""))
		"order": return str(condition.get("path", "value")) + " is " + str(condition.get("rel", "")) + " " + str(condition.get("state", ""))
		"cmp": return _expression_label(condition.get("left", {})) + " " + str(condition.get("cmp", "=")) + " " + _expression_label(condition.get("right", {}))
		_: return "a saved condition is met"

static func _expression_label(expression: Dictionary) -> String:
	if expression.has("v"):
		return str(expression.v)
	return "a value"

func _add_note(parent: Node, text: String) -> void:
	var note := Label.new()
	note.text = text
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 270
	note.add_theme_font_size_override("font_size", 12)
	parent.add_child(note)

func _add_effect_controls(parent: Node, row: Dictionary, option: Dictionary, action: Dictionary, writable: bool) -> void:
	var controls := HBoxContainer.new()
	var text := Label.new()
	text.text = "◆ " + _effect_label(str(action.text))
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("font_size", 11)
	controls.add_child(text)
	var change := Button.new()
	change.text = "Change"
	change.disabled = not writable
	change.pressed.connect(_open_existing_effect.bind(row, option, action))
	controls.add_child(change)
	var remove := Button.new()
	remove.text = "Remove"
	remove.disabled = not writable
	remove.pressed.connect(_ask_remove_effect.bind(row, option, action))
	controls.add_child(remove)
	parent.add_child(controls)

func _add_branch_preview(parent: Node, row: Dictionary, node: Dictionary) -> void:
	if node.kind == "if":
		for branch: Dictionary in node.branches:
			var condition_row := HBoxContainer.new()
			var title := Label.new()
			title.text = "IF " + _condition_label(Condition.compile(str(branch.condition)))
			title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			title.custom_minimum_size.x = 210
			title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			condition_row.add_child(title)
			var change := Button.new()
			change.text = "Change"
			change.disabled = not row.doc.writable
			change.pressed.connect(_open_branch_picker.bind(row, branch))
			condition_row.add_child(change)
			parent.add_child(condition_row)
			_add_branch_body(parent, row, branch.body)
		if node["else"] is Array:
			_add_note(parent, "OTHERWISE")
			_add_branch_body(parent, row, node["else"])
	else:
		_add_note(parent, "FIGHT " + str(node.get("creature", "")))
		for outcome: String in node.outcomes:
			_add_note(parent, outcome.capitalize())
			_add_branch_body(parent, row, node.outcomes[outcome])

func _add_branch_body(parent: Node, row: Dictionary, nodes: Array) -> void:
	for node: Dictionary in nodes:
		match node.kind:
			"text": _add_bubble(parent, row, node, "STORY / SPEAKER")
			"effect": _add_effect_controls(parent, row, {}, node, row.doc.writable)
			"if", "fight": _add_branch_preview(parent, row, node)
			"choices": _add_note(parent, "Player chooses from the responses below")
			"goto": _add_note(parent, "Continue to " + str(node.target))
			"play": _add_note(parent, "Play " + StoryGraph.play_target(node) + " and return")
			"page_break": _add_note(parent, "Wait for the player to continue")
			"show": _add_note(parent, "Show image: " + str(node.image))

func _add_pause(row: Dictionary) -> void:
	var current := _fresh_row(row)
	if not current.is_empty():
		_finish(current, StoryGraph.add_story_step(current, "---"))

func _open_branch_picker(row: Dictionary, branch: Dictionary) -> void:
	_open_picker(row, {}, "branch_condition")
	picker_branch = branch

func _end_story(row: Dictionary) -> void:
	var current := _fresh_row(row)
	if not current.is_empty():
		_finish(current, StoryGraph.set_primary_transition(current, "end"))

func _make_variation(row: Dictionary, passage: Dictionary) -> void:
	var current := _fresh_row(row)
	if not current.is_empty():
		_finish(current, StoryGraph.make_variation(current, passage))

func _add_alternative(row: Dictionary, passage: Dictionary) -> void:
	var current := _fresh_row(row)
	if not current.is_empty():
		_finish(current, StoryGraph.add_alternative(current, passage))

func _open_passage_picker(row: Dictionary, passage: Dictionary) -> void:
	_open_picker(row, {}, "passage_condition")
	picker_passage = passage
	picker.title = "When should this text appear?"

func _open_image_picker(row: Dictionary, node: Dictionary) -> void:
	_open_picker(row, {}, "image")
	picker_passage = node

func _add_image_controls(parent: Node, row: Dictionary, node: Dictionary) -> void:
	var controls := HBoxContainer.new()
	var change := Button.new()
	change.text = "Image: " + str(node.image).capitalize()
	change.clip_text = true
	change.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	change.disabled = not row.doc.writable
	change.pressed.connect(_open_image_picker.bind(row, node))
	controls.add_child(change)
	var remove := Button.new()
	remove.text = "Remove"
	remove.disabled = not row.doc.writable
	remove.pressed.connect(func() -> void:
		var current := _fresh_row(row)
		if not current.is_empty(): _finish(current, StoryGraph.set_image(current, node, "")))
	controls.add_child(remove)
	parent.add_child(controls)
