class_name GameBuild
extends RefCounted
## Builds the finished game from pack folders, with the engine that lies beside
## the editor and nothing else: the engine checks the packs and packs them into
## one content file (`content.mage`); the game's folder then gets the engine's
## programs under the game's name, the content file and a short README, and
## beside it one zip is made for each system, to hand out to its players.
## For the web the engine's page and its files (the folder MAGE-web beside the
## editor) are copied with the content file, and zipped ready to upload.
## For macOS the engine's app (MAGE-macos.zip beside the editor) becomes the
## game's app, with the content file inside (MacApp). For Android the engine's
## app package (MAGE-android.apk beside the editor) becomes the game's, with
## the content file inside, its own name and ID, signed with the creator's key
## (AndroidApp).

## The engine's programs as a MAGE release names them, by system.
const PROGRAMS := {"Windows": "MAGE.exe", "Linux": "MAGE.x86_64"}
const ENDINGS := {"Windows": ".exe", "Linux": ".x86_64"}
## The engine for the web: a folder with the page (index.html) and its files.
const WEB := "Web"
const WEB_FOLDER := "MAGE-web"
## The engine for macOS: its app in a zip (a folder would lose the program's right to be started on Windows).
const MAC := "macOS"
const MAC_ZIP := "MAGE-macos.zip"
## The engine for Android: its app package.
const ANDROID := "Android"
const ANDROID_APK := "MAGE-android.apk"
const STARTABLE := 493  ## a file anyone may read and start (rwxr-xr-x)
const PLAIN := 420  ## a file anyone may read (rw-r--r--)

## The engine's programs in a folder (the editor's own by default): system -> path.
static func engine_programs(folder: String = "") -> Dictionary:
	if folder.is_empty(): folder = OS.get_executable_path().get_base_dir()
	var out: Dictionary = {}
	for system: String in PROGRAMS:
		if FileAccess.file_exists(folder.path_join(PROGRAMS[system])): out[system] = folder.path_join(PROGRAMS[system])
	if FileAccess.file_exists(folder.path_join(MAC_ZIP)): out[MAC] = folder.path_join(MAC_ZIP)
	if FileAccess.file_exists(folder.path_join(ANDROID_APK)): out[ANDROID] = folder.path_join(ANDROID_APK)
	if FileAccess.file_exists(folder.path_join(WEB_FOLDER).path_join("index.html")): out[WEB] = folder.path_join(WEB_FOLDER)
	return out

## The engine's program for this computer in that folder, or nothing.
static func engine_here(folder: String = "") -> String:
	return str(engine_programs(folder).get(OS.get_name(), ""))

## The programs a built game gets: the engine's beside the editor, or the one
## game program the editor was given (an editor.cfg, MAGE_GAME).
static func programs() -> Dictionary:
	var found := engine_programs()
	var named := Playtest.game_program()
	if found.is_empty() and not named.is_empty() and FileAccess.file_exists(named) and Playtest.engine_path().is_empty(): found[OS.get_name()] = named
	return found

## How the engine is started to build: [program, its first options], or
## nothing when there is no engine. An engine checkout runs in this Godot.
static func engine_command() -> Array:
	if not Playtest.engine_path().is_empty(): return [OS.get_executable_path(), ["--headless", "--path", Playtest.engine_path(), "--"]]
	var program := Playtest.game_program()
	return [program, ["--headless", "--"]] if not program.is_empty() and FileAccess.file_exists(program) else []

## Systems in words: "Windows", "Windows and Linux", "Windows, Linux and the web".
static func systems_words(systems: Array) -> String:
	var names: Array = systems.map(func(system: String) -> String: return "the web" if system == WEB else system)
	if names.size() < 2: return "".join(names)
	return ", ".join(names.slice(0, -1)) + " and " + str(names[-1])

## A name that can be a file's and a folder's name.
static func safe_name(name: String) -> String:
	var out := name.strip_edges()
	for bad: String in ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]: out = out.replace(bad, " ")
	while "  " in out: out = out.replace("  ", " ")
	return out.strip_edges().trim_suffix(".")

## The packs a game needs: the pack itself and every pack it requires, and
## the packs those require. `infos` is folder -> {id, requires}.
static func needed(target: String, infos: Dictionary) -> Array:
	var by_id: Dictionary = {}
	for folder: String in infos: by_id[str(infos[folder].get("id", ""))] = folder
	var out: Array = [target]
	var queue: Array = [target]
	while not queue.is_empty():
		for id: String in infos.get(queue.pop_back(), {}).get("requires", []):
			var folder: String = by_id.get(id, "")
			if not folder.is_empty() and folder not in out:
				out.append(folder)
				queue.append(folder)
	return out

