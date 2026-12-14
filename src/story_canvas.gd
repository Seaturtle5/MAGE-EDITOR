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
## A part of the flow is to be worked on as its blocks are in the side editor:
## "open" (change it), "menu", "remove", "copy", "cut", "paste" or "duplicate".
signal part_requested(what: String, keys: Array)
## A way out was dragged onto the empty board: what should happen at that spot is asked for.
signal place_requested(where: Dictionary)
## A part was dragged onto a line: its blocks are to be moved to that place of the story.
signal part_moved(keys: Array, where: Dictionary)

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
signal context_changed(row: Dictionary)
var shown_context := ""
## The open stories, as tabs above the board.
var story_tabs: StoryTabs
## The try-out the window starts with Play: the board shows where the game went.
var playtest: Playtest
## What the game played last, the oldest first: [{path, line}].
var _played: Array = []
## Whether the way the game went is drawn (the toolbar's Last play).
var show_played := true
var played_button: CheckButton
## The board of all stories of a large pack: its groups (`StoryGroups`), and the files of those that are open.
var groups: Array[Dictionary] = []
var open_groups: Dictionary = {}
var _grouped := false
## The file of the group whose stories are shown as cards, or "" for the groups themselves.
var group_focus := ""
var groups_button: Button
## A group's cards are put in order once they have their real heights.
var _tidy_settled := false
var _groups_mark := ""
const GROUP_WIDTH := 250.0
## At most this many groups a group leads to have a row and a line of their own, and this many stories are listed in an open group.
const GROUP_LEADS := 6
const GROUP_ROWS := 80
## A column of groups is not taller than this: the next ones start a new column.
const GROUP_COLUMN := 1300.0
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
## The lines around the story in focus, as the board is asked to draw them: [node it leaves, way out, node it enters].
var wires: Array = []
## The board's width when the flow was last put in its place: a wider or narrower board breaks the story's line elsewhere.
var _placed_width := 0.0
## The flow of the story in focus as it was read last, and what it was read from.
var _model: StoryFlow
var _model_mark := ""
## Whether a story leads to another, by what it holds and the other's ID.
## Whether the nodes on the board have been laid out since they were made. Until
## then nothing asks a node where its dots are: a node asked too early keeps
## answering that it has none.
var _laid_out := false
var help_label: Label
## Bubbles that float along the lines the way they lead (arrowheads with Reduce motion).
var bubbles: FlowBubbles
const FLOW_ORIGIN := Vector2(18, 18)
## How round a line's turn is.
const TURN := 8.0
## The lines into a part turn in lanes of their own before it, the upper way out
## nearest to it, so they neither cover nor cross each other.
const SIDE_LANE := 12.0
const LANE_STEP := 6.0
const LANES := 5
## What a kind of part wears: its sign, and the kind of content whose colour its band has.
const PART_LOOK := {"start": ["▶", "event"], "run": ["❝", "scene"], "actions": ["⚙", "values"], "if": ["◇", "form"], "choices": ["☰", "item"], "fight": ["⚔", "creature"], "end": ["■", "pack"], "stop": ["■", "pack"], "back": ["↩", "pack"], "more": ["⋯", "pack"], "story": ["↗", "quest"]}

func _ready() -> void:
	story_tabs = StoryTabs.new()
	story_tabs.workspace = workspace
	add_child(story_tabs)
	story_tabs.story_chosen.connect(open_story)
	story_tabs.all_chosen.connect(func() -> void:
		show_everything = true
		group_focus = ""
		refresh())
	story_tabs.list_changed.connect(_save_layout)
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
	create.tooltip_text = "Write a new story. It gets a tab of its own, and other stories can lead to it."
	create.pressed.connect(func() -> void: new_story_requested.emit())
	story_tabs.add_child(create)
	groups_button = Button.new()
	groups_button.text = "‹ Groups"
	groups_button.tooltip_text = "Back to the groups of all stories."
	groups_button.visible = false
	groups_button.pressed.connect(show_group.bind(""))
	toolbar.add_child(groups_button)
	played_button = CheckButton.new()
	played_button.text = "Last play"
	played_button.tooltip_text = "Where the game went the last time you pressed Play: the lines it took are drawn broad and the parts it played have a frame.\nIt is shown until this file changes: after that the game's lines are no longer these."
	show_played = bool(EditorPrefs.read("authoring", "show_played", true))
	played_button.button_pressed = show_played
	played_button.visible = false
	played_button.toggled.connect(func(enabled: bool) -> void:
		show_played = enabled
		EditorPrefs.write("authoring", "show_played", enabled)
		_show_played())
	toolbar.add_child(played_button)
	var arrange := Button.new()
	arrange.text = "Tidy up"
	arrange.tooltip_text = "Put everything back in its place: the story from left to right, the stories around it beside it."
	arrange.pressed.connect(tidy)
	toolbar.add_child(arrange)
	var focused := CheckButton.new()
	focused.text = "Focus only"
	focused.tooltip_text = "Only this story, without the cards of the stories around it."
	focused.toggled.connect(func(enabled: bool) -> void:
		focus_only = enabled
		story_tabs.all_button.disabled = enabled
		refresh())
	toolbar.add_child(focused)
	help_label = Label.new()
	help_label.text = "Double-click a part to change it, right-click it for more. Drop a part or a library entry on a part or on a line."
	help_label.tooltip_text = help_label.text + "\nA story reads from left to right; a long one goes on on the next line, as text does. Click another story's part to open it.\nA part from the list on the left, or a library entry, lands after the part it is dropped on, or in the line it is dropped on. Drag a part of the board onto a line to move it there. Drag a way out onto the empty board to choose what happens there.\nWhat a check's answers and the player's responses lead to stands to their right, one under the other. Delete, Ctrl+C, Ctrl+X, Ctrl+V and Ctrl+D work on the chosen parts as on blocks.\nOrange dots are ways you can lead elsewhere: drag one to another story's part. Right-click a line to remove its link. Blue lines follow from the blocks themselves."
	help_label.mouse_filter = Control.MOUSE_FILTER_PASS
	help_label.theme_type_variation = "MutedLabel"
	help_label.add_theme_font_size_override("font_size", 12)
	help_label.clip_text = true
	help_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(help_label)
	graph = DropSurface.new()
	graph.workspace = workspace
	graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graph.show_menu = false
	graph.minimap_enabled = false
	graph.minimap_size = Vector2(170, 110)
	graph.right_disconnects = true
	graph.line_maker = line_between
	graph.accepts = _accepts_drop
	graph.connection_to_empty.connect(_way_to_empty)
	graph.mouse_exited.connect(func() -> void:
		if bubbles != null: bubbles.mark = {})
	graph.visibility_changed.connect(_looked_at)
	graph.resized.connect(func() -> void:
		if _flow_drawn and _laid_out and absf(graph.size.x - _placed_width) > 8.0: _place_focus()
		elif _grouped and _laid_out: _place_groups())
	graph.connection_request.connect(_connect_response)
	graph.disconnection_request.connect(_disconnect_response)
	graph.node_selected.connect(_node_selected)
	# The keys of the board work on the chosen parts as they do on blocks.
	graph.delete_nodes_request.connect(func(_names: Array) -> void: _ask_parts("remove"))
	graph.copy_nodes_request.connect(func() -> void: _ask_parts("copy"))
	graph.cut_nodes_request.connect(func() -> void: _ask_parts("cut"))
	graph.paste_nodes_request.connect(func() -> void: _ask_parts("paste"))
	graph.duplicate_nodes_request.connect(func() -> void: _ask_parts("duplicate"))
	add_child(graph)
	bubbles = FlowBubbles.new()
	bubbles.graph = graph
	bubbles.still = bool(EditorPrefs.read("appearance", "reduce_motion", false))
	graph.add_child(bubbles)
	_build_picker()
	_build_long_writer()

