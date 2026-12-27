class_name Playtest
extends RefCounted
## Runs the real game on the loaded packs, unsaved changes included, in its own
## window with its own saves and settings. The player's saves and the other
## packs are never touched.

var folder := ""
var process := -1
## The pack the game was started on (the working pack, or the copy that held
## its unsaved changes) and the pack it stands for: what the game says of its
## files is said of the working pack's here.
var played_pack := ""
var played_for := ""
## Whether `played()` gave everything the game played, not only the last of it.
var played_whole := true
## What each file of the working pack held when the game was started: its path -> a mark of its text.
var played_texts: Dictionary = {}

static func engine_path() -> String:
	return OS.get_environment("MAGE_ENGINE_PATH")

## A built game to try packs in, when no engine checkout is given: MAGE_GAME,
## or `program` under [game] in an editor.cfg beside the editor's program (a
## path relative to that folder), or the MAGE engine's own program lying
## beside the editor (MAGE.exe, MAGE.x86_64): the editor and the engine in one
## folder need nothing else.
static func game_program() -> String:
	var named := OS.get_environment("MAGE_GAME")
	if not named.is_empty(): return named
	var beside := OS.get_executable_path().get_base_dir()
	var config := ConfigFile.new()
	if config.load(beside.path_join("editor.cfg")) == OK:
		named = str(config.get_value("game", "program", ""))
		if not named.is_empty(): return beside.path_join(named) if named.is_relative_path() else named
	return GameBuild.engine_here(beside)

## The program Play starts: the one game_program() names, else the engine for
## this computer in the folder chosen in Build the game (Another…), so a
## creator who keeps the engine in a folder of its own chooses it once.
static func play_program() -> String:
	var program := game_program()
	if not program.is_empty(): return program
	var chosen := str(EditorPrefs.read("build", "engine", ""))
	return GameBuild.engine_here(chosen) if not chosen.is_empty() else ""

## Why the game cannot be started, or nothing.
static func problem() -> String:
	var path := engine_path()
	if path.is_empty():
		var program := play_program()
		if program.is_empty(): return "The game engine was not found. Put the MAGE engine (%s) in the same folder as the editor to try your pack in the game, or choose the engine's folder once in Pack › Build the game (Another…)." % " or ".join(GameBuild.PROGRAMS.values())
		return "" if FileAccess.file_exists(program) else "The game program was not found: " + program
	if not FileAccess.file_exists(path.path_join("project.godot")) or not FileAccess.file_exists(path.path_join("ui/main.gd")): return "This engine folder has no game to run: " + path
	return ""

## The story of a piece of content, as the game's --play option takes it.
static func story_id(row: Dictionary) -> String:
	if row.is_empty(): return ""
	var type: String = row.def.type
	var field: String = row.get("script_field", "")
	if type in ["scene", "menu"] and field.is_empty(): return row.def.id
	if type == "event" and field in ["", "play"]: return "event:" + str(row.def.id)
	var key := field if not field.is_empty() else StoryBlocks.script_key(row)
	return "%s:%s#%s" % [type, row.def.id, key] if not key.is_empty() else ""

static func scenarios(workspace: PackWorkspace) -> Array[Dictionary]:
	var own: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	for row: Dictionary in workspace.rows:
		if row.def.type == "scenario" and row.def.mode != "extend":
			if row.doc.writable: own.append(row)
			else: others.append(row)
	return own + others

## A place to stand in while a story is tried: where its owner lives, where
## its event is found, where a scenario starts, or any place.
static func place_for(workspace: PackWorkspace, row: Dictionary) -> String:
	var db := workspace.preview_content()
	var places: Dictionary = {}
	for other: Dictionary in workspace.rows:
		if other.def.type == "location" and other.def.mode != "extend": places[other.def.id] = other.doc.writable
	if not row.is_empty():
		if row.def.type == "location": return row.def.id
		var home: String = row.doc.field_value(row.def, "lives at")
		if places.has(home): return home
		for word: String in str(row.doc.field_value(row.def, "found by")).replace(";", " ").split(" ", false):
			if places.has(word): return word
	for scenario: Dictionary in scenarios(workspace):
		var start: String = db.typed_value("scenario", scenario.def.id, "start", "")
		if places.has(start): return start
	for id: String in places:
		if places[id]: return id
	return places.keys()[0] if not places.is_empty() else ""

