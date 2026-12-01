class_name PictureImport
extends ConfirmationDialog
## Pack › Import pictures… and pictures dropped on the window: one window for
## one picture or for many. It asks for the artist once; each picture's name
## comes from its file's name. A picture named like a piece of content (a
## creature `forest_fox`, a file `forest_fox.png`) can be given to that content
## in the same step, which fills a pack of pictures in one go.
##
## The picture files are copied into the pack's `images` folder at once; the
## credits and the content's pictures are one undo step, written at Save.

## Pictures were imported: their IDs, and how many pieces of content got one.
signal imported(ids: Array, given: int)

const KINDS := ["png", "jpg", "jpeg", "webp"]
const WIDTH := 560

var workspace: PackWorkspace
var entries: Array = []  ## [{"path", "id", "problem", "for": the content rows named like it}]
var id_box: LineEdit
var id_label: Label
var list: ItemList
var preview: TextureRect
var artist_box: LineEdit
var link_box: LineEdit
var match_box: CheckBox
var note: Label

func _init() -> void:
	title = "Import pictures"
	dialog_hide_on_ok = false
	var form := VBoxContainer.new()
	form.custom_minimum_size.x = WIDTH
	form.add_theme_constant_override("separation", 6)
	add_child(form)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	form.add_child(top)
	preview = TextureRect.new()
	preview.custom_minimum_size = Vector2(96, 96)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(preview)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(side)
	id_label = _heading("Its name in the editor")
	side.add_child(id_label)
	id_box = LineEdit.new()
	id_box.tooltip_text = "The picture's ID: small letters, numbers, _ . and -. It is what content names to show the picture."
	id_box.text_changed.connect(func(text: String) -> void:
		if entries.size() == 1:
			entries[0].id = text.strip_edges()
			_judge())
	side.add_child(id_box)
	list = ItemList.new()
	list.custom_minimum_size.y = 150
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.item_selected.connect(func(index: int) -> void: _show_preview(str(entries[index].path)))
	side.add_child(list)
	form.add_child(_heading("Artist"))
	artist_box = LineEdit.new()
	artist_box.placeholder_text = "Who made the picture"
	artist_box.text_changed.connect(func(_text: String) -> void: _judge())
	form.add_child(artist_box)
	form.add_child(_heading("A link to the artist (if you like)"))
	link_box = LineEdit.new()
	form.add_child(link_box)
	match_box = CheckBox.new()
	match_box.button_pressed = true
	form.add_child(match_box)
	note = Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = WIDTH
	note.add_theme_font_size_override("font_size", 13)
	form.add_child(note)
	get_ok_button().theme_type_variation = "PrimaryButton"
	confirmed.connect(run)

func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_size_override("font_size", 12)
	label.modulate.a = 0.7
	return label

## A picture's ID from its file's name.
static func id_from(path: String) -> String:
	var id := RegEx.create_from_string("[^a-z0-9_.-]+").sub(path.get_file().get_basename().to_lower(), "_", true)
	return id.trim_prefix("_").trim_suffix("_")

## The picture files among some paths.
static func pictures(paths: Array) -> Array:
	return paths.filter(func(path: String) -> bool: return path.get_extension().to_lower() in KINDS)

## Opens the window for these picture files.
func open(for_workspace: PackWorkspace, paths: Array) -> void:
	workspace = for_workspace
	entries.clear()
	for path: String in pictures(paths):
		if entries.any(func(entry: Dictionary) -> bool: return entry.path == path): continue
		entries.append({"path": path, "id": id_from(path), "problem": "", "for": []})
	if entries.is_empty(): return
	var one := entries.size() == 1
	title = "Import a picture" if one else "Import %d pictures" % entries.size()
	id_label.visible = one
	id_box.visible = one
	list.visible = not one
	id_box.text = str(entries[0].id)
	artist_box.text = str(EditorPrefs.read("images", "artist", ""))
	link_box.text = ""
	_show_preview(str(entries[0].path))
	_judge()
	reset_size()
	popup_centered()
	if artist_box.text.is_empty(): artist_box.grab_focus()
	elif one: id_box.grab_focus()