func configure(value: PackWorkspace) -> void:
	workspace = value
	if story_tabs != null: story_tabs.workspace = value
	# The board is built before it is given the pack: without this it took no drop at all.
	if graph != null: graph.workspace = value

## Arranges the board again: the story in focus from the top down, or, with
## every story shown, the cards left to right as the stories lead to each other.
func tidy() -> void:
	if _grouped:
		_place_groups()
		return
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
	var mark: String = str(row.sort) + "|" + str(row.get("script_field", "")) + "|" + str(str(row.doc.block(d)).hash()) + "|" + str(EditorTheme.light)
	if row.doc.writable and d.type in ["scene", "menu"]: mark += "|" + str(workspace.is_used(d.id))
	return mark

func refresh() -> void:
	if workspace == null or graph == null:
		return
	var timing := Perf.start()
	_load_layout()
	context_row = _fresh_row(focused_script) if not focused_script.is_empty() else (_fresh_row(focused_definition) if not focused_definition.is_empty() else {})
	if story_tabs != null:
		story_tabs.refresh()
		if show_everything or context_row.is_empty(): story_tabs.show_all()
		else: story_tabs.show_story(context_row)
	var which := "All stories" if show_everything and not focus_only else ("Choose a story to start writing." if context_row.is_empty() else "%s › %s › %s" % [context_row.pack, EventTriggers.title_for(workspace, context_row.def.type, context_row.def.id), str(context_row.get("script_field", "Story")).capitalize()])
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
	else:
		# All stories, or nothing in focus: the stories of the working pack, not those of every pack loaded beside it.
		for path: String in workspace._own_rows: visible_rows.append_array(workspace._own_rows[path].rows)
		visible_rows.sort_custom(PackWorkspace._row_order)
	if focus_only or show_everything or context_row.is_empty(): context_label.text += " · " + ("This interaction only" if focus_only else "The stories of your pack")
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
			_model = StoryFlow.of(context_row, workspace)
			_model_mark = mark
		var targets := _model.targets()
		var first: Array = []
		var next: Dictionary = {}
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
		if first.is_empty(): first.append(context_row)
		shown = first + next.values()
	var of_group := ""
	if not with_flow and not group_focus.is_empty() and shown.size() > StoryGroups.SMALL:
		# One group of a large pack: its stories as cards, with the lines between them.
		var own: Array = shown.filter(func(row: Dictionary) -> bool: return str(row.doc.path) == group_focus)
		if own.is_empty(): group_focus = ""
		else:
			shown = own
			of_group = Wording.readable(group_focus.get_file().get_basename())
	groups_button.visible = not of_group.is_empty()
	if not with_flow and of_group.is_empty() and shown.size() > StoryGroups.SMALL:
		# A large pack: a card for each file's stories, opened to see them.
		_draw_groups(shown)
		Perf.stop("board: groups", timing)
		var key := _row_key(context_row) if not context_row.is_empty() else ""
		if key != shown_context:
			shown_context = key
			if not context_row.is_empty(): context_changed.emit(context_row)
		context_label.text = "%d stories of your pack in %d groups, one for each file · open a group to see its stories" % [shown.size(), groups.size()]
		context_label.tooltip_text = context_label.text + "\nA line between two groups says that stories of the one lead to stories of the other; the number says how many ways."
		help_label.visible = false
		_show_played()
		return
	if _grouped:
		_grouped = false
		_clear_board()
		card_keys.clear()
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
		# Saving changes no block, but takes the dots off the parts that were changed.
		if with_flow and not redraw_flow and _unsaved_mark() != _drawn_unsaved: redraw_flow = true
		if redraw_flow:
			_build_flow()
			_settle_cards.call_deferred()
	else:
		_clear_board()
		_flow_drawn = with_flow
		card_keys = keys
		var y_offsets := [60.0, 60.0, 60.0]
		for index in shown.size():
			var row: Dictionary = shown[index]
			var card := GraphNode.new()
			card.name = "story_" + str(index)
			card.custom_minimum_size.x = StoryFlow.WIDTH if with_flow else 270.0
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
	elif not of_group.is_empty(): context_label.text = "The stories of %s · %d cards · double-click one to open it" % [of_group, graph_rows.size()]
	else: context_label.text += " · %d cards" % graph_rows.size()
	if more > 0: context_label.text += " (%d more not drawn: choose a story to see its neighbours)" % more
	if with_flow and flow != null and flow.folded > 0: context_label.text += " · a long story: %d blocks further in are only in the side editor" % flow.folded
	context_label.tooltip_text = context_label.text
	help_label.visible = with_flow
	_show_played()
	Perf.stop("board: lines", timing)

## Takes every card and line off the board.
func _clear_board() -> void:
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
	wires.clear()
	_laid_out = false
	flow = null
	focus_card = StringName()