## The values a sample player starts with, as --set options.
static func sample_values(sample: Dictionary) -> Dictionary:
	var values: Dictionary = {}
	var sex: String = sample.get("sex", "")
	if not sex.is_empty():
		values["player.cocks"] = 1 if sex in ["male", "herm"] else 0
		values["player.cunts"] = 1 if sex in ["female", "herm"] else 0
	if int(sample.get("level", 1)) > 1: values["player.level"] = int(sample.level)
	for key: String in sample.get("values", {}): values[key] = sample.values[key]
	values.merge(supporter_values(str(sample.get("supporter", ""))))
	return values

## What can be tried as a supporter: nothing when the packs keep nothing for
## supporters, else no supporter (""), a supporter ("*") and each tier the
## working pack names.
static func supporter_kinds(workspace: PackWorkspace) -> Array[String]:
	var kinds: Array[String] = []
	var tiers: Array[String] = []
	var any := not str(workspace.preview_content().branding().get("patreon service", "")).is_empty() if not workspace.target.is_empty() else false
	var named := RegEx.create_from_string("supporter\\.tier is (?:not )?\"([^\"\\n]+)\"|\"([^\"\\n]+)\" is (?:not )?listed in supporter\\.tiers")
	for path: String in workspace.documents:
		var doc: PackDocument = workspace.documents[path]
		if not doc.writable or "supporter." not in doc.text: continue
		any = true
		for found: RegExMatch in named.search_all(doc.text):
			var tier := found.get_string(1) + found.get_string(2)
			if tier not in tiers: tiers.append(tier)
	if any:
		tiers.sort()
		kinds.append_array(["", "*"])
		kinds.append_array(tiers)
	return kinds

## The values that make the player such a supporter (they count only with --debug).
static func supporter_values(kind: String) -> Dictionary:
	if kind.is_empty(): return {}
	var values := {"supporter.signed_in": true, "supporter.active": true, "supporter.amount": 1000000, "supporter.lifetime": 1000000}
	if kind != "*": values["supporter.tier"] = kind
	return values

## What a sample player does before the story plays, as --do options: the
## body it has (a full change into its form).
static func sample_actions(sample: Dictionary) -> Array:
	var form := str(sample.get("form", ""))
	return ["transform into " + form] if not form.is_empty() else []