func _show_preview(path: String) -> void:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		preview.texture = null
		return
	# A small copy is enough to see which picture it is.
	var largest := maxi(image.get_width(), image.get_height())
	if largest > 256: image.resize(maxi(1, image.get_width() * 256 / largest), maxi(1, image.get_height() * 256 / largest), Image.INTERPOLATE_BILINEAR)
	preview.texture = ImageTexture.create_from_image(image)

## The content a picture's name stands for: content that can show a picture
## and has this very ID, in your pack or another.
func content_named(id: String) -> Array:
	var found: Array = []
	for row: Dictionary in workspace.rows_with_id(id):
		if row.def.type != "image" and row.def.mode != "extend" and ContentDB.SCHEMA.get(row.def.type, {}).has("image"): found.append(row)
	return found

## Why a picture cannot be imported under an ID, or nothing.
func problem_of(id: String, path: String, taken: Dictionary) -> String:
	if RegEx.create_from_string("^[a-z0-9_][a-z0-9_.-]*$").search(id) == null: return "its name takes small letters, numbers, _ . and -"
	if path.get_extension().to_lower() not in KINDS: return "it is not a PNG, JPEG or WebP picture"
	if taken.has(id): return "another picture here has the same name"
	for folder: String in workspace.pack_paths:
		for extension: String in KINDS:
			if FileAccess.file_exists(folder.path_join("images").path_join(id + "." + extension)): return "a picture called %s is already in %s" % [id, "your pack" if folder == workspace.target else "a loaded pack"]
	for row: Dictionary in workspace.rows_with_id(id):
		if row.def.type == "image": return "a picture called %s is already credited" % id
	return ""

## Looks at every picture again: which can come in, and what they are named like.
func _judge() -> void:
	var taken: Dictionary = {}
	var good := 0
	var matching := 0
	list.clear()
	for entry: Dictionary in entries:
		entry.problem = problem_of(str(entry.id), str(entry.path), taken)
		entry["for"] = content_named(str(entry.id)) if str(entry.problem).is_empty() else []
		if str(entry.problem).is_empty():
			taken[entry.id] = true
			good += 1
			if not (entry["for"] as Array).is_empty(): matching += 1
		var words := str(entry.id)
		if not str(entry.problem).is_empty(): words = "✗ %s: %s" % [str(entry.path).get_file(), entry.problem]
		elif not (entry["for"] as Array).is_empty(): words += "   →  %s %s" % [Wording.name((entry["for"] as Array)[0].def.type).to_lower(), Wording.title((entry["for"] as Array)[0])]
		list.add_item(words)
		list.set_item_tooltip(list.item_count - 1, str(entry.path))
	match_box.visible = matching > 0
	if entries.size() == 1 and matching == 1: match_box.text = "Make it the picture of the %s %s" % [Wording.name((entries[0]["for"] as Array)[0].def.type).to_lower(), Wording.title((entries[0]["for"] as Array)[0])]
	else: match_box.text = "Give content with the same name its picture (%d of %d match)" % [matching, entries.size()]
	var skipped := entries.size() - good
	ok_button_text = "Import" if entries.size() == 1 else "Import %d picture%s" % [good, "" if good == 1 else "s"]
	var lines: PackedStringArray = []
	if entries.size() == 1 and not str(entries[0].problem).is_empty(): lines.append("This picture cannot come in: %s." % entries[0].problem)
	elif skipped > 0: lines.append("%d of them cannot come in and %s left out (marked ✗)." % [skipped, "is" if skipped == 1 else "are"])
	if artist_box.text.strip_edges().is_empty(): lines.append("Say who made %s." % ("it" if entries.size() == 1 else "them"))
	note.text = " ".join(lines)
	get_ok_button().disabled = good == 0 or artist_box.text.strip_edges().is_empty()

