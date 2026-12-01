class_name GameBuildDialog
extends ConfirmationDialog
## Pack › Build the game…: the game's name and version, the packs that go into
## it, the engine it is built with and the systems it is made for, what else
## goes with it, and the folder it is made in. The game is built on a thread
## (the engine checks every pack) while a bar shows how far it is; then the
## dialog says how it went. What was chosen is remembered for the next build.

## A problem of the content was chosen in the list of what stopped the build.
signal problem_chosen(path: String, line: int)
## The page of the pack was asked for (to set the game's icon there).
signal pack_page_wanted

var workspace: PackWorkspace
## Set by the window: writes the version into the game's pack and saves, and
## returns what went wrong or nothing. Without it the version is only shown.
var keep_version: Callable
var name_box: LineEdit
var version_box: LineEdit
var filter_box: LineEdit
var packs_box: VBoxContainer
var pack_boxes: Dictionary = {}  ## pack folder -> CheckBox
var pack_names: Dictionary = {}  ## pack folder -> its name
var packs_count: Label
var packs_note: Label
var add_missing: Button
var engine_picker: OptionButton
var engines: Array = []  ## the folders the picker offers; "" is the editor's own
var system_boxes: Dictionary = {}  ## system -> CheckBox
var systems_label: Label
var out_box: LineEdit
var zip_box: CheckBox
var keep_box: CheckBox
var start_box: CheckBox
var extras_box: HFlowContainer
var extras: Array = []  ## files to put beside the game
var icon_label: Label
var icon_path := ""
var bar: ProgressBar
var note: Label
var folder_dialog: FileDialog
var engine_dialog: FileDialog
var extras_dialog: FileDialog
var done: AcceptDialog
var done_words: Label
var done_problems: ItemList
var start_button: Button
var open_button: Button
var result: Dictionary = {}
var infos: Dictionary = {}  ## pack folder -> {id, requires}
var needed: Array = []
var progress: GameBuild.Progress
var _thread: Thread
var _filling := false

const WIDTH := 880
const HALF := 424

