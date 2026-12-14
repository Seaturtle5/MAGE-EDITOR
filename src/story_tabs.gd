class_name StoryTabs
extends HBoxContainer
## The open stories, as tabs above the board: "All stories" first, then a tab
## for each story that was opened, with a dot while it has changes that are not
## saved. Closing a tab closes only the tab: the story and its changes stay in
## the pack.

## A story's tab was chosen: the story as the pack holds it now.
signal story_chosen(row: Dictionary)
## "All stories" was chosen.
signal all_chosen
## A tab was opened, closed or moved: the board remembers the open stories.
signal list_changed

## More open stories than this and the one looked at longest ago gives up its tab.
const MOST := 12

var workspace: PackWorkspace
var all_button: Button
var bar: TabBar
var menu: PopupMenu
var _menu_tab := -1
var _used := 0
var _quiet := false
## The dot of a story with unsaved changes, in the theme's colour.
var _dot: Texture2D
var _dot_light := false
## The tab that is shown, or -1 with all stories.
var _shown := -1

## The most a tab's name takes, and what it takes when the board is narrow (the lists
## open in a small window): the row never asks for more width than the board has.
const TAB_WIDE := 170
const TAB_NARROW := 110
const NARROW := 420.0

func _ready() -> void:
	add_theme_constant_override("separation", 4)
	resized.connect(_fit)
	all_button = Button.new()
	all_button.text = "All stories"
	all_button.toggle_mode = true
	all_button.button_pressed = true
	all_button.tooltip_text = "Every story as a card. A story you open gets a tab of its own beside this one."
	all_button.pressed.connect(func() -> void:
		show_all()
		all_chosen.emit())
	add_child(all_button)
	bar = TabBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.clip_tabs = true
	bar.scrolling_enabled = true
	bar.max_tab_width = TAB_WIDE
	bar.deselect_enabled = true
	bar.select_with_rmb = false
	bar.drag_to_rearrange_enabled = true
	bar.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ALWAYS
	bar.tab_changed.connect(_chosen)
	bar.tab_close_pressed.connect(close)
	bar.active_tab_rearranged.connect(func(_to: int) -> void: list_changed.emit())
	bar.tab_rmb_clicked.connect(_ask)
	bar.gui_input.connect(_bar_input)
	add_child(bar)
	menu = PopupMenu.new()
	menu.add_item("Close", 0)
	menu.set_item_accelerator(0, KEY_MASK_CTRL | KEY_W)
	menu.add_item("Close the others", 1)
	menu.add_item("Close all", 2)
	menu.id_pressed.connect(_menu_chosen)
	add_child(menu)

func _fit() -> void:
	var most := TAB_WIDE if size.x >= NARROW else TAB_NARROW
	if bar.max_tab_width != most: bar.max_tab_width = most

## What says which story a tab is: where it is written and what it is called there.
static func key_of(entry: Dictionary) -> String:
	return "%s|%s|%s|%s|%d|%s" % [entry.path, entry.type, entry.id, entry.mode, int(entry.ordinal), entry.field]

static func entry_of(row: Dictionary) -> Dictionary:
	return {"path": str(row.doc.path), "type": str(row.def.type), "id": str(row.def.id), "mode": str(row.def.mode), "ordinal": int(row.get("ordinal", 0)), "field": str(row.get("script_field", "")), "title": "", "used": 0}

## The story of a tab as the pack holds it now, or nothing when it is not there.
func row_of(entry: Dictionary) -> Dictionary:
	if workspace == null: return {}
	var row := workspace.find_row(entry.path, entry.type, entry.id, entry.mode, entry.ordinal)
	if row.is_empty() or str(entry.field).is_empty(): return row
	row = row.duplicate()
	row.script_field = entry.field
	return row

func count() -> int:
	return bar.tab_count if bar != null else 0

func entry(index: int) -> Dictionary:
	return bar.get_tab_metadata(index)

## The tab of a story, or -1.
func find(row: Dictionary) -> int:
	var key := key_of(entry_of(row))
	for index in count():
		if key_of(entry(index)) == key: return index
	return -1

## The story the board shows: its tab is chosen, and made when it has none.
func show_story(row: Dictionary) -> void:
	var index := find(row)
	var made := index < 0
	if made:
		_make_room()
		_quiet = true
		bar.add_tab("")
		_quiet = false
		index = bar.tab_count - 1
		bar.set_tab_metadata(index, entry_of(row))
	_used += 1
	entry(index).used = _used
	_label(index, row)
	_quiet = true
	bar.current_tab = index
	bar.ensure_tab_visible(index)
	_quiet = false
	_shown = index
	all_button.set_pressed_no_signal(false)
	if made: list_changed.emit()

## The board shows every story: no story's tab is chosen.
func show_all() -> void:
	_quiet = true
	bar.current_tab = -1
	_quiet = false
	_shown = -1
	all_button.set_pressed_no_signal(true)

## Names and dots as the pack is now. The tab of a story that is no longer in its file goes.
func refresh() -> void:
	if workspace == null or bar == null: return
	var gone := false
	for index in range(count() - 1, -1, -1):
		var row := row_of(entry(index))
		if not row.is_empty(): _label(index, row)
		elif workspace.documents.has(entry(index).path):
			_quiet = true
			bar.remove_tab(index)
			_quiet = false
			gone = true
	if gone:
		_names()
		list_changed.emit()