## The board of all stories of a large pack: a card for each group, with a line
## to each group it leads to. Drawn again only when the pack, the open groups
## or the theme changed.
func _draw_groups(stories: Array) -> void:
	var open: Array = open_groups.keys()
	open.sort()
	var mark := "%d|%d|%s|%s" % [workspace.revision, stories.size(), str(EditorTheme.light), "|".join(open)]
	if _grouped and mark == _groups_mark: return
	_clear_board()
	if not _grouped:
		# Coming from a story: the groups are read from their first, at their own size.
		graph.zoom = 1.0
		graph.scroll_offset = Vector2.ZERO
	_grouped = true
	_groups_mark = mark
	_flow_drawn = false
	card_keys.clear()
	groups = StoryGroups.build(workspace, stories)
	for index in groups.size():
		var card := GraphNode.new()
		card.name = "group_%d" % index
		_build_group(card, groups[index])
		graph.add_child(card)
	for index in groups.size():
		var leads: Array = groups[index].leads
		for at in mini(leads.size(), GROUP_LEADS): graph.connect_node(StringName("group_%d" % index), at, StringName("group_%d" % int(leads[at][0])), 0)
	_place_groups()
	graph.minimap_enabled = groups.size() > 8 and graph.size.x >= 640.0
	_settle_cards.call_deferred()

## A group's card: a button that opens it, its name and how many stories it
## holds; a row with a dot for each group it leads to; open, its stories, each
## a button that opens the story in a tab.
func _build_group(card: GraphNode, group: Dictionary) -> void:
	var open: bool = open_groups.has(group.key)
	var rows: Array = group.rows
	_strip(card)
	card.custom_minimum_size.x = GROUP_WIDTH
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = StoryFlow.HEAD - 2.0
	line.add_theme_constant_override("separation", 4)
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	var fold := Button.new()
	fold.text = "▾" if open else "▸"
	fold.theme_type_variation = "Ghost"
	fold.custom_minimum_size.x = 26.0
	fold.tooltip_text = "Fold the group." if open else "Show the stories of this group."
	fold.pressed.connect(toggle_group.bind(str(group.key)))
	line.add_child(fold)
	var words := Label.new()
	words.text = str(group.title)
	words.clip_text = true
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size", 14)
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(words)
	var count := Label.new()
	count.text = "%d" % rows.size()
	count.theme_type_variation = "MutedLabel"
	count.add_theme_font_size_override("font_size", 12)
	count.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(count)
	var cards := Button.new()
	cards.text = "▦"
	cards.theme_type_variation = "Ghost"
	cards.custom_minimum_size.x = 26.0
	cards.tooltip_text = "Show this group's stories as cards, with the lines between them."
	cards.pressed.connect(show_group.bind(str(group.key)))
	line.add_child(cards)
	var edge := Control.new()
	edge.custom_minimum_size.x = 2.0
	edge.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(edge)
	card.add_child(line)
	card.set_slot(0, int(group.led) > 0, 0, EditorTheme.wire("in"), false, 0, Color.WHITE)
	var leads: Array = group.leads
	card.tooltip_text = "%s: %d stor%s, written in %s.%s\nDouble-click to %s." % [group.title, rows.size(), "y" if rows.size() == 1 else "ies", str(group.key).get_file(), "" if int(group.led) == 0 else "\n%d way%s lead into it from other groups." % [int(group.led), "" if int(group.led) == 1 else "s"], "fold it" if open else "see its stories"]
	for at in mini(leads.size(), GROUP_LEADS):
		var other: Dictionary = groups[int(leads[at][0])]
		_way(card, "→ %s · %d" % [other.title, int(leads[at][1])], "%d way%s of its stories lead%s to stories of %s." % [int(leads[at][1]), "" if int(leads[at][1]) == 1 else "s", "s" if int(leads[at][1]) == 1 else "", other.title], false)
		card.set_slot(at + 1, false, 0, Color.WHITE, true, 0, EditorTheme.wire("link"))
	if leads.size() > GROUP_LEADS:
		var others: PackedStringArray = []
		for at in range(GROUP_LEADS, leads.size()): others.append("%s · %d" % [groups[int(leads[at][0])].title, int(leads[at][1])])
		_way(card, "→ %d more group%s" % [others.size(), "" if others.size() == 1 else "s"], "It also leads to: " + ", ".join(others) + ".", true)
	if open:
		for at in mini(rows.size(), GROUP_ROWS):
			var row: Dictionary = rows[at]
			var story := Button.new()
			story.text = Wording.icon(row.def.type) + " " + Wording.title(row)
			story.theme_type_variation = "Ghost"
			story.alignment = HORIZONTAL_ALIGNMENT_LEFT
			story.clip_text = true
			story.add_theme_font_size_override("font_size", 13)
			story.custom_minimum_size = Vector2(GROUP_WIDTH - 8.0, StoryFlow.ROW)
			story.tooltip_text = Wording.title(row) + " (" + Wording.name(row.def.type) + ")\nClick to open it in a tab of its own."
			story.pressed.connect(open_story.bind(row))
			card.add_child(story)
		if rows.size() > GROUP_ROWS: _way(card, "… and %d more" % (rows.size() - GROUP_ROWS), "A group lists its first %d stories. Find the others in the library on the left." % GROUP_ROWS, true)
	card.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.double_click and click.button_index == MOUSE_BUTTON_LEFT: toggle_group(str(group.key)))

## Shows one group's stories as cards with the lines between them, or the groups again ("").
func show_group(key: String) -> void:
	group_focus = key
	show_everything = true
	refresh()
	if key.is_empty(): return
	# Cards nobody placed yet are put in order, from left to right as the stories lead to each other;
	# with no line between them they stay in the three columns they were dealt into.
	var placed := false
	for name: StringName in graph_rows:
		if positions.has(_row_key(graph_rows[name])): placed = true
	graph.zoom = 1.0
	graph.scroll_offset = Vector2.ZERO
	_tidy_settled = not placed and not graph.get_connection_list().is_empty()

## Opens a folded group, folds an open one.
func toggle_group(key: String) -> void:
	if open_groups.has(key): open_groups.erase(key)
	else: open_groups[key] = true
	_save_layout()
	refresh()