func _init() -> void:
	title = "Build the game"
	ok_button_text = "Build"
	dialog_hide_on_ok = false
	var form := VBoxContainer.new()
	form.custom_minimum_size = Vector2(WIDTH, 0)
	form.add_theme_constant_override("separation", 8)
	add_child(form)
	form.add_child(_words("Makes the finished game: the game's program with one content file, and an archive for each system to hand out. Players cannot open the content file to read or change the game.", WIDTH))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	form.add_child(columns)
	var left := _column()
	var right := _column()
	columns.add_child(left)
	columns.add_child(right)
	# Left: what the game is.
	left.add_child(_heading("The game"))
	var name_row := HBoxContainer.new()
	name_box = LineEdit.new()
	name_box.placeholder_text = "The name of the program and its folder"
	name_box.tooltip_text = "The game's name: its program, its folder and its archives carry it."
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(name_box)
	var version_label := Label.new()
	version_label.text = "Version"
	name_row.add_child(version_label)
	version_box = LineEdit.new()
	version_box.custom_minimum_size.x = 90
	version_box.tooltip_text = "The game's version, kept in its pack. Change it here for this build and the pack is saved with it."
	name_row.add_child(version_box)
	left.add_child(name_row)
	var packs_head := HBoxContainer.new()
	var packs_heading := _heading("Packs in the game")
	packs_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	packs_head.add_child(packs_heading)
	packs_count = _small("")
	packs_head.add_child(packs_count)
	left.add_child(packs_head)
	var tools := HBoxContainer.new()
	filter_box = LineEdit.new()
	filter_box.placeholder_text = "Find a pack…"
	filter_box.clear_button_enabled = true
	filter_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	filter_box.text_changed.connect(func(_text: String) -> void: _filter())
	tools.add_child(filter_box)
	tools.add_child(_tool("All", "Tick every pack shown.", func() -> void: _tick_shown(true)))
	tools.add_child(_tool("None", "Untick every pack shown (your own pack stays).", func() -> void: _tick_shown(false)))
	tools.add_child(_tool("Needed", "Tick only your pack and the packs it needs.", _tick_needed))
	left.add_child(tools)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 190
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	packs_box = VBoxContainer.new()
	packs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	packs_box.add_theme_constant_override("separation", 0)
	scroll.add_child(packs_box)
	left.add_child(scroll)
	var missing_row := HBoxContainer.new()
	packs_note = _small("")
	packs_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	packs_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	packs_note.custom_minimum_size.x = HALF - 130
	missing_row.add_child(packs_note)
	add_missing = _tool("Add them", "Tick the packs that are needed and not chosen.", _tick_missing)
	missing_row.add_child(add_missing)
	left.add_child(missing_row)
	# Right: what it is made for, with what, and where.
	right.add_child(_heading("Made for"))
	var engine_row := HBoxContainer.new()
	var engine_label := Label.new()
	engine_label.text = "Engine"
	engine_row.add_child(engine_label)
	engine_picker = OptionButton.new()
	engine_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	engine_picker.clip_text = true
	engine_picker.tooltip_text = "The MAGE engine the game is built with: the one beside the editor, or another version in a folder of its own."
	engine_picker.item_selected.connect(func(_index: int) -> void: _engine_changed())
	engine_row.add_child(engine_picker)
	engine_row.add_child(_tool("Another…", "Choose the folder of another MAGE engine.", func() -> void: engine_dialog.popup_centered_ratio(0.7)))
	right.add_child(engine_row)
	var systems := HFlowContainer.new()
	systems.add_theme_constant_override("h_separation", 14)
	for system: String in GameBuild.SYSTEMS:
		var box := CheckBox.new()
		box.text = "The web" if system == GameBuild.WEB else system
		box.toggled.connect(func(_on: bool) -> void: _systems_changed())
		systems.add_child(box)
		system_boxes[system] = box
	right.add_child(systems)
	systems_label = _small("")
	systems_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	systems_label.custom_minimum_size.x = HALF
	right.add_child(systems_label)
	right.add_child(_gap())
	right.add_child(_heading("With it"))
	zip_box = CheckBox.new()
	zip_box.text = "An archive for each system, ready to hand out"
	zip_box.tooltip_text = "A zip for Windows, Linux and the web. (The Mac app and the Android app are always one file each.)"
	zip_box.toggled.connect(func(on: bool) -> void:
		keep_box.disabled = not on
		if not on: keep_box.button_pressed = true)
	right.add_child(zip_box)
	keep_box = CheckBox.new()
	keep_box.text = "Keep the game's folder too, to start the game from"
	keep_box.tooltip_text = "Off: only the archives are left when the build is done."
	keep_box.toggled.connect(func(_on: bool) -> void: _systems_changed())
	right.add_child(keep_box)
	start_box = CheckBox.new()
	start_box.text = "Start the game when it is built"
	right.add_child(start_box)
	var extras_row := HBoxContainer.new()
	var extras_label := Label.new()
	extras_label.text = "Files beside the game"
	extras_label.tooltip_text = "A licence, a manual, a list of changes: files put next to the game's program and into its archives."
	extras_label.mouse_filter = Control.MOUSE_FILTER_STOP
	extras_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	extras_row.add_child(extras_label)
	extras_row.add_child(_tool("Add files…", "Choose files to put next to the game's program.", func() -> void: extras_dialog.popup_centered_ratio(0.7)))
	right.add_child(extras_row)
	extras_box = HFlowContainer.new()
	right.add_child(extras_box)
	var icon_row := HBoxContainer.new()
	icon_label = _small("")
	icon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	icon_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon_label.custom_minimum_size.x = HALF - 150
	icon_row.add_child(icon_label)
	icon_row.add_child(_tool("Pack's page", "Close this and open your pack's page, where the game's icon, title and logo are set.", func() -> void:
		hide()
		pack_page_wanted.emit()))
	right.add_child(icon_row)
	right.add_child(_gap())
	right.add_child(_heading("Where"))
	var row := HBoxContainer.new()
	out_box = LineEdit.new()
	out_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out_box.tooltip_text = "The game's folder and its archives are made inside this folder, under the game's name."
	row.add_child(out_box)
	row.add_child(_tool("Choose…", "Choose the folder to build the game in.", func() -> void:
		folder_dialog.current_dir = out_box.text
		folder_dialog.popup_centered_ratio(0.7)))
	right.add_child(row)
	bar = ProgressBar.new()
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.visible = false
	form.add_child(bar)
	note = _words("", WIDTH)
	form.add_child(note)
	folder_dialog = _folder_dialog("Choose the folder to build the game in")
	folder_dialog.dir_selected.connect(func(path: String) -> void: out_box.text = path)
	engine_dialog = _folder_dialog("Choose the folder of a MAGE engine")
	engine_dialog.dir_selected.connect(_engine_chosen)
	extras_dialog = FileDialog.new()
	extras_dialog.access = FileDialog.ACCESS_FILESYSTEM
	extras_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	extras_dialog.title = "Choose files to put beside the game"
	extras_dialog.files_selected.connect(func(paths: PackedStringArray) -> void:
		for path: String in paths:
			if path not in extras: extras.append(path)
		_fill_extras())
	add_child(extras_dialog)
	_build_done()
	get_ok_button().theme_type_variation = "PrimaryButton"
	confirmed.connect(start)
	canceled.connect(stop)

