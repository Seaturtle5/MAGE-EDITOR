class_name GameBuildDialog
extends ConfirmationDialog
## Pack › Build the game…: the game's name, the packs that go into it, the
## systems it is made for and the folder it is made in. The game is built on
## a thread (the engine checks every pack), then the dialog says how it went.

var workspace: PackWorkspace
var name_box: LineEdit
var packs_box: VBoxContainer
var pack_boxes: Dictionary = {}  ## pack folder -> CheckBox
var systems_label: Label
var out_box: LineEdit
var zip_box: CheckBox
var note: Label
var folder_dialog: FileDialog
var done: AcceptDialog
var result: Dictionary = {}
var _thread: Thread

const WIDTH := 560

func _init() -> void:
	title = "Build the game"
	ok_button_text = "Build"
	dialog_hide_on_ok = false
	var form := VBoxContainer.new()
	form.custom_minimum_size = Vector2(WIDTH, 0)
	form.add_theme_constant_override("separation", 8)
	add_child(form)
	form.add_child(_words("Makes the finished game: a folder with the game's program and one content file, and a zip for each system to hand out. Players cannot open the content file to read or change the game."))
	form.add_child(_heading("The game's name"))
	name_box = LineEdit.new()
	name_box.placeholder_text = "The name of the program and its folder"
	form.add_child(name_box)
	form.add_child(_heading("Packs in the game"))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 120
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	packs_box = VBoxContainer.new()
	packs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(packs_box)
	form.add_child(scroll)
	form.add_child(_heading("Made for"))
	systems_label = _words("")
	form.add_child(systems_label)
	form.add_child(_heading("Where"))
	var row := HBoxContainer.new()
	out_box = LineEdit.new()
	out_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out_box.tooltip_text = "The game's folder is made inside this folder, under the game's name."
	row.add_child(out_box)
	var choose := Button.new()
	choose.text = "Choose…"
	choose.pressed.connect(func() -> void:
		folder_dialog.current_dir = out_box.text
		folder_dialog.popup_centered_ratio(0.7))
	row.add_child(choose)
	form.add_child(row)
	zip_box = CheckBox.new()
	zip_box.text = "Also make a zip for each system, ready to hand out"
	zip_box.button_pressed = true
	form.add_child(zip_box)
	note = _words("")
	form.add_child(note)
	folder_dialog = FileDialog.new()
	folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	folder_dialog.title = "Choose the folder to build the game in"
	folder_dialog.dir_selected.connect(func(path: String) -> void: out_box.text = path)
	add_child(folder_dialog)
	done = AcceptDialog.new()
	done.add_button("Open the folder", true, "open")
	done.custom_action.connect(func(action: StringName) -> void:
		if action == &"open" and not str(result.get("folder", "")).is_empty(): OS.shell_open(str(result.folder)))
	add_child(done)
	confirmed.connect(start)

func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 12)
	label.modulate.a = 0.7
	return label