## Stands the groups in columns: first those that lead to each other, from left
## to right as they do; then the groups on their own, filling the board's width.
func _place_groups() -> void:
	var zoom := maxf(graph.zoom, 0.01)
	var wide := graph.size.x / zoom if graph.size.x > 0.0 else 800.0
	var high := graph.size.y / zoom if graph.size.y > 0.0 else 600.0
	var x := 30.0
	for column: Array in StoryGroups.columns(groups):
		var y := 30.0
		for index: int in column:
			var card := graph.get_node_or_null(NodePath("group_%d" % index)) as GraphNode
			if card == null: continue
			var tall := _height(card)
			if y > 30.0 and y + tall > GROUP_COLUMN:
				x += GROUP_WIDTH + 70.0
				y = 30.0
			card.position_offset = Vector2(x, y)
			y += tall + 12.0
		x += GROUP_WIDTH + 70.0
	var alone: Array = StoryGroups.alone(groups)
	if alone.is_empty(): return
	# As many columns as the board has room for, each about as tall as the others and no shorter than the board.
	var fit := maxi(1, int((wide - x - 10.0) / (GROUP_WIDTH + 24.0)))
	var total := 0.0
	for index: int in alone:
		var card := graph.get_node_or_null(NodePath("group_%d" % index)) as GraphNode
		if card != null: total += _height(card) + 12.0
	var limit := maxf(total / fit, high - 70.0)
	var y := 30.0
	for index: int in alone:
		var card := graph.get_node_or_null(NodePath("group_%d" % index)) as GraphNode
		if card == null: continue
		var tall := _height(card)
		if y > 30.0 and y + tall > 30.0 + limit:
			x += GROUP_WIDTH + 24.0
			y = 30.0
		card.position_offset = Vector2(x, y)
		y += tall + 12.0

## Puts a card's content in: beside a story in focus it is one line, with every
## story shown a summary with the dots its links start from.
func _fill_card(card: GraphNode, row: Dictionary, index: int) -> void:
	var d: FscParser.Definition = row.def
	card.title = d.id + (" · " + str(row.script_field).capitalize() if row.has("script_field") else "") + (" · " + d.mode if d.mode != "define" else "")
	if d.type in ["scene", "menu"] and not row.has("script_field") and (not destinations.has(d.id) or d.mode == "define"):
		destinations[d.id] = card.name
	if not _flow_drawn:
		_build_summary(card, row)
		graph_options[card.name] = StoryGraph.choices(row)
		if not card.has_meta("wired"):
			card.set_meta("wired", true)
			card.gui_input.connect(_card_input.bind(card.name))
		return
	graph_options[card.name] = []
	graph_continuations[card.name] = false
	graph_play_links[card.name] = []
	if not card.has_meta("wired"):
		card.set_meta("wired", true)
		card.gui_input.connect(_card_input.bind(card.name))
	if index == 0:
		# The story in focus: its part says what starts it, and its flow follows.
		focus_card = card.name
		_build_start(card, row)
	else: _build_story_part(card, row)

## A double-click on the story's own part opens everything about its content;
## on a card of the board of all stories it opens that story in its tab.
func _card_input(event: InputEvent, name: StringName) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or not click.double_click or click.button_index != MOUSE_BUTTON_LEFT or not graph_rows.has(name): return
	if not _flow_drawn: open_story(graph_rows[name])
	elif name == focus_card: details_requested.emit(graph_rows[name])

## Makes a node of the board a part: no title bar, one line, a thin edge that
## turns to the accent when it is chosen and to red around a problem.
func _strip(card: GraphNode, wrong: bool = false, quiet: bool = false) -> void:
	card.custom_minimum_size.x = StoryFlow.WIDTH
	for child: Node in card.get_titlebar_hbox().get_children(): (child as Control).visible = false
	var none := StyleBoxEmpty.new()
	card.add_theme_stylebox_override("titlebar", none)
	card.add_theme_stylebox_override("titlebar_selected", none)
	card.add_theme_constant_override("separation", 0)
	var plain := EditorTheme.box("raised" if quiet else "surface", "bad" if wrong else "edge", 1, 5)
	var chosen := EditorTheme.box("raised" if quiet else "surface", "accent", 1, 5)
	for style: StyleBoxFlat in ([plain, chosen] if wrong else [chosen]):
		style.set_border_width_all(2)
		style.set_expand_margin_all(1)
	card.add_theme_stylebox_override("panel", plain)
	card.add_theme_stylebox_override("panel_selected", chosen)

## A part's own line: its sign on a band of its kind's colour, its words, how
## many more blocks it holds, a dot while it has changes that are not saved and
## a mark when the check found a problem in it.
func _head(card: GraphNode, look: String, text: String, tip: String, prose: bool = false, more: int = 0, wrong: bool = false, unsaved: bool = false) -> void:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = StoryFlow.HEAD - 2.0
	line.add_theme_constant_override("separation", 7)
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	var band := Label.new()
	band.text = PART_LOOK[look][0]
	band.custom_minimum_size = Vector2(26.0, StoryFlow.HEAD - 2.0)
	band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	band.add_theme_font_size_override("font_size", 13)
	band.add_theme_color_override("font_color", EditorTheme.color("well" if EditorTheme.light else "bg"))
	var fill := StyleBoxFlat.new()
	fill.bg_color = EditorTheme.category_color(PART_LOOK[look][1])
	fill.corner_radius_top_left = 4
	fill.corner_radius_bottom_left = 4
	band.add_theme_stylebox_override("normal", fill)
	band.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(band)
	var words := Label.new()
	words.text = text
	words.clip_text = true
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size", 13)
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	if prose: words.theme_type_variation = "StoryLabel"
	line.add_child(words)
	if more > 0:
		var count := Label.new()
		count.text = "+%d" % more
		count.theme_type_variation = "MutedLabel"
		count.add_theme_font_size_override("font_size", 11)
		count.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(count)
	if unsaved:
		var dot := Label.new()
		dot.text = "●"
		dot.add_theme_font_size_override("font_size", 12)
		dot.add_theme_color_override("font_color", EditorTheme.color("info"))
		dot.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(dot)
	if wrong:
		var mark := Label.new()
		mark.text = "⚠"
		mark.theme_type_variation = "ErrorLabel"
		mark.add_theme_font_size_override("font_size", 13)
		mark.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(mark)
	var edge := Control.new()
	edge.custom_minimum_size.x = 3.0
	edge.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(edge)
	card.add_child(line)
	card.tooltip_text = tip

## A row under a part's own line: one of its ways out, or a line that says more about it.
func _way(card: GraphNode, text: String, tip: String, muted: bool) -> void:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(StoryFlow.WIDTH - 4.0, StoryFlow.ROW)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = 11.0
	pad.content_margin_right = 12.0
	label.add_theme_stylebox_override("normal", pad)
	label.tooltip_text = tip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	if muted: label.theme_type_variation = "MutedLabel"
	card.add_child(label)

