class_name NewPackDialog
extends ConfirmationDialog
## Pack › New pack…: one window that asks what an author knows (the pack's
## name, their own name, what kind of pack it is, where it goes) and makes a
## pack that can be worked on at once. A game of its own gets a title, a first
## place and a starting point, so Play starts it right away; more content for
## a game names the packs it builds on; a pack of pictures is marked as one.
## The ID is made from the name and shown under More.

## A pack was made in this folder.
signal created(folder: String)

const GAME := 0
const MORE := 1
const ART := 2
const KINDS := [
	["A game of its own", "It gets a title, a first place and a starting point, so Play starts it at once."],
	["More content for a game", "It uses another pack's places, items and rules, and adds its own."],
	["Pictures for a game", "Its pictures stand in for another pack's content: in place of its own, or where it has none."]]
const WIDTH := 520

var name_box: LineEdit
var author_box: LineEdit
var kind_buttons: Array[CheckBox] = []
var kind_help: Label
var base_heading: Label
var base_scroll: ScrollContainer
var base_box: VBoxContainer
var base_boxes: Dictionary = {}  ## pack ID -> CheckBox
var art_mode: OptionButton
var folder_box: LineEdit
var where: Label
var more_toggle: CheckButton
var id_box: LineEdit
var id_edited := false
var note: Label
var folder_dialog: FileDialog

func _init() -> void:
	title = "New pack"
	ok_button_text = "Create the pack"
	dialog_hide_on_ok = false
	var form := VBoxContainer.new()
	form.custom_minimum_size.x = WIDTH
	form.add_theme_constant_override("separation", 6)
	add_child(form)
	form.add_child(_heading("Its name"))
	name_box = LineEdit.new()
	name_box.placeholder_text = "My Adventure"
	name_box.text_changed.connect(func(_text: String) -> void: _refresh())
	form.add_child(name_box)
	form.add_child(_heading("Your name, as its author"))
	author_box = LineEdit.new()
	author_box.placeholder_text = "Shown in the game's credits"
	form.add_child(author_box)
	form.add_child(_heading("What is it?"))
	var group := ButtonGroup.new()
	for index in KINDS.size():
		var button := CheckBox.new()
		button.text = str(KINDS[index][0])
		button.tooltip_text = str(KINDS[index][1])
		button.button_group = group
		button.pressed.connect(_refresh)
		form.add_child(button)
		kind_buttons.append(button)
	kind_buttons[GAME].button_pressed = true
	kind_help = _words("")
	form.add_child(kind_help)
	base_heading = _heading("It builds on")
	form.add_child(base_heading)
	base_scroll = ScrollContainer.new()
	base_scroll.custom_minimum_size.y = 110
	base_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	base_box = VBoxContainer.new()
	base_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	base_box.add_theme_constant_override("separation", 0)
	base_scroll.add_child(base_box)
	form.add_child(base_scroll)
	art_mode = OptionButton.new()
	art_mode.add_item("Its pictures fill in where the content has none")
	art_mode.add_item("Its pictures replace the content's own")
	form.add_child(art_mode)
	form.add_child(_heading("Where"))
	var row := HBoxContainer.new()
	folder_box = LineEdit.new()
	folder_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folder_box.tooltip_text = "The pack gets a folder of its own inside this folder. Keep packs that belong together side by side: the editor loads them together."
	folder_box.text_changed.connect(func(_text: String) -> void:
		_fill_bases()
		_refresh())
	row.add_child(folder_box)
	var choose := Button.new()
	choose.text = "Choose…"
	choose.pressed.connect(func() -> void:
		folder_dialog.current_dir = folder_box.text
		folder_dialog.popup_centered_ratio(0.7))
	row.add_child(choose)
	form.add_child(row)
	where = _words("")
	where.modulate.a = 0.8
	form.add_child(where)
	more_toggle = CheckButton.new()
	more_toggle.text = "More"
	more_toggle.tooltip_text = "The pack's ID: its folder's name, and what other packs and saved games know it by."
	more_toggle.toggled.connect(func(on: bool) -> void:
		id_box.visible = on
		reset_size())
	form.add_child(more_toggle)
	id_box = LineEdit.new()
	id_box.placeholder_text = "The pack's ID: small letters, numbers, - and _"
	id_box.visible = false
	id_box.text_changed.connect(func(_text: String) -> void:
		id_edited = id_box.has_focus() or id_edited
		_refresh())
	form.add_child(id_box)
	note = _words("")
	form.add_child(note)
	folder_dialog = FileDialog.new()
	folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	folder_dialog.title = "Choose the folder your pack's folder is made in"
	folder_dialog.dir_selected.connect(func(path: String) -> void:
		folder_box.text = path
		_fill_bases()
		_refresh())
	add_child(folder_dialog)
	get_ok_button().theme_type_variation = "PrimaryButton"
	confirmed.connect(create)

func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 12)
	label.modulate.a = 0.7
	return label