## Builds the game. `plan` is {"name": the game's name, "packs": [pack folders],
## "out": the folder the game's folder is made in, "programs": {system: path}
## (programs() by default), "zip": also make the zips (yes by default)}.
## Returns {"ok", "errors": [words], "folder", "zips": [one for each system],
## "content": the engine's report, "systems": [those the game runs on],
## "web": the web game's folder when one was made, "android": {"package": the
## app's ID, "key": where the creator's key is, "new_key": made at this build}}.
## `plan` may name another folder for the Android key ("android_key").
## Takes as long as the engine needs to check the game: call it on a thread.
static func build(plan: Dictionary) -> Dictionary:
	var result := {"ok": false, "errors": [], "folder": "", "zips": [], "content": {}, "systems": []}
	var name := safe_name(str(plan.get("name", "")))
	var packs: Array = plan.get("packs", [])
	var command := engine_command()
	if name.is_empty(): result.errors.append("Give the game a name.")
	if packs.is_empty(): result.errors.append("Open a pack first.")
	if command.is_empty(): result.errors.append("The MAGE engine was not found. Put the engine (%s) in the same folder as the editor." % " or ".join(PROGRAMS.values()))
	if str(plan.get("out", "")).is_empty(): result.errors.append("Choose a folder to build the game in.")
	if not result.errors.is_empty(): return result
	var folder := str(plan.out).path_join(name)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		result.errors.append("The folder could not be made: " + folder)
		return result
	result.folder = folder
	# The engine checks the packs and writes the content file; its report says how it went.
	var report := OS.get_user_data_dir().path_join("build-report-%d.json" % OS.get_process_id())
	DirAccess.remove_absolute(report)
	var args: Array = Array(command[1]) + ["--build", folder.path_join("content.mage"), "--build-report", report]
	for pack: String in packs: args.append_array(["--packs", pack])
	var output: Array = []
	var code := OS.execute(str(command[0]), PackedStringArray(args), output, true)
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(report)) if FileAccess.file_exists(report) else null
	DirAccess.remove_absolute(report)
	if not read is Dictionary:
		result.errors.append("The engine did not build the game (it ended with %d). %s" % [code, "\n".join(output).strip_edges().right(400)])
		return result
	result.content = read
	if not bool(read.get("ok", false)):
		for problem: Dictionary in read.get("errors", []):
			var path := str(problem.get("path", ""))
			result.errors.append(str(problem.get("message", "")) + ("" if path.is_empty() else "  (%s, line %d)" % [path.get_file(), int(problem.get("line", 0))]))
		if result.errors.is_empty(): result.errors.append("The engine did not build the game.")
		return result
	var given: Dictionary = plan.get("programs", programs())
	var made: Dictionary = {}  # system -> its program in the folder
	for system: String in given:
		if system in [WEB, MAC, ANDROID]: continue  # a page and apps, not a program to copy: made below
		var program := name + str(ENDINGS.get(system, "." + str(given[system]).get_extension()))
		if DirAccess.copy_absolute(str(given[system]), folder.path_join(program)) != OK:
			result.errors.append("The engine's program could not be copied: " + str(given[system]))
			return result
		if system != "Windows": FileAccess.set_unix_permissions(folder.path_join(program), STARTABLE)
		made[system] = program
		result.systems.append(system)
	var version := str(read.get("version", ""))
	var id := str(read.get("id", ""))
	var readme := FileAccess.open(folder.path_join("README.txt"), FileAccess.WRITE)
	if readme != null:
		readme.store_string(readme_text(name, version, id, result.systems))
		readme.close()
	if bool(plan.get("zip", true)):
		# Players take the zip for their system: its program, the content and how to start it.
		for system: String in made:
			var zip := str(plan.out).path_join("%s-%s.zip" % [name, system.to_lower()])
			var problem := zip_files(zip, name, [[made[system], folder.path_join(made[system])], ["content.mage", folder.path_join("content.mage")],
				["README.txt", readme_text(name, version, id, [system]).to_utf8_buffer()]])
			if not problem.is_empty():
				result.errors.append(problem)
				return result
			result.zips.append(zip)
	if given.has(MAC):
		# The app is made straight into its zip: it cannot be started on this computer anyway.
		var zip := str(plan.out).path_join(name + "-macos.zip")
		var problem := MacApp.build(str(given[MAC]), folder.path_join("content.mage"), zip, name, {"README.txt": MacApp.readme_text(name, version, id)})
		if not problem.is_empty():
			result.errors.append(problem)
			return result
		result.systems.append(MAC)
		result.zips.append(zip)
	if given.has(ANDROID):
		var key := AndroidApp.creator_key(str(plan.get("android_key", "")))
		if key.has("error"):
			result.errors.append(str(key.error))
			return result
		var package := str(plan.out).path_join(name + ".apk")
		var made_app := AndroidApp.build(str(given[ANDROID]), folder.path_join("content.mage"), package, name, id, key)
		if made_app.has("error"):
			result.errors.append(str(made_app.error))
			return result
		result.systems.append(ANDROID)
		result.zips.append(package)
		result["android"] = {"package": made_app.package, "key": key.folder, "new_key": key.made}
	if given.has(WEB):
		var problem := build_web(str(given[WEB]), folder.path_join("content.mage"), str(plan.out), name, bool(plan.get("zip", true)), result)
		if not problem.is_empty():
			result.errors.append(problem)
			return result
	result.ok = true
	return result