## The colour of a way out's dot and line: orange where it can be led elsewhere, blue where it follows from the blocks.
func _way_colour(way: Dictionary) -> Color:
	return EditorTheme.wire("link") if way.get("kind", "") in ["response", "continuation", "play"] else EditorTheme.wire("flow")

## The part of the story in focus: its name, what starts it, and the dot its
## flow leaves from. A story that leads here is named in a row: a click opens it.
func _build_start(card: GraphNode, row: Dictionary) -> void:
	var sentences := StoryFlow.starts(row, workspace)
	var title := Wording.title(row) + (" · " + StoryEditor.story_name(row) if row.has("script_field") else "")
	_strip(card)
	_head(card, "start", title, title + ("" if row.doc.writable else " · read-only") + "\nWhat starts this story: " + "; ".join(sentences) + ".\nDouble-click for everything about this content.")
	card.set_slot(0, false, 0, Color.WHITE, true, 0, EditorTheme.wire("flow"))
	var leading: Dictionary = {}
	for lead: Dictionary in StoryFlow.leads(row, workspace): leading[lead.text] = lead.row
	for sentence: String in sentences:
		_way(card, sentence, sentence + ("\nClick to open that story." if leading.has(sentence) else ""), not leading.has(sentence))
		if not leading.has(sentence): continue
		var link := card.get_child(card.get_child_count() - 1) as Label
		link.mouse_filter = Control.MOUSE_FILTER_STOP
		link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		link.add_theme_color_override("font_color", EditorTheme.color("accent"))
		link.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click == null or click.pressed or click.button_index != MOUSE_BUTTON_LEFT: return
			open_story(leading[sentence]))

## A story the one in focus leads to, as one line: a click opens it.
func _build_story_part(card: GraphNode, row: Dictionary) -> void:
	var title := Wording.title(row) + (" · " + StoryEditor.story_name(row) if row.has("script_field") else "")
	_strip(card, false, true)
	_head(card, "story", title, title + "\nAnother story" + ("" if row.doc.writable else ", in the pack “%s”" % row.pack) + ". Click to open it.")
	card.set_slot(0, true, 0, EditorTheme.wire("in"), false, 0, Color.WHITE)

## Draws the flow of the story in focus: one part for each node of it.
func _build_flow() -> void:
	# The parts chosen stay chosen when the story is drawn again: they are found by their first line.
	var story := _row_key(graph_rows[focus_card]) if graph_rows.has(focus_card) else ""
	var chosen: Array[int] = []
	for child: Node in graph.get_children():
		if child is GraphNode and flow_names.has(child.name):
			if (child as GraphNode).selected and story == _flow_story: chosen.append(int(flow_names[child.name].line))
			graph.remove_child(child)
			child.queue_free()
	_flow_story = story
	flow_names.clear()
	flow = null
	# Lines to the nodes that went must not be read against the ones that come: they are drawn again after this.
	graph.clear_connections()
	wires.clear()
	_laid_out = false
	if focus_card.is_empty() or not graph_rows.has(focus_card): return
	flow = _model if _model != null else StoryFlow.of(graph_rows[focus_card], workspace)
	var unsaved := _unsaved_parts()
	for item: Dictionary in flow.nodes:
		var card := GraphNode.new()
		card.name = str(item.name)
		var wrong := _part_problem(item)
		_strip(card, not wrong.is_empty())
		var said := flow.head(item)
		var look := str(item.kind)
		if look == "run" and item.title == "Actions": look = "actions"
		elif look == "stop" and item.title == "Goes back": look = "back"
		var told: PackedStringArray = []
		if not wrong.is_empty(): told.append("⚠ " + wrong)
		for line: Dictionary in item.rows:
			if told.size() < 8 and not line.get("muted", false): told.append(str(line.tip) if not str(line.get("tip", "")).is_empty() and item.kind == "run" else str(line.text))
		if unsaved.has(str(item.name)): told.append("● Changed since the pack was saved.")
		told.append("Double-click to change it; right-click for more.")
		_head(card, look, str(said.text), "\n".join(told), said.prose, int(said.more), not wrong.is_empty(), unsaved.has(str(item.name)))
		var shown := flow.shown_rows(item)
		var first := flow.port(str(item.name), 0)
		var from_head: bool = not first.is_empty() and item.kind not in ["if", "choices", "fight"]
		card.set_slot(0, true, 0, EditorTheme.wire("flow"), from_head, 0, _way_colour(first))
		for at in shown.size():
			var line: Dictionary = item.rows[shown[at]]
			_way(card, str(line.text), str(line.get("tip", "")), line.get("muted", false))
			card.set_slot(at + 1, false, 0, Color.WHITE, line.has("port"), 0, _way_colour(line.get("port", {})))
		card.gui_input.connect(_part_input.bind(card.name))
		card.position_offset_changed.connect(_part_over.bind(card.name))
		card.dragged.connect(_part_let_go.bind(card.name))
		card.selected = int(item.line) in chosen
		graph.add_child(card)
		flow_names[card.name] = item
	_drawn_problems = _problem_mark()
	_drawn_unsaved = ",".join(unsaved.keys())

## The parts with lines that changed since the pack was saved, by name: every
## part of a story the saved file does not hold yet.
func _unsaved_parts() -> Dictionary:
	var out: Dictionary = {}
	var row: Dictionary = graph_rows.get(focus_card, {})
	if row.is_empty() or flow == null: return out
	var changes := StoryChanges.of(row)
	if not changes.changed: return out
	if changes.fresh:
		for item: Dictionary in flow.nodes:
			if not (item.lines as Array).is_empty(): out[str(item.name)] = true
		return out
	for line: int in changes.lines:
		var name := flow.node_at(line)
		if name.is_empty():
			# A line no part names (inside a response that is folded, a blank line): the part before it.
			var before := -1
			for item: Dictionary in flow.nodes:
				for own: int in item.lines:
					if own <= line and own > before:
						before = own
						name = str(item.name)
		if not name.is_empty(): out[name] = true
	return out

var _drawn_unsaved := ""
func _unsaved_mark() -> String:
	return ",".join(_unsaved_parts().keys())