func _column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = HALF
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	return column

func _folder_dialog(named: String) -> FileDialog:
	var chooser := FileDialog.new()
	chooser.access = FileDialog.ACCESS_FILESYSTEM
	chooser.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	chooser.title = named
	add_child(chooser)
	return chooser

## The window that says how the build went: what was made, or the problems
## that stopped it, each of which opens where it is.
func _build_done() -> void:
	done = AcceptDialog.new()
	done.get_ok_button().text = "Close"
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 620
	done.add_child(body)
	done_words = _words("", 620)
	body.add_child(done_words)
	done_problems = ItemList.new()
	done_problems.custom_minimum_size.y = 220
	done_problems.tooltip_text = "Double-click a problem to open it."
	done_problems.item_activated.connect(func(index: int) -> void:
		var problem: Variant = done_problems.get_item_metadata(index)
		if problem is Dictionary and not str(problem.get("path", "")).is_empty():
			done.hide()
			hide()
			problem_chosen.emit(str(problem.path), int(problem.get("line", 0))))
	body.add_child(done_problems)
	open_button = done.add_button("Open the folder", true, "open")
	start_button = done.add_button("Start the game", true, "start")
	done.custom_action.connect(func(action: StringName) -> void:
		if action == &"open" and not str(result.get("folder", "")).is_empty(): OS.shell_open(str(result.folder))
		elif action == &"start": start_game())
	add_child(done)

func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 12)
	label.modulate.a = 0.7
	return label

func _gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	return gap