## A tab's name, tip and dot. A content's story is named by its content alone,
## unless two open stories would then read the same.
func _label(index: int, row: Dictionary) -> void:
	var one := entry(index)
	var whole := Wording.title(row) + (" · " + StoryEditor.story_name(row) if row.has("script_field") else "")
	one.title = Wording.title(row)
	one.whole = whole
	one.unsaved = StoryChanges.of(row).changed
	var tip := "%s › %s%s%s" % [row.pack, whole, "" if row.doc.writable else " · read-only", "\nIt has changes that are not saved." if one.unsaved else ""]
	if bar.get_tab_tooltip(index) != tip: bar.set_tab_tooltip(index, tip)
	_names()

func _names() -> void:
	var times: Dictionary = {}
	for index in count(): times[entry(index).title] = int(times.get(entry(index).title, 0)) + 1
	if _dot == null or _dot_light != EditorTheme.light:
		_dot_light = EditorTheme.light
		_dot = EditorTheme.mark('<circle cx="8" cy="8" r="5" fill="#%s"/>' % EditorTheme.color("info").to_html(false), 12)
	for index in count():
		var one := entry(index)
		var shown: String = one.get("whole", one.title) if int(times[one.title]) > 1 else one.title
		if bar.get_tab_title(index) != shown: bar.set_tab_title(index, shown)
		var dot: Texture2D = _dot if one.get("unsaved", false) else null
		if bar.get_tab_icon(index) != dot: bar.set_tab_icon(index, dot)

## Whether a tab carries the dot of changes that are not saved.
func unsaved(index: int) -> bool:
	return index >= 0 and index < count() and bar.get_tab_icon(index) != null

## With the most tabs open, the one looked at longest ago goes: one without unsaved changes, if there is one.
func _make_room() -> void:
	if count() < MOST: return
	var oldest := -1
	var saved_only := false
	for index in count():
		if index == bar.current_tab: continue
		var row := row_of(entry(index))
		var saved: bool = row.is_empty() or not StoryChanges.of(row).changed
		if oldest < 0 or (saved and not saved_only) or (saved == saved_only and int(entry(index).used) < int(entry(oldest).used)):
			oldest = index
			saved_only = saved
	if oldest < 0: return
	_quiet = true
	bar.remove_tab(oldest)
	_quiet = false

func _chosen(index: int) -> void:
	if _quiet or index >= count(): return
	if index < 0:
		# A click on the tab that is shown lets go of it: it stays chosen.
		_quiet = true
		if _shown >= 0 and _shown < count(): bar.current_tab = _shown
		_quiet = false
		return
	_shown = index
	var row := row_of(entry(index))
	if row.is_empty():
		# Its file is not read yet, or the story went: the tab cannot show it.
		close(index)
		return
	all_button.set_pressed_no_signal(false)
	story_chosen.emit(row)

## Closes a tab. When it was the one shown, the tab beside it is shown, or all stories.
func close(index: int) -> void:
	if index < 0 or index >= count(): return
	var shown := index == bar.current_tab
	_quiet = true
	bar.remove_tab(index)
	if shown: bar.current_tab = -1
	_quiet = false
	_names()
	list_changed.emit()
	if not shown: return
	var next := mini(index, count() - 1)
	while next >= 0:
		var row := row_of(entry(next))
		if not row.is_empty():
			story_chosen.emit(row)
			return
		next -= 1
	show_all()
	all_chosen.emit()

## Closes the tab shown (Ctrl+W).
func close_shown() -> bool:
	if bar.current_tab < 0: return false
	close(bar.current_tab)
	return true

func _ask(index: int) -> void:
	_menu_tab = index
	menu.set_item_disabled(1, count() < 2)
	menu.position = Vector2i(get_screen_position() + get_local_mouse_position())
	menu.reset_size()
	menu.popup()

func _menu_chosen(id: int) -> void:
	if id == 0:
		close(_menu_tab)
		return
	var keep: Dictionary = entry(_menu_tab) if id == 1 and _menu_tab >= 0 and _menu_tab < count() else {}
	var shown: Dictionary = entry(bar.current_tab) if bar.current_tab >= 0 else {}
	_quiet = true
	for index in range(count() - 1, -1, -1):
		if keep.is_empty() or key_of(entry(index)) != key_of(keep): bar.remove_tab(index)
	if count() == 0 or (not shown.is_empty() and (keep.is_empty() or key_of(shown) != key_of(keep))): bar.current_tab = -1
	_quiet = false
	_names()
	list_changed.emit()
	if count() == 0:
		show_all()
		if not shown.is_empty(): all_chosen.emit()
	elif not shown.is_empty() and key_of(shown) != key_of(keep):
		# The story shown lost its tab: the one that was kept is shown.
		var row := row_of(keep)
		if not row.is_empty(): story_chosen.emit(row)

## The wheel button closes the tab under it, as in a browser.
func _bar_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_MIDDLE: return
	var index := bar.get_tab_idx_at_point(click.position)
	if index >= 0: close(index)

## The open stories, to remember them: what `restore` takes back.
func remembered() -> Array:
	var out: Array = []
	for index in count():
		var one := entry(index)
		out.append([one.path, one.type, one.id, one.mode, one.ordinal, one.field, one.title])
	return out

## Opens the tabs remembered for a pack. Their stories are looked up when a tab is chosen.
func restore(list: Array) -> void:
	_quiet = true
	bar.clear_tabs()
	for item: Variant in list:
		if not item is Array or (item as Array).size() < 7 or count() >= MOST: continue
		bar.add_tab(str(item[6]))
		bar.set_tab_metadata(bar.tab_count - 1, {"path": str(item[0]), "type": str(item[1]), "id": str(item[2]), "mode": str(item[3]), "ordinal": int(item[4]), "field": str(item[5]), "title": str(item[6]), "used": 0})
	_names()
	bar.current_tab = -1
	_quiet = false
	all_button.set_pressed_no_signal(true)