## The first problem the check found in the lines a part stands for, or "".
func _part_problem(item: Dictionary) -> String:
	var row: Dictionary = graph_rows.get(focus_card, {})
	if row.is_empty(): return ""
	for line: int in item.get("lines", []):
		for diagnostic: Dictionary in workspace.problems_at(row.doc.path, line):
			if diagnostic.severity == "error": return str(diagnostic.message)
	return ""

var _drawn_problems := ""
## The story whose parts are drawn.
var _flow_story := ""

## The problems of the parts on the board, as text: they are drawn again only when it changes.
func _problem_mark() -> String:
	if flow == null: return ""
	var out: PackedStringArray = []
	for item: Dictionary in flow.nodes:
		var wrong := _part_problem(item)
		if not wrong.is_empty(): out.append(str(item.name) + " " + wrong)
	return "\n".join(out)

## The window's check came back: mark the parts it found problems in.
func problems_changed() -> void:
	if not _flow_drawn or flow == null or _problem_mark() == _drawn_problems: return
	_build_flow()
	_place_focus()
	_connect_cards()
	_settle_cards.call_deferred()

## A part of the flow under the pointer: a double-click changes it, a right-click opens its menu.
func _part_input(event: InputEvent, name: StringName) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or not flow_names.has(name): return
	if click.button_index == MOUSE_BUTTON_LEFT and click.double_click: _choose_part(name, "open")
	elif click.button_index == MOUSE_BUTTON_RIGHT: _choose_part(name, "menu")

## Chooses one part alone and asks for something to be done with its blocks.
func _choose_part(name: StringName, what: String) -> void:
	_showing = true
	for child: Node in graph.get_children():
		if child is GraphNode: (child as GraphNode).selected = child.name == name
	_showing = false
	part_requested.emit(what, (flow_names[name].keys as Array).duplicate())

## Asks for something to be done with the blocks of every chosen part, in the story's order.
func _ask_parts(what: String) -> void:
	if flow == null or not _flow_drawn: return
	var keys: Array = []
	for item: Dictionary in flow.nodes:
		var card := graph.get_node_or_null(NodePath(str(item.name))) as GraphNode
		if card != null and card.selected: keys.append_array(item.keys)
	if not keys.is_empty(): part_requested.emit(what, keys)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and bubbles != null: bubbles.mark = {}
	# Back from the game's window: what it played since is read.
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and graph != null and is_visible_in_tree(): read_played()

## Reads what the game played last and draws its way through the story on the board.
func read_played() -> void:
	var fresh: Array = []
	if playtest != null:
		for passage: Dictionary in playtest.played(): fresh.push_front({"path": str(passage.path), "line": int(passage.line)})
	if fresh == _played: return
	_played = fresh
	_show_played()

## The way the game went through the story on the board: {wires, nodes}, or
## nothing when it did not come here, or the file changed since.
func played_way() -> Dictionary:
	var row: Dictionary = graph_rows.get(focus_card, {})
	if row.is_empty() or flow == null or not _flow_drawn or playtest == null or _played.is_empty(): return {}
	var doc: PackDocument = row.doc
	var first: int = row.def.line
	var last := doc.line_at(maxi(doc.block_range(row.def).y - 1, 0))
	# The parts in the order they were played, with "" where the game was elsewhere in between.
	var went: Array[String] = []
	for passage: Dictionary in _played:
		var name := flow.node_at(int(passage.line)) if passage.path == doc.path and int(passage.line) >= first and int(passage.line) <= last else ""
		if went.is_empty() or went[-1] != name: went.append(name)
	if went.all(func(name: String) -> bool: return name.is_empty()) or not playtest.as_played(doc): return {}
	var wires: Array = []
	var nodes: Array = []
	for index in went.size():
		if went[index].is_empty(): continue
		if went[index] not in nodes: nodes.append(went[index])
		var from := went[index - 1] if index > 0 else ""
		# The game came into the story here: by its start, unless what it played before is no longer known.
		if from.is_empty() and index == 0 and not playtest.played_whole: continue
		for wire: Array in _way_between("start" if from.is_empty() else from, went[index]):
			if wire not in wires: wires.append(wire)
	return {"wires": wires, "nodes": nodes}

## The lines that lead from one part to another by the shortest way: [[from, port, to]], with the board's names.
func _way_between(from: String, to: String) -> Array:
	var came: Dictionary = {from: []}
	var queue: Array[String] = [from]
	while not queue.is_empty():
		var at: String = queue.pop_front()
		if (came[at] as Array).size() >= 8: continue
		for link: Dictionary in flow.links:
			if str(link.from) != at or not link.has("to") or came.has(str(link.to)): continue
			var wire := [focus_card if at == "start" else StringName(at), int(link.port), StringName(str(link.to))]
			came[str(link.to)] = (came[at] as Array) + [wire]
			if str(link.to) == to: return came[to]
			queue.append(str(link.to))
	return []

func _show_played() -> void:
	if bubbles == null: return
	var way := played_way()
	played_button.visible = not way.is_empty()
	bubbles.played = way if show_played else {}

## Asked while something is dragged over the board. A library entry can be
## dropped anywhere; a part from the list of parts only in a story that can be
## changed. Where it would land is marked: a line, or the edge of a part.
func _accepts_drop(point: Vector2, data: Variant) -> bool:
	var part := DragPayload.is_part(data)
	if not part and DragPayload.resolve(workspace, data).is_empty(): return false
	var writable: bool = _flow_drawn and flow != null and graph_rows.has(focus_card) and graph_rows[focus_card].doc.writable
	if bubbles != null: bubbles.mark = _mark_at(point) if writable else {}
	return writable or not part

func _mark_at(point: Vector2) -> Dictionary:
	for name: StringName in flow_names:
		var card := graph.get_node_or_null(NodePath(name)) as GraphNode
		if card == null or not card.visible or (flow_names[name].keys as Array).is_empty(): continue
		var rect := Rect2(card.position, card.size * graph.zoom)
		if rect.has_point(point): return {"after": rect}
	var wire := graph.get_closest_connection_at_point(point, 12.0)
	if wire.is_empty() or _place_of_wire(wire.from_node, int(wire.from_port), wire.to_node).is_empty(): return {}
	return {"wire": [wire.from_node, int(wire.from_port), wire.to_node]}