func _small(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	label.modulate.a = 0.8
	return label

func _words(text: String, width: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = width  # a wrapping label needs its width to know its height
	return label

func _tool(text: String, tip: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(pressed)
	return button

## A field of a pack's own definition (its title, its name), read as the editor has it now.
func pack_field(folder: String, key: String) -> String:
	var path := folder.path_join("pack.fsc")
	var text: String = str(workspace.documents[path].text) if workspace.documents.has(path) else FileAccess.get_file_as_string(path)
	for definition: FscParser.Definition in FscParser.parse(text, path).definitions:
		if definition.type == "pack" and definition.fields.has(key): return str(definition.fields[key].value).strip_edges()
	return ""

## The pack that is the game among the loaded packs: the one with a title
## (the last such, as the engine has it), else the working pack.
func game_pack() -> String:
	var found := workspace.target
	for folder: String in workspace.pack_paths:
		if not pack_field(folder, "title").is_empty(): found = folder
	return found

## The game's name as the pack gives it: its title, else its name.
func game_name() -> String:
	var named := pack_field(game_pack(), "title")
	if named.is_empty(): named = pack_field(workspace.target, "name")
	return named if not named.is_empty() else workspace.target.get_file()

## What is remembered for this pack from the last build.
func _remembered(key: String, fallback: Variant) -> Variant:
	return EditorPrefs.read("build", key + ":" + str(workspace.manifest(workspace.target).get("id", "")), fallback)

func _remember(key: String, value: Variant) -> void:
	EditorPrefs.write("build", key + ":" + str(workspace.manifest(workspace.target).get("id", "")), value)

## Opens the dialog for the workspace's pack.
func open(for_workspace: PackWorkspace) -> void:
	workspace = for_workspace
	result = {}
	_filling = true
	name_box.text = str(_remembered("name", GameBuild.safe_name(game_name())))
	version_box.text = pack_field(game_pack(), "version")
	version_box.editable = keep_version.is_valid() and game_pack() == workspace.target
	version_box.tooltip_text = "The game's version, kept in its pack. Change it here for this build and the pack is saved with it." if version_box.editable else "The game's version, as its pack has it. It is another pack's, so it is changed there."
	for child in packs_box.get_children(): child.queue_free()
	pack_boxes.clear()
	pack_names.clear()
	infos.clear()
	for folder: String in workspace.pack_paths: infos[folder] = workspace.manifest(folder)
	needed = GameBuild.needed(workspace.target, infos)
	var by_id: Dictionary = {}
	for folder: String in infos: by_id[str(infos[folder].get("id", ""))] = folder
	var before: Array = _remembered("packs", [])
	var chosen: Array = needed.duplicate()
	for id: String in before:
		if by_id.has(id) and by_id[id] not in chosen: chosen.append(by_id[id])
	# Your pack first, then what it needs, then the others by name.
	var order: Array = Array(workspace.pack_paths).duplicate()
	for folder: String in order:
		var named := pack_field(folder, "name")
		pack_names[folder] = named if not named.is_empty() else folder.get_file()
	order.sort_custom(func(a: String, b: String) -> bool:
		var rank_a := 0 if a == workspace.target else 1 if a in needed else 2
		var rank_b := 0 if b == workspace.target else 1 if b in needed else 2
		return rank_a < rank_b if rank_a != rank_b else str(pack_names[a]).naturalnocasecmp_to(str(pack_names[b])) < 0)
	for folder: String in order:
		var box := CheckBox.new()
		box.text = str(pack_names[folder]) + ("   · your pack" if folder == workspace.target else "   · your pack needs it" if folder in needed else "")
		box.button_pressed = folder in chosen
		box.disabled = folder == workspace.target
		box.tooltip_text = folder
		box.toggled.connect(_pack_toggled.bind(folder))
		packs_box.add_child(box)
		pack_boxes[folder] = box
	filter_box.text = ""
	filter_box.visible = pack_boxes.size() > 8
	_fill_engines(str(EditorPrefs.read("build", "engine", "")))
	zip_box.button_pressed = bool(EditorPrefs.read("build", "zip", true))
	keep_box.button_pressed = bool(EditorPrefs.read("build", "keep", true)) or not zip_box.button_pressed
	keep_box.disabled = not zip_box.button_pressed
	start_box.button_pressed = bool(EditorPrefs.read("build", "start", false))
	extras.assign((_remembered("extras", []) as Array).filter(func(path: String) -> bool: return FileAccess.file_exists(path)))
	_fill_extras()
	var icon := pack_field(game_pack(), "icon")
	icon_path = workspace.preview_content().image_file(icon) if not icon.is_empty() else ""
	if icon.is_empty(): icon_label.text = "Icon: the engine's. To give the game its own, choose a picture under “The game's icon” on your pack's page."
	elif icon_path.is_empty(): icon_label.text = "Icon: the picture \"%s\" was not found, so the game gets the engine's icon." % icon
	else: icon_label.text = "Icon: the picture \"%s\", from your pack's page." % icon
	if out_box.text.is_empty(): out_box.text = str(EditorPrefs.read("build", "folder", OS.get_executable_path().get_base_dir().path_join("games")))
	_filling = false
	_engine_changed()
	_packs_changed()
	note.text = ""
	bar.visible = false
	_working(false)
	reset_size()
	popup_centered()
	name_box.grab_focus()

# --- Packs ---------------------------------------------------------------------

## Ticking a pack ticks the packs it needs as well.
func _pack_toggled(on: bool, folder: String) -> void:
	if _filling: return
	if on:
		_filling = true
		for other: String in GameBuild.needed(folder, infos):
			if pack_boxes.has(other): (pack_boxes[other] as CheckBox).button_pressed = true
		_filling = false
	_packs_changed()

func _filter() -> void:
	var words := filter_box.text.strip_edges().to_lower()
	for folder: String in pack_boxes:
		(pack_boxes[folder] as CheckBox).visible = words.is_empty() or words in str(pack_names[folder]).to_lower() or words in folder.get_file().to_lower()

func _tick_shown(on: bool) -> void:
	_filling = true
	for folder: String in pack_boxes:
		var box: CheckBox = pack_boxes[folder]
		if box.visible and not box.disabled: box.button_pressed = on
	if on:
		# What the ticked packs need comes along, shown or not.
		for folder: String in chosen_packs():
			for other: String in GameBuild.needed(folder, infos):
				if pack_boxes.has(other): (pack_boxes[other] as CheckBox).button_pressed = true
	_filling = false
	_packs_changed()

func _tick_needed() -> void:
	_filling = true
	for folder: String in pack_boxes: (pack_boxes[folder] as CheckBox).button_pressed = folder in needed
	_filling = false
	_packs_changed()

func _tick_missing() -> void:
	_filling = true
	for round in pack_boxes.size():
		var lacking := GameBuild.missing(chosen_packs(), infos)
		if lacking.is_empty(): break
		for entry: Dictionary in lacking: (pack_boxes[entry.needs] as CheckBox).button_pressed = true
	_filling = false
	_packs_changed()

## The count of chosen packs, and whether one of them needs a pack that is not chosen.
func _packs_changed() -> void:
	var chosen := chosen_packs()
	packs_count.text = "%d of %d chosen" % [chosen.size(), pack_boxes.size()]
	var lacking := GameBuild.missing(chosen, infos)
	add_missing.visible = not lacking.is_empty()
	if lacking.is_empty(): packs_note.text = ""
	else:
		var first: Dictionary = lacking[0]
		packs_note.text = "⚠ %s needs %s, which is not chosen%s." % [pack_names[first.pack], pack_names[first.needs], "" if lacking.size() == 1 else " (and %d more like it)" % (lacking.size() - 1)]

## The packs chosen, the working pack first.
func chosen_packs() -> Array:
	var out: Array = []
	for folder: String in workspace.pack_paths:
		if pack_boxes.has(folder) and (pack_boxes[folder] as CheckBox).button_pressed: out.append(folder)
	return out

# --- Engines and systems -------------------------------------------------------

## The engines to choose from: the editor's own, and the folders used before.
func _fill_engines(chosen: String) -> void:
	engines = [""]
	for folder: String in EditorPrefs.read("build", "engines", []):
		if folder not in engines and DirAccess.dir_exists_absolute(folder) and not GameBuild.engine_programs(folder).is_empty(): engines.append(folder)
	if not chosen.is_empty() and chosen not in engines and not GameBuild.engine_programs(chosen).is_empty(): engines.append(chosen)
	engine_picker.clear()
	for folder: String in engines:
		var found: Array = GameBuild.SYSTEMS.filter(func(system: String) -> bool: return GameBuild.programs(folder).has(system))
		engine_picker.add_item("%s  ·  %s" % ["Beside the editor" if folder.is_empty() else folder.get_file(), GameBuild.systems_words(found) if not found.is_empty() else "none found"])
		engine_picker.set_item_tooltip(engine_picker.item_count - 1, OS.get_executable_path().get_base_dir() if folder.is_empty() else folder)
	engine_picker.select(maxi(0, engines.find(chosen)))

func _engine_chosen(folder: String) -> void:
	if GameBuild.engine_programs(folder).is_empty():
		note.text = "No MAGE engine was found in %s. Its files are called %s." % [folder, ", ".join(GameBuild.ENGINE_FILES.values())]
		return
	var known: Array = EditorPrefs.read("build", "engines", [])
	if folder not in known:
		known.append(folder)
		EditorPrefs.write("build", "engines", known)
	note.text = ""
	_fill_engines(folder)
	_engine_changed()

## The engine in use: its folder, or nothing for the editor's own.
func engine() -> String:
	return str(engines[engine_picker.selected]) if engine_picker.selected >= 0 and engine_picker.selected < engines.size() else ""

## The systems of the chosen engine can be ticked; the others say what is missing.
func _engine_changed() -> void:
	var found := GameBuild.programs(engine())
	var before: Array = _remembered("systems", GameBuild.SYSTEMS)
	_filling = true
	for system: String in system_boxes:
		var box: CheckBox = system_boxes[system]
		box.disabled = not found.has(system)
		box.button_pressed = found.has(system) and system in before
		box.tooltip_text = str(found[system]) if found.has(system) else "The engine for %s is not in this engine's folder: %s." % ["the web" if system == GameBuild.WEB else system, GameBuild.ENGINE_FILES[system]]
	_filling = false
	_systems_changed()

func chosen_systems() -> Array:
	return GameBuild.SYSTEMS.filter(func(system: String) -> bool: return system_boxes.has(system) and (system_boxes[system] as CheckBox).button_pressed and not (system_boxes[system] as CheckBox).disabled)

func _systems_changed() -> void:
	if _filling: return
	var found := GameBuild.programs(engine())
	var lacking: Array = GameBuild.SYSTEMS.filter(func(system: String) -> bool: return not found.has(system))
	if GameBuild.engine_command(engine()).is_empty(): systems_label.text = "The MAGE engine was not found. Put the engine (%s) in the same folder as the editor, or choose its folder with Another…" % " or ".join(GameBuild.PROGRAMS.values())
	elif found.is_empty(): systems_label.text = "No engine program lies in this folder: only the content file is made."
	elif chosen_systems().is_empty(): systems_label.text = "Tick at least one system; without one only the content file is made."
	elif lacking.is_empty(): systems_label.text = "This engine has every system."
	else: systems_label.text = "Not in this engine's folder: %s." % GameBuild.systems_words(lacking)
	# The game can be started here only when it is made for this computer and its folder stays.
	start_box.disabled = OS.get_name() not in chosen_systems() or not keep_box.button_pressed
	if start_box.disabled: start_box.button_pressed = false
	get_ok_button().disabled = building() or GameBuild.engine_command(engine()).is_empty()

# --- Extra files ---------------------------------------------------------------

func _fill_extras() -> void:
	for child in extras_box.get_children(): child.queue_free()
	for path: String in extras:
		var chip := Button.new()
		chip.text = path.get_file() + "  ✕"
		chip.tooltip_text = path + "\nClick to leave it out."
		chip.pressed.connect(func() -> void:
			extras.erase(path)
			_fill_extras())
		extras_box.add_child(chip)

# --- Building ------------------------------------------------------------------

func plan() -> Dictionary:
	return {"name": name_box.text, "packs": chosen_packs(), "out": out_box.text.strip_edges(), "zip": zip_box.button_pressed, "keep_folder": keep_box.button_pressed,
		"engine": engine(), "programs": GameBuild.programs(engine()), "systems": chosen_systems(), "extras": extras.duplicate(), "icon": icon_path,
		"company": pack_field(game_pack(), "authors")}

func _working(on: bool) -> void:
	get_ok_button().disabled = on or GameBuild.engine_command(engine()).is_empty()
	get_cancel_button().text = "Stop" if on else "Cancel"
	for control: Control in [name_box, version_box, filter_box, out_box]: (control as LineEdit).editable = not on and (control != version_box or (keep_version.is_valid() and workspace != null and game_pack() == workspace.target))
	for box: CheckBox in pack_boxes.values(): box.disabled = on or box == pack_boxes.get(workspace.target if workspace != null else "")
	engine_picker.disabled = on
	bar.visible = on

func building() -> bool:
	return _thread != null

## Starts the build on a thread; poll() shows how far it is and brings its result.
func start() -> void:
	if building(): return
	var chosen := plan()
	if GameBuild.safe_name(str(chosen.name)).is_empty():
		note.text = "Give the game a name."
		return
	if str(chosen.out).is_empty():
		note.text = "Choose a folder to build the game in."
		return
	if version_box.editable and version_box.text.strip_edges() != pack_field(game_pack(), "version"):
		var problem: String = keep_version.call(version_box.text.strip_edges())
		if not problem.is_empty():
			note.text = problem
			return
	EditorPrefs.write("build", "folder", chosen.out)
	EditorPrefs.write("build", "engine", chosen.engine)
	EditorPrefs.write("build", "zip", chosen.zip)
	EditorPrefs.write("build", "keep", chosen.keep_folder)
	EditorPrefs.write("build", "start", start_box.button_pressed)
	_remember("name", chosen.name)
	_remember("packs", (chosen.packs as Array).map(func(folder: String) -> String: return str(infos[folder].get("id", ""))))
	_remember("systems", chosen.systems)
	_remember("extras", chosen.extras)
	note.text = "Building…"
	bar.value = 0.0
	_working(true)
	progress = GameBuild.Progress.new()
	_thread = Thread.new()
	_thread.start(GameBuild.build.bind(chosen, progress))

## Cancel while a build runs stops the build and keeps the dialog.
func stop() -> void:
	if not building(): return
	progress.stop()
	note.text = "Stopping…"
	show.call_deferred()

func _process(_delta: float) -> void:
	poll()

## Shows how far the build is; takes the finished build's result and says how it went.
func poll() -> void:
	if _thread == null: return
	if _thread.is_alive():
		var now := progress.now()
		if not progress.stopped() and not str(now.step).is_empty():
			note.text = str(now.step) + ("" if str(now.detail).is_empty() else ": " + str(now.detail)) + "…"
			bar.value = maxf(bar.value, float(now.part))
		return
	result = _thread.wait_to_finish()
	_thread = null
	_working(false)
	_systems_changed()
	note.text = ""
	if bool(result.get("stopped", false)):
		note.text = "The build was stopped. Nothing was made."
		return
	show_result(result)
	if result.ok:
		hide()
		if start_box.button_pressed: start_game()

## Says how a build went, in the window of its own.
func show_result(built: Dictionary) -> void:
	result = built
	done.title = "The game is built" if built.ok else "The game was not built"
	done_words.text = said(built)
	done_problems.clear()
	var problems: Array = built.get("problems", [])
	done_problems.visible = not built.ok and not problems.is_empty()
	for problem: Dictionary in problems:
		var path := str(problem.get("path", ""))
		done_problems.add_item(str(problem.get("message", "")) + ("" if path.is_empty() else "   (%s, line %d)" % [path.get_file(), int(problem.get("line", 0))]))
		done_problems.set_item_metadata(done_problems.item_count - 1, problem)
		done_problems.set_item_tooltip(done_problems.item_count - 1, path)
	start_button.visible = built.ok and not str(built.get("program", "")).is_empty()
	open_button.visible = built.ok
	done.reset_size()
	done.popup_centered()

## Starts the game that was just built, from its folder.
func start_game() -> void:
	var program := str(result.get("program", ""))
	if program.is_empty() or not FileAccess.file_exists(program): return
	if OS.create_process(program, PackedStringArray()) <= 0: note.text = "The built game could not be started: " + program

## The result in words.
static func said(built: Dictionary) -> String:
	if not bool(built.get("ok", false)):
		var problems: Array = built.get("errors", [])
		var listed: Array = built.get("problems", [])
		if not listed.is_empty(): return "The game has %d problem%s to fix first. Double-click one to open it." % [listed.size(), "" if listed.size() == 1 else "s"]
		var lines: PackedStringArray = []
		for index in mini(problems.size(), 12): lines.append("• " + str(problems[index]))
		if problems.size() > 12: lines.append("… and %d more." % (problems.size() - 12))
		return "\n".join(lines)
	var content: Dictionary = built.content
	var lines: PackedStringArray = ["%s%s is built%s." % [str(content.get("game", "")) if not str(content.get("game", "")).is_empty() else "The game", "" if str(content.get("version", "")).is_empty() else " " + str(content.version),
		"" if float(built.get("seconds", 0.0)) < 1.0 else " (in %d seconds)" % roundi(float(built.seconds))]]
	var size := float(content.get("bytes", 0))
	lines.append("%d pack%s, %s of content." % [int(content.get("packs", 0)), "" if int(content.get("packs", 0)) == 1 else "s", "%.1f MB" % (size / 1048576.0) if size >= 1048576.0 else "%d KB" % ceili(size / 1024.0)])
	lines.append("")
	lines.append("Folder: " + str(built.folder))
	for zip: String in built.get("zips", []): lines.append("To hand out: " + zip.get_file())
	var systems: Array = built.get("systems", [])
	lines.append("")
	lines.append("It runs on %s." % GameBuild.systems_words(systems) if not systems.is_empty() else "Only the content file was made: no engine program was chosen to go with it.")
	if GameBuild.WEB in systems: lines.append("For the web: upload the web zip to a web host (on itch.io, as a game played in the browser). A browser cannot open it from a folder.")
	if built.has("android"):
		lines.append("For Android: copy the .apk to the phone or tablet and open it there; Android asks once to allow installing it.")
		lines.append("%s %s\nKeep a copy of that folder. An update of a game must be signed with the same key, or Android will not install it over the game." % ["A key to sign your Android games was made in" if bool(built.android.new_key) else "It is signed with your key in", str(built.android.key)])
	for remark: String in built.get("notes", []): lines.append("Note: " + remark)
	return "\n".join(lines)

func _exit_tree() -> void:
	if _thread != null:
		if progress != null: progress.stop()
		_thread.wait_to_finish()