## The game's command line for this try-out: {args, packs} or {error}.
## `begin` is {scenario: id} or {start: location}; `play` a story or nothing.
func arguments(workspace: PackWorkspace, begin: Dictionary, play: String = "", sample: Dictionary = {}) -> Dictionary:
	if workspace.target.is_empty(): return {"error": "Open a pack first."}
	if not begin.has("scenario") and str(begin.get("start", "")).is_empty(): return {"error": "The game needs a place to start in. Add a place to your pack first."}
	# The game checks everything itself as it loads; with very many packs the quick check is enough here.
	if workspace.rows.size() > PackWorkspace.LIGHT: workspace.check_working()
	else: workspace.validate()
	var errors := workspace.diagnostics.filter(func(item: Dictionary) -> bool: return item.severity == "error")
	if not errors.is_empty(): return {"error": "The game cannot start while the pack has problems. The first: " + str(errors[0].message)}
	clear()
	folder = OS.get_user_data_dir().path_join("playtest-%d-%d" % [OS.get_process_id(), Time.get_ticks_msec()])
	if DirAccess.make_dir_recursive_absolute(folder.path_join("data")) != OK: return {"error": "Could not make a folder for the try-out."}
	var working := workspace.target
	if workspace.dirty_count() > 0:
		# Unsaved changes are tried too: the game reads a copy that holds them.
		working = folder.path_join("pack")
		PackWorkspace._copy_folder(workspace.target, working)
		for path: String in workspace.documents:
			var doc: PackDocument = workspace.documents[path]
			if not doc.writable: continue
			var copy := working.path_join(path.trim_prefix(workspace.target + "/"))
			DirAccess.make_dir_recursive_absolute(copy.get_base_dir())
			var file := FileAccess.open(copy, FileAccess.WRITE)
			if file == null: return {"error": "Could not write the try-out copy of " + path.get_file()}
			file.store_string(doc.text)
	var packs: Array[String] = [working]
	for reference: String in workspace.pack_paths.slice(1): packs.append(reference)
	var args: Array[String] = ["--", "--only-packs"]
	if not engine_path().is_empty() or play_program().is_empty(): args = ["--path", engine_path(), "--", "--only-packs"]
	for pack: String in packs: args.append_array(["--packs", pack])
	# The other packs are not the author's to mend, and checking a whole game takes the
	# engine a long while at every start: only the pack being tried is checked.
	if packs.size() > 1: args.append_array(["--check-only", working])
	args.append_array(["--data", folder.path_join("data")])
	if begin.has("scenario"): args.append_array(["--scenario", str(begin.scenario)])
	else: args.append_array(["--start", str(begin.start)])
	if not play.is_empty(): args.append_array(["--play", play])
	# Only a game in debug mode takes what is said of a supporter here.
	if not str(sample.get("supporter", "")).is_empty(): args.append("--debug")
	var values := sample_values(sample)
	for key: String in values:
		var value: Variant = values[key]
		args.append_array(["--set", key + "=" + ("yes" if value is bool and value else "no" if value is bool else str(value))])
	for action: String in sample_actions(sample): args.append_array(["--do", action])
	# The game notes which passages it plays, so the editor can show where the game is.
	args.append_array(["--trace", trace_file()])
	played_pack = working
	played_for = workspace.target
	played_texts.clear()
	for path: String in workspace.documents:
		var doc: PackDocument = workspace.documents[path]
		if doc.writable: played_texts[path] = doc.text.hash()
	return {"args": args, "packs": packs}

## Where the game writes which passages it played.
func trace_file() -> String:
	return folder.path_join("played.json") if not folder.is_empty() else ""

## The passages the game played last, the newest first: [{"story", "path",
## "line", "text"}], with the paths as the editor knows the files. Empty when
## no game was started, or it has played nothing yet.
func played() -> Array:
	var path := trace_file()
	if path.is_empty() or not FileAccess.file_exists(path): return []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary or not json.data.get("played") is Array: return []
	var out: Array = []
	played_whole = int(json.data.get("count", 0)) <= (json.data.played as Array).size()
	for entry: Variant in json.data.played:
		if not entry is Dictionary: continue
		var file := str(entry.get("path", ""))
		if not played_pack.is_empty() and file.begins_with(played_pack + "/"): file = played_for + file.substr(played_pack.length())
		out.push_front({"story": str(entry.get("story", "")), "path": file, "line": int(entry.get("line", 0)), "text": str(entry.get("text", ""))})
	return out

## Whether a file is as the game read it: only then do the lines the game
## played name the same lines here. A pack beside the working one cannot change.
func as_played(doc: PackDocument) -> bool:
	return not doc.writable or (played_texts.has(doc.path) and int(played_texts[doc.path]) == doc.text.hash())

## Starts the game. Returns an error text, or nothing when it started.
func run(workspace: PackWorkspace, begin: Dictionary, play: String = "", sample: Dictionary = {}) -> String:
	var issue := problem()
	if not issue.is_empty(): return issue
	stop()
	var prepared := arguments(workspace, begin, play, sample)
	if prepared.has("error"): return prepared.error
	# An engine checkout runs in this same Godot; a built game is its own program.
	process = OS.create_process(OS.get_executable_path() if not engine_path().is_empty() else play_program(), prepared.args)
	return "" if process > 0 else "The game could not be started."

func running() -> bool:
	return process > 0 and OS.is_process_running(process)

func stop() -> void:
	if running(): OS.kill(process)
	process = -1

## Removes the try-out's own folder: its copy of the pack and its saves.
func clear() -> void:
	if not folder.is_empty() and folder.begins_with(OS.get_user_data_dir().path_join("playtest-")): PackWorkspace._remove_folder(folder)
	folder = ""