## Where in the story a point of the board is, for what is dropped there:
## {"after": keys} on a part, and on a line {"before": keys} (the part it leads
## to), {"inside": key} (the response, answer or result it leaves), {"start":
## true} or {"end": true}. {} where there is neither.
func place_at(point: Vector2) -> Dictionary:
	if flow == null or not _flow_drawn: return {}
	var keys := part_at(point)
	if not keys.is_empty(): return {"after": keys}
	var wire := graph.get_closest_connection_at_point(point, 12.0)
	if wire.is_empty(): return {}
	return _place_of_wire(wire.from_node, int(wire.from_port), wire.to_node)

func _place_of_wire(from: StringName, port: int, to: StringName) -> Dictionary:
	if flow_names.has(to):
		var keys: Array = flow_names[to].keys
		return {"end": true} if keys.is_empty() else {"before": keys.duplicate()}
	return _place_of_way(from, port, false)

## Where a way out of a part leads: into what it belongs to (`first`: at its
## start, otherwise at its end), or on after the part.
func _place_of_way(from: StringName, port: int, first: bool) -> Dictionary:
	if from == focus_card: return {"start": true}
	if flow == null or not flow_names.has(from): return {}
	var way := flow.way(str(from), port)
	if way.has("part"): return {"into" if first else "inside": str(way.part)}
	var keys: Array = flow_names[from].keys
	return {"end": true} if keys.is_empty() else {"after": keys.duplicate()}

## The line a part lies on with its middle while it is dragged: [from, port, to];
## none when there is no line there, or only one of its own.
func _wire_under(name: StringName) -> Array:
	var card := graph.get_node_or_null(NodePath(name)) as GraphNode
	if card == null or not flow_names.has(name) or (flow_names[name].keys as Array).is_empty(): return []
	var wire := graph.get_closest_connection_at_point(card.position + card.size * graph.zoom * 0.5, 14.0)
	if wire.is_empty() or wire.from_node == name or wire.to_node == name: return []
	if _place_of_wire(wire.from_node, int(wire.from_port), wire.to_node).is_empty(): return []
	return [wire.from_node, int(wire.from_port), wire.to_node]

## A part is being dragged: the line it would be moved into is marked.
func _part_over(name: StringName) -> void:
	if not _laid_out or bubbles == null or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): return
	var card := graph.get_node_or_null(NodePath(name)) as GraphNode
	if card == null or not card.selected: return
	var wire := _wire_under(name)
	bubbles.mark = {"wire": wire} if not wire.is_empty() else {}

## A dragged part was let go. On a line its blocks are moved there; anywhere
## else it goes back to its place, since the board lays the story out.
func _part_let_go(_from: Vector2, _to: Vector2, name: StringName) -> void:
	var wire := _wire_under(name)
	if bubbles != null: bubbles.mark = {}
	var chosen := 0
	for other: StringName in flow_names:
		var card := graph.get_node_or_null(NodePath(other)) as GraphNode
		if card != null and card.selected: chosen += 1
	if not wire.is_empty() and chosen <= 1: part_moved.emit((flow_names[name].keys as Array).duplicate(), _place_of_wire(wire[0], int(wire[1]), wire[2]))
	_place_focus.call_deferred()

## A way out let go over the empty board: the place it leads to is asked for.
func _way_to_empty(from: StringName, port: int, _at: Vector2) -> void:
	if not _flow_drawn: return
	var where := _place_of_way(from, port, true)
	if not where.is_empty(): place_requested.emit(where)

## The blocks of the part of the flow under a point of the board; none where there is no part.
func part_at(point: Vector2) -> Array:
	for name: StringName in flow_names:
		var card := graph.get_node_or_null(NodePath(name)) as GraphNode
		if card != null and card.visible and Rect2(card.position, card.size * graph.zoom).has_point(point): return (flow_names[name].keys as Array).duplicate()
	return []

## How tall a card is drawn.
func _height(card: GraphNode) -> float:
	return maxf(card.size.y, card.get_combined_minimum_size().y)

## Where a card stands and how large it is, in the board's own measure.
func _rect(card: GraphNode) -> Rect2:
	return Rect2(card.position_offset, Vector2(maxf(card.size.x, card.custom_minimum_size.x), _height(card)))

## Puts the story in focus top left with its flow to its right, and each story
## it leads to where the line to it leaves.
func _place_focus() -> void:
	if flow == null or focus_card.is_empty(): return
	var start := graph.get_node_or_null(NodePath(focus_card)) as GraphNode
	if start == null: return
	var measured: Dictionary = {"start": _height(start)}
	for name: StringName in flow_names: measured[str(name)] = _height(graph.get_node(NodePath(name)) as GraphNode)
	for story: String in flow.targets():
		if destinations.has(story): measured["story:" + story] = _height(graph.get_node(NodePath(destinations[story])) as GraphNode)
	# The story's line is broken where the board ends, as text is.
	# At the right the line turns back to the next line, beside the board's scroll bar.
	var room := graph.size.x / maxf(graph.zoom, 0.1) - FLOW_ORIGIN.x - 28.0
	flow.place(measured, maxf(room, StoryFlow.WIDTH * 2.0 + StoryFlow.REACH) if graph.size.x > 100.0 else 0.0)
	_placed_width = graph.size.x
	_put(start, FLOW_ORIGIN)
	for name: StringName in flow_names:
		var item: Dictionary = flow_names[name]
		_put(graph.get_node(NodePath(name)) as GraphNode, FLOW_ORIGIN + Vector2(float(item.x), float(item.y)))
	for story: String in flow.slots:
		var card := graph.get_node_or_null(NodePath(destinations[story])) as GraphNode
		if card != null: _put(card, FLOW_ORIGIN + Vector2(float(flow.slots[story].x), float(flow.slots[story].y)))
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
		var points := _route(a, int(wire[1]), b)
		if points.size() < 2: break
		for index in points.size(): points[index] *= zoom
		return points
	return DropSurface.curve(from, to, graph.connection_lines_curvature)

## How a line of the flow runs, in the board's own measure.
func _route(a: GraphNode, port: int, b: GraphNode) -> PackedVector2Array:
	var out := a.position_offset + a.get_output_port_position(port)
	var into := b.position_offset + b.get_input_port_position(0)
	if into.x > out.x + TURN * 2.0:
		# To the right: straight when level, or out, along the lane before the part, and in.
		if absf(out.y - into.y) <= 3.0: return PackedVector2Array([out, Vector2(into.x, out.y)])
		var lane := maxf(into.x - SIDE_LANE - LANE_STEP * mini(port, LANES), out.x + 8.0)
		var level := _way_under(a, b, out.x, lane, out.y)
		if is_equal_approx(level, out.y): return _rounded([out, Vector2(lane, out.y), Vector2(lane, into.y), into])
		# Something stands in the way: under it, between it and what stands below.
		return _rounded([out, Vector2(out.x + 8.0, out.y), Vector2(out.x + 8.0, level), Vector2(lane, level), Vector2(lane, into.y), into])
	# Back to where the story's next line begins: between the two lines.
	var between := _rect(b).position.y - StoryFlow.LINE_GAP * 0.5
	return _rounded([out, Vector2(out.x + 12.0, out.y), Vector2(out.x + 12.0, between), Vector2(into.x - 14.0, between), Vector2(into.x - 14.0, into.y), into])