## The game for the web: the engine's page and its files in `<out>/<name>-web`,
## with the game's content file and the game's name as the page's title, and a
## zip with the page at its top, as a web host wants it. Returns what went
## wrong, or nothing.
static func build_web(runtime: String, content: String, out: String, name: String, zip_too: bool, result: Dictionary) -> String:
	var folder := out.path_join(name + "-web")
	if DirAccess.make_dir_recursive_absolute(folder) != OK: return "The folder could not be made: " + folder
	var entries: Array = []
	for file_name: String in DirAccess.get_files_at(runtime):
		if file_name == "content.mage": continue  # the engine's own example game
		var target := folder.path_join(file_name)
		if file_name == "index.html":
			var page := FileAccess.get_file_as_string(runtime.path_join(file_name)).replace("<title>MAGE</title>", "<title>%s</title>" % name.xml_escape())
			var file := FileAccess.open(target, FileAccess.WRITE)
			if file == null: return "The game's page could not be written: " + target
			file.store_string(page)
			file.close()
		elif DirAccess.copy_absolute(runtime.path_join(file_name), target) != OK:
			return "A file of the engine for the web could not be copied: " + file_name
		entries.append([file_name, target])
	if DirAccess.copy_absolute(content, folder.path_join("content.mage")) != OK: return "The content file could not be copied to " + folder
	entries.append(["content.mage", folder.path_join("content.mage")])
	result.systems.append(WEB)
	result["web"] = folder
	if zip_too:
		var zip := out.path_join(name + "-web.zip")
		var problem := zip_files(zip, "", entries)
		if not problem.is_empty(): return problem
		result.zips.append(zip)
	return ""

## The README a built game gets, for its players.
static func readme_text(name: String, version: String, id: String, systems: Array) -> String:
	var lines: PackedStringArray = [name + ("" if version.is_empty() else " " + version), "", "Starting the game"]
	if "Windows" in systems: lines.append("  Windows: start \"%s.exe\". Windows may warn that the program is from an\n  unknown publisher (it is not signed); choose \"More info\" and \"Run anyway\"." % name)
	if "Linux" in systems: lines.append("  Linux: start \"%s.x86_64\" (make it executable first if needed)." % name)
	lines.append("  Keep content.mage next to the program: it holds the game.")
	lines.append("  Keys: Esc opens the menu, F5 quicksaves, F9 quickloads.")
	lines.append("")
	lines.append("Saves and settings are kept in the program's user data folder")
	lines.append("  (Windows: %%APPDATA%%\\Godot\\app_userdata\\MAGE\\games\\%s,\n  Linux: ~/.local/share/godot/app_userdata/MAGE/games/%s)." % [id, id])
	lines.append("")
	lines.append("Made with MAGE, the Modular Adventure Game Engine.")
	return "\n".join(lines) + "\n"

## Writes a zip of files under `top/`. Each entry is [its name, where it is
## (a path) or what it holds (bytes)]. The content file is packed already, so
## it is stored as it is. Returns what went wrong, or nothing.
static func zip_files(zip_path: String, top: String, entries: Array) -> String:
	var zip := ZIPPacker.new()
	if zip.open(zip_path) != OK: return "The zip could not be written: " + zip_path
	for entry: Array in entries:
		var file_name := str(entry[0])
		zip.compression_level = 0 if file_name.get_extension() == "mage" else -1
		# A program keeps its right to be started on Linux.
		zip.start_file(top.path_join(file_name), STARTABLE if file_name.get_extension() == "x86_64" else PLAIN)
		if entry[1] is PackedByteArray:
			zip.write_file(entry[1])
		else:
			var file := FileAccess.open(str(entry[1]), FileAccess.READ)
			if file == null:
				zip.close_file()
				zip.close()
				return "A file of the game could not be read for the zip: " + file_name
			while file.get_position() < file.get_length(): zip.write_file(file.get_buffer(4 * 1024 * 1024))
		zip.close_file()
	return "" if zip.close() == OK else "The zip could not be finished: " + zip_path