func _words(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH
	return label

## Where new packs go when nothing was chosen before: beside the pack that is
## open (unless it is the editor's own copy of the example), else a `packs`
## folder beside the editor, which the engine there reads too.
static func usual_folder(open_pack: String) -> String:
	var remembered := str(EditorPrefs.read("workspace", "new_pack_folder", ""))
	if not remembered.is_empty() and DirAccess.dir_exists_absolute(remembered): return remembered
	if not open_pack.is_empty() and not open_pack.begins_with(OS.get_user_data_dir()): return open_pack.get_base_dir()
	return OS.get_executable_path().get_base_dir().path_join("packs")

func open(open_pack: String) -> void:
	name_box.text = ""
	id_box.text = ""
	id_edited = false
	author_box.text = str(EditorPrefs.read("workspace", "author", ""))
	folder_box.text = usual_folder(open_pack)
	note.text = ""
	_fill_bases()
	_refresh()
	reset_size()
	popup_centered()
	name_box.grab_focus()

func kind() -> int:
	for index in kind_buttons.size():
		if kind_buttons[index].button_pressed: return index
	return GAME

## A pack ID made from a name: small letters and numbers, words joined by "-".
static func id_from(named: String) -> String:
	var id := RegEx.create_from_string("[^a-z0-9]+").sub(named.to_lower(), "-", true)
	return id.trim_prefix("-").trim_suffix("-")

func pack_id() -> String:
	return id_box.text.strip_edges()

## The packs in the chosen folder, to build on.
func _fill_bases() -> void:
	var ticked: Array = base_boxes.keys().filter(func(id: String) -> bool: return (base_boxes[id] as CheckBox).button_pressed)
	for child in base_box.get_children(): child.queue_free()
	base_boxes.clear()
	var folder := folder_box.text.strip_edges()
	var found: Array = []
	for sub: String in DirAccess.get_directories_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		var info := PackWorkspace.read_manifest(folder.path_join(sub))
		if not info.is_empty(): found.append(info)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("name", a.id)).naturalnocasecmp_to(str(b.get("name", b.id))) < 0)
	for info: Dictionary in found:
		var box := CheckBox.new()
		box.text = str(info.get("name", info.id)) if not str(info.get("name", "")).is_empty() else str(info.id)
		box.tooltip_text = str(info.id)
		box.button_pressed = str(info.id) in ticked
		base_box.add_child(box)
		base_boxes[str(info.id)] = box

func chosen_bases() -> Array:
	return base_boxes.keys().filter(func(id: String) -> bool: return (base_boxes[id] as CheckBox).button_pressed)

func _refresh() -> void:
	if not id_edited: id_box.text = id_from(name_box.text)
	var chosen := kind()
	kind_help.text = str(KINDS[chosen][1])
	base_heading.visible = chosen != GAME
	base_scroll.visible = chosen != GAME and not base_boxes.is_empty()
	art_mode.visible = chosen == ART
	base_heading.text = ("IT BUILDS ON" if chosen == MORE else "ITS PICTURES ARE FOR") + ("" if not base_boxes.is_empty() else ": NO PACKS IN THIS FOLDER YET")
	var folder := folder_box.text.strip_edges()
	where.text = "" if pack_id().is_empty() or folder.is_empty() else "It is made in " + folder.path_join(pack_id())
	var issue := problem()
	# Nothing is said about a name that is not typed yet.
	note.text = "" if name_box.text.strip_edges().is_empty() else issue
	get_ok_button().disabled = not issue.is_empty()
	reset_size()

## Why the pack cannot be made as it stands, or nothing.
func problem() -> String:
	var named := name_box.text.strip_edges()
	var folder := folder_box.text.strip_edges()
	if named.is_empty(): return "Give the pack a name."
	if RegEx.create_from_string("^[a-z0-9][a-z0-9_-]*$").search(pack_id()) == null: return "The pack's ID (under More) takes small letters, numbers, - and _, and starts with a letter or a number."
	if folder.is_empty(): return "Choose a folder for the pack."
	if DirAccess.dir_exists_absolute(folder.path_join(pack_id())) or FileAccess.file_exists(folder.path_join(pack_id())): return "There is already a folder called %s there. Choose another name, or change the ID under More." % pack_id()
	if base_boxes.has(pack_id()): return "A pack with the ID %s is already in that folder. Change the ID under More." % pack_id()
	if kind() != GAME and chosen_bases().is_empty() and not base_boxes.is_empty(): return "Tick the pack it builds on." if kind() == MORE else "Tick the pack its pictures are for."
	return ""

## The files of the new pack: file name -> text.
static func files(id: String, named: String, author: String, chosen: int, bases: Array, replaces: bool) -> Dictionary:
	var head := "== pack %s\nname: %s\nversion: 0.1.0\nauthors: %s\n" % [id, named, author]
	if chosen != GAME and not bases.is_empty(): head += "requires: %s\n" % ", ".join(bases)
	if chosen == ART: return {"pack.fsc": head + "art: %s\n" % ("replaces" if replaces else "fallback")}
	if chosen == MORE: return {"pack.fsc": head}
	return {"pack.fsc": head + "title: %s\n" % named,
		"world.fsc": "== location first_place\nname: The first place\nzone: none\ndescription: Describe where the game begins.\n\n== scenario beginning\nname: The beginning\ndescription: Describe this starting point.\nstart: first_place\nintro:\n    Your story begins.\n"}

## Makes the pack. Says what went wrong in the window, or emits `created`.
func create() -> void:
	var issue := problem()
	if not issue.is_empty():
		note.text = issue
		return
	var parent := folder_box.text.strip_edges()
	var folder := parent.path_join(pack_id())
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		note.text = "The pack's folder could not be made: " + folder
		return
	var made := files(pack_id(), name_box.text.strip_edges(), author_box.text.strip_edges(), kind(), chosen_bases(), art_mode.selected == 1)
	for file_name: String in made:
		var file := FileAccess.open(folder.path_join(file_name), FileAccess.WRITE)
		if file == null:
			note.text = "A file of the pack could not be written: " + folder.path_join(file_name)
			return
		file.store_string(str(made[file_name]))
		file.close()
	EditorPrefs.write("workspace", "new_pack_folder", parent)
	EditorPrefs.write("workspace", "author", author_box.text.strip_edges())
	hide()
	created.emit(folder)