## The height a line can run at from `from` to `to` without crossing a part:
## `y` itself, or else just under what stands in its way.
func _way_under(a: GraphNode, b: GraphNode, from: float, to: float, y: float) -> float:
	var across: Array[Rect2] = []
	for child: Node in graph.get_children():
		if child == a or child == b or not (child is GraphNode) or not (child as GraphNode).visible: continue
		var rect := _rect(child as GraphNode)
		if rect.end.x > from + 2.0 and rect.position.x < to - 2.0: across.append(rect)
	var level := y
	var moved := true
	while moved:
		moved = false
		for rect: Rect2 in across:
			if rect.position.y - 5.0 < level and level < rect.end.y + 5.0:
				level = rect.end.y + StoryFlow.GAP * 0.5
				moved = true
	return level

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
	open_story(graph_rows[card.name])

## Draws the lines between the cards again.
func _connect_cards() -> void:
	graph.clear_connections()
	wires.clear()
	if flow != null and _flow_drawn:
		for link: Dictionary in flow.links:
			var from: StringName = focus_card if link.from == "start" else StringName(str(link.from))
			if link.has("to"): _wire(from, int(link.port), StringName(str(link.to)))
			elif destinations.has(link.story): _wire(from, int(link.port), destinations[link.story])
		return
	for from_name: StringName in graph_rows:
		var row: Dictionary = graph_rows[from_name]
		var options: Array = graph_options[from_name]
		for port in options.size():
			var route := StoryGraph.transition(options[port])
			if route.editable and destinations.has(route.target):
				_wire(from_name, port, destinations[route.target])
		var direct := StoryGraph.primary_transition(row)
		var has_continuation: bool = graph_continuations.get(from_name, false)
		if has_continuation and not direct.is_empty() and destinations.has(direct.target):
			_wire(from_name, options.size(), destinations[direct.target])
		var calls: Array = graph_play_links.get(from_name, [])
		for i in calls.size():
			var call_target := StoryGraph.play_target(calls[i])
			if destinations.has(call_target):
				_wire(from_name, options.size() + (1 if has_continuation else 0) + i, destinations[call_target])

## One line on the board.
func _wire(from: StringName, port: int, to: StringName) -> void:
	graph.connect_node(from, port, to, 0)
	if not _flow_drawn: return
	var a := graph.get_node_or_null(NodePath(from)) as GraphNode
	var b := graph.get_node_or_null(NodePath(to)) as GraphNode
	if a != null and b != null: wires.append([a, port, b])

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
	elif _grouped: _place_groups()
	elif _tidy_settled:
		_tidy_settled = false
		tidy()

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
	if _flow_drawn and flow != null:
		# One-line parts are read at their own size. The small overview helps when the flow is larger than the board.
		graph.zoom = 1.0
		graph.minimap_enabled = graph.size.x >= 640.0 and (flow.right + FLOW_ORIGIN.x * 2.0 > graph.size.x or flow.bottom + FLOW_ORIGIN.y * 2.0 > graph.size.y)
		graph.scroll_offset = Vector2.ZERO
		if absf(graph.size.x - _placed_width) > 8.0: _place_focus()
		if bubbles != null: bubbles.hurry()
		return
	var target := Vector2.ZERO
	graph.minimap_enabled = graph_rows.size() > 8 and graph.size.x >= 640.0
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
		if story_tabs != null: story_tabs.restore([])
		open_groups.clear()
		return
	var open: Variant = config.get_value("tabs", "open", [])
	if story_tabs != null: story_tabs.restore(open if open is Array else [])
	open_groups.clear()
	var unfolded: Variant = config.get_value("groups", "open", [])
	if unfolded is Array:
		for key: Variant in unfolded: open_groups[str(key)] = true
	for key: String in (config.get_section_keys("nodes") if config.has_section("nodes") else PackedStringArray()):
		var value: Variant = config.get_value("nodes", key)
		if value is Vector2:
			positions[key] = value

func _moved(_from: Vector2, to: Vector2, key: String) -> void:
	# Around a story in focus the cards are placed by the board: only the board of all stories keeps where they were put.
	if _flow_drawn: return
	positions[key] = to
	_save_layout()

func _save_layout() -> void:
	if workspace == null or workspace.target != layout_target: return
	var folder := OS.get_user_data_dir().path_join("layouts")
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		problem.emit("Could not save the story board layout.")
		return
	var config := ConfigFile.new()
	for node_key: String in positions:
		config.set_value("nodes", node_key, positions[node_key])
	if story_tabs != null: config.set_value("tabs", "open", story_tabs.remembered())
	if not open_groups.is_empty(): config.set_value("groups", "open", open_groups.keys())
	if config.save(_layout_path()) != OK:
		problem.emit("Could not save the story board layout.")

## A summary card: what the story is, how it starts, and where it leads.
## The blocks themselves are read and changed in the side editor.
func _build_summary(card: GraphNode, row: Dictionary) -> void:
	var d: FscParser.Definition = row.def
	card.title = Wording.title(row) + (" · " + StoryEditor.story_name(row) if row.has("script_field") else "")
	card.tooltip_text = "Click to see its blocks in the side editor, double-click to open it in a tab of its own. Drag a response's dot to another story to connect them."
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
	if graph != null:
		graph.scroll_offset = Vector2.ZERO
		refresh()

## Shows a story on the board, in its tab: a story of its own, or one of a content's stories.
func open_story(row: Dictionary) -> void:
	if row.is_empty(): return
	if row.has("script_field"): focus_script(row, str(row.script_field))
	else: focus_definition(row)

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
	if _flow_drawn:
		problem.emit("Open that story to change where it leads.")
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

func _open_image_picker(row: Dictionary, node: Dictionary) -> void:
	_open_picker(row, {}, "image")
	picker_passage = node