## Imports what can come in. Returns what went wrong, or nothing.
func run() -> String:
	_judge()
	var artist := artist_box.text.strip_edges()
	var link := link_box.text.strip_edges()
	if artist.is_empty() or "\n" in artist or "\n" in link:
		note.text = "Say who made the picture."
		return note.text
	var good: Array = entries.filter(func(entry: Dictionary) -> bool: return str(entry.problem).is_empty())
	if good.is_empty(): return note.text
	var result := import_all(workspace, good, artist, link, match_box.visible and match_box.button_pressed)
	if result.has("error"):
		note.text = str(result.error)
		return note.text
	EditorPrefs.write("images", "artist", artist)
	hide()
	imported.emit(result.ids, int(result.given))
	return ""

## Copies the pictures into the working pack and credits them; with `give`,
## content named like a picture gets it as its picture (another pack's content
## through an addition in the working pack). Returns {"ids", "given"} or {"error"}.
static func import_all(into: PackWorkspace, good: Array, artist: String, link: String, give: bool) -> Dictionary:
	var images := into.target.path_join("images")
	var target_dir := DirAccess.open(into.target)
	if target_dir != null and target_dir.is_link("images"): return {"error": "The images folder must be inside the working pack, not a link."}
	if DirAccess.make_dir_recursive_absolute(images) != OK: return {"error": "Could not create the images folder."}
	var image_dir := DirAccess.open(images)
	if image_dir == null or image_dir.is_link("credits.fsc"): return {"error": "The image credits file must be inside the working pack, not a link."}
	var copied: Array = []
	for entry: Dictionary in good:
		var destination := images.path_join(str(entry.id) + "." + str(entry.path).get_extension().to_lower())
		if DirAccess.copy_absolute(str(entry.path), destination) != OK:
			for made: String in copied: DirAccess.remove_absolute(made)
			return {"error": "Could not copy %s into the pack." % str(entry.path).get_file()}
		copied.append(destination)
	var given := [0]
	var problem := into.transaction("Import %s" % ("the picture " + str(good[0].id) if good.size() == 1 else "%d pictures" % good.size()), func() -> String:
		var credit_path := images.path_join("credits.fsc")
		var credit_doc: PackDocument
		if into.documents.has(credit_path): credit_doc = into.documents[credit_path]
		else:
			credit_doc = PackDocument.new(credit_path, true)
			into.documents[credit_path] = credit_doc
		var eol := "\r\n" if "\r\n" in credit_doc.text else "\n"
		var text := credit_doc.text
		for entry: Dictionary in good:
			var separator := "" if text.is_empty() else (eol if text.ends_with("\n") else eol + eol)
			text += separator + "== image " + str(entry.id) + eol + "artist: " + artist + (eol + "link: " + link if not link.is_empty() else "") + eol
		credit_doc.change(text)
		into.reindex()
		if give:
			for entry: Dictionary in good:
				for row: Dictionary in entry.get("for", []):
					# An earlier picture may have changed this content's file: the content is looked up as it is now.
					into.reindex()
					var now := into.find_row(str(row.doc.path), str(row.def.type), str(row.def.id), str(row.def.mode), int(row.get("ordinal", 0)))
					var failed := give_to(into, now if not now.is_empty() else row, str(entry.id))
					if not failed.is_empty(): return failed
					given[0] += 1
		return "")
	if not problem.is_empty():
		for made: String in copied: DirAccess.remove_absolute(made)
		return {"error": problem}
	return {"ids": good.map(func(entry: Dictionary) -> String: return str(entry.id)), "given": given[0]}

## Makes a picture the picture of a piece of content: in its own lines when it
## is the working pack's, else in an addition to it in the working pack, which
## then needs the other pack. Call inside a transaction.
static func give_to(into: PackWorkspace, row: Dictionary, image: String) -> String:
	if row.doc.writable: return (row.doc as PackDocument).set_field(row.def, "image", image)
	for own: Dictionary in into.rows_with_id(row.def.id):
		if own.doc.writable and own.def.type == row.def.type and own.def.mode == "extend":
			var changed: String = (own.doc as PackDocument).set_field(own.def, "image", image)
			return changed if not changed.is_empty() else into.add_requirement(row.pack)
	var made := into.create_definition(row.def.type, row.def.id, "extend", "image: " + image)
	return made if not made.is_empty() else into.add_requirement(row.pack)