func _words(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH  # a wrapping label needs its width to know its height
	return label

## A field of a pack's own definition (its title, its name), read as the editor has it now.
func pack_field(folder: String, key: String) -> String:
	var path := folder.path_join("pack.fsc")
	var text: String = str(workspace.documents[path].text) if workspace.documents.has(path) else FileAccess.get_file_as_string(path)
	for definition: FscParser.Definition in FscParser.parse(text, path).definitions:
		if definition.type == "pack" and definition.fields.has(key): return str(definition.fields[key].value).strip_edges()
	return ""

## The game's name as the pack gives it: its title, else its name.
func game_name() -> String:
	for folder: String in workspace.pack_paths:
		var named := pack_field(folder, "title")
		if not named.is_empty(): return named
	var named := pack_field(workspace.target, "name")
	return named if not named.is_empty() else workspace.target.get_file()

## Opens the dialog for the workspace's pack.
func open(for_workspace: PackWorkspace) -> void:
	workspace = for_workspace
	result = {}
	name_box.text = GameBuild.safe_name(game_name())
	for child in packs_box.get_children(): child.queue_free()
	pack_boxes.clear()
	var infos: Dictionary = {}
	for folder: String in workspace.pack_paths: infos[folder] = workspace.manifest(folder)
	var needed := GameBuild.needed(workspace.target, infos)
	for folder: String in workspace.pack_paths:
		var box := CheckBox.new()
		var named := pack_field(folder, "name")
		box.text = (named if not named.is_empty() else folder.get_file()) + ("   (your pack)" if folder == workspace.target else "   (your pack needs it)" if folder in needed else "")
		box.button_pressed = folder in needed
		box.disabled = folder == workspace.target
		box.tooltip_text = folder
		packs_box.add_child(box)
		pack_boxes[folder] = box
	var programs := GameBuild.programs()
	if GameBuild.engine_command().is_empty(): systems_label.text = "The MAGE engine was not found. Put the engine (%s) in the same folder as the editor, then build." % " or ".join(GameBuild.PROGRAMS.values())
	elif programs.is_empty(): systems_label.text = "No engine program lies beside the editor: only the content file is made."
	else: systems_label.text = GameBuild.systems_words(programs.keys()) + ": the systems whose engine lies beside the editor."
	if out_box.text.is_empty(): out_box.text = str(EditorPrefs.read("build", "folder", OS.get_executable_path().get_base_dir().path_join("games")))
	note.text = ""
	_working(false)
	reset_size()
	popup_centered()
	name_box.grab_focus()

## The packs chosen, the working pack first.
func chosen_packs() -> Array:
	var out: Array = []
	for folder: String in pack_boxes:
		if pack_boxes[folder].button_pressed: out.append(folder)
	return out

func plan() -> Dictionary:
	return {"name": name_box.text, "packs": chosen_packs(), "out": out_box.text.strip_edges(), "zip": zip_box.button_pressed, "programs": GameBuild.programs()}

func _working(on: bool) -> void:
	get_ok_button().disabled = on or GameBuild.engine_command().is_empty()
	get_cancel_button().disabled = on
	name_box.editable = not on
	out_box.editable = not on

func building() -> bool:
	return _thread != null

## Starts the build on a thread; poll() brings its result.
func start() -> void:
	if building(): return
	var chosen := plan()
	if GameBuild.safe_name(str(chosen.name)).is_empty():
		note.text = "Give the game a name."
		return
	if str(chosen.out).is_empty():
		note.text = "Choose a folder to build the game in."
		return
	EditorPrefs.write("build", "folder", chosen.out)
	note.text = "Building… The engine checks every pack and packs the game. A large game takes about a minute."
	_working(true)
	_thread = Thread.new()
	_thread.start(GameBuild.build.bind(chosen))

func _process(_delta: float) -> void:
	poll()

## Takes the finished build's result and says how it went.
func poll() -> void:
	if _thread == null or _thread.is_alive(): return
	result = _thread.wait_to_finish()
	_thread = null
	_working(false)
	note.text = ""
	done.title = "The game is built" if result.ok else "The game was not built"
	done.dialog_text = said(result)
	done.get_ok_button().text = "Close"
	if result.ok: hide()
	done.popup_centered()

## The result in words.
static func said(built: Dictionary) -> String:
	if not bool(built.get("ok", false)):
		var problems: Array = built.get("errors", [])
		var lines: PackedStringArray = ["The game has %d problem%s to fix first:" % [problems.size(), "" if problems.size() == 1 else "s"]] if not str(built.get("folder", "")).is_empty() and built.get("content", {}).has("ok") else PackedStringArray()
		for index in mini(problems.size(), 12): lines.append("• " + str(problems[index]))
		if problems.size() > 12: lines.append("… and %d more. Check pack lists them all." % (problems.size() - 12))
		return "\n".join(lines)
	var content: Dictionary = built.content
	var lines: PackedStringArray = ["%s%s is built." % [str(content.get("game", "")) if not str(content.get("game", "")).is_empty() else "The game", "" if str(content.get("version", "")).is_empty() else " " + str(content.version)]]
	var size := float(content.get("bytes", 0))
	lines.append("%d pack%s, %s of content." % [int(content.get("packs", 0)), "" if int(content.get("packs", 0)) == 1 else "s", "%.1f MB" % (size / 1048576.0) if size >= 1048576.0 else "%d KB" % ceili(size / 1024.0)])
	lines.append("")
	lines.append("Folder: " + str(built.folder))
	for zip: String in built.get("zips", []): lines.append("To hand out: " + zip.get_file())
	var systems: Array = built.get("systems", [])
	lines.append("")
	lines.append("It runs on %s." % GameBuild.systems_words(systems) if not systems.is_empty() else "Only the content file was made: no engine program lies beside the editor to go with it.")
	if GameBuild.WEB in systems: lines.append("For the web: upload the web zip to a web host (on itch.io, as a game played in the browser). A browser cannot open it from a folder.")
	if built.has("android"):
		lines.append("For Android: copy the .apk to the phone or tablet and open it there; Android asks once to allow installing it.")
		lines.append("%s %s\nKeep a copy of that folder. An update of a game must be signed with the same key, or Android will not install it over the game." % ["A key to sign your Android games was made in" if bool(built.android.new_key) else "It is signed with your key in", str(built.android.key)])
	return "\n".join(lines)

func _exit_tree() -> void:
	if _thread != null: _thread.wait_to_finish()
