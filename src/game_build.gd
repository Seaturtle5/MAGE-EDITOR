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
## The page's icon files and the size of each.
const WEB_ICONS := {"index.icon.png": 256, "index.apple-touch-icon.png": 180}
## The engine for macOS: its app in a zip (a folder would lose the program's right to be started on Windows).
const MAC := "macOS"
const MAC_ZIP := "MAGE-macos.zip"
## The engine for Android: its app package.
const ANDROID := "Android"
const ANDROID_APK := "MAGE-android.apk"
const STARTABLE := 493  ## a file anyone may read and start (rwxr-xr-x)
const PLAIN := 420  ## a file anyone may read (rw-r--r--)
## Every system a game can be made for, in the order they are named.
const SYSTEMS := ["Windows", "Linux", MAC, ANDROID, WEB]
## What the engine for each system is called in its folder.
const ENGINE_FILES := {"Windows": "MAGE.exe", "Linux": "MAGE.x86_64", MAC: MAC_ZIP, ANDROID: ANDROID_APK, WEB: "MAGE-web (a folder)"}

## How far a build on another thread has come, and the way to stop it.
## now() is {"step": what is being done, "detail": on what, "part": 0 to 1}.
class Progress:
	extends RefCounted
	var _lock := Mutex.new()
	var _now := {"step": "", "detail": "", "part": 0.0}
	var _stop := false

	func say(step: String, detail: String = "", part: float = 0.0) -> void:
		_lock.lock()
		_now = {"step": step, "detail": detail, "part": clampf(part, 0.0, 1.0)}
		_lock.unlock()

	func now() -> Dictionary:
		_lock.lock()
		var out := _now.duplicate()
		_lock.unlock()
		return out

	## Asks the build to stop; it does at its next step.
	func stop() -> void:
		_lock.lock()
		_stop = true
		_lock.unlock()

	func stopped() -> bool:
		_lock.lock()
		var out := _stop
		_lock.unlock()
		return out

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

## The programs a built game gets: the engine's in `folder` (beside the editor
## when none is named), or the one game program the editor was given (an
## editor.cfg, MAGE_GAME).
static func programs(folder: String = "") -> Dictionary:
	var found := engine_programs(folder)
	var named := Playtest.game_program()
	if folder.is_empty() and found.is_empty() and not named.is_empty() and FileAccess.file_exists(named) and Playtest.engine_path().is_empty(): found[OS.get_name()] = named
	return found

## How the engine is started to build: [program, its first options], or
## nothing when there is no engine. The engine in `folder` is used when it has
## a program for this computer; else the editor's own: an engine checkout runs
## in this Godot, or the engine's program beside the editor.
static func engine_command(folder: String = "") -> Array:
	if not folder.is_empty() and not engine_here(folder).is_empty(): return [engine_here(folder), ["--headless", "--"]]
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

## The packs among the chosen that need a pack which is not chosen:
## [{"pack": folder, "needs": the missing pack's folder}]. `infos` is folder -> {id, requires}.
static func missing(chosen: Array, infos: Dictionary) -> Array:
	var by_id: Dictionary = {}
	for folder: String in infos: by_id[str(infos[folder].get("id", ""))] = folder
	var out: Array = []
	for folder: String in chosen:
		for id: String in infos.get(folder, {}).get("requires", []):
			var needs: String = by_id.get(id, "")
			if not needs.is_empty() and needs not in chosen: out.append({"pack": folder, "needs": needs})
	return out

## Asks the engine for the game's content file and waits for it, saying how
## far it has come. Returns {"report": the engine's report} or {"error"} or
## {"stopped": true}.
static func make_content(command: Array, packs: Array, file: String, progress: Progress) -> Dictionary:
	var stamp := "%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var report := OS.get_user_data_dir().path_join("build-report-%s.json" % stamp)
	var steps := OS.get_user_data_dir().path_join("build-progress-%s.json" % stamp)
	var log := OS.get_user_data_dir().path_join("build-log-%s.txt" % stamp)
	# The engine's own options come first; what it is asked to do follows its "--".
	var first: Array = Array(command[1]).duplicate()
	first.insert(maxi(0, first.find("--")), "--log-file")
	first.insert(first.find("--"), log)
	var args: Array = first + ["--build", file, "--build-report", report, "--build-progress", steps]
	for pack: String in packs: args.append_array(["--packs", pack])
	progress.say("Starting the engine")
	var process := OS.create_process(str(command[0]), PackedStringArray(args))
	if process <= 0: return {"error": "The engine could not be started: " + str(command[0])}
	var stopped := false
	while OS.is_process_running(process):
		if progress.stopped():
			OS.kill(process)
			stopped = true
			break
		var said := _json(steps)
		if not said.is_empty(): _say_engine_step(said, progress)
		OS.delay_msec(100)
	var code := -1 if stopped else OS.get_process_exit_code(process)
	var read := _json(report)
	var tail := FileAccess.get_file_as_string(log).strip_edges().right(400) if FileAccess.file_exists(log) else ""
	for left: String in [report, steps, log]: DirAccess.remove_absolute(left)
	if stopped:
		DirAccess.remove_absolute(file + ".part")
		return {"stopped": true}
	if read.is_empty(): return {"error": "The engine did not build the game (it ended with %d). %s" % [code, tail]}
	return {"report": read}

## A JSON file's content when it holds a whole one, else nothing (it may be read while it is written).
static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary: return {}
	return json.data

## What the engine says it is doing, in the build's own words and share of the whole.
static func _say_engine_step(said: Dictionary, progress: Progress) -> void:
	var step := str(said.get("step", ""))
	var detail := str(said.get("pack", ""))
	var share := float(said.get("done", 0)) / maxf(1.0, float(said.get("total", 0)))
	match step:
		"Loading packs": progress.say("Reading the packs", detail, 0.02 + 0.18 * share)
		"Linking content": progress.say("Reading the packs", "", 0.2)
		"Checking content":
			if detail == "Scenes and scripts": progress.say("Checking the game", "stories", 0.25 + 0.4 * share)
			else: progress.say("Checking the game", detail.to_lower(), 0.2 + 0.05 * share)
		"Packing the game": progress.say("Packing the content", detail, 0.65 + 0.15 * share)
		_: progress.say("Starting the engine", "", 0.01)

## Builds the game. `plan` is {"name": the game's name, "packs": [pack folders],
## "out": the folder the game's folder is made in, "engine": the folder of the
## engine to build with (the editor's own by default), "programs": {system:
## path} (programs(engine) by default), "systems": [those to make, of the
## programs; all by default], "zip": also make the zips (yes by default),
## "keep_folder": keep the game's folder beside the zips (yes by default; it
## always stays when no zips are made), "extras": [files to put beside the
## game's program], "icon": a picture file for the game's icon, "company":
## who made the game (shown by Windows among a program's details)}.
## Returns {"ok", "errors": [words], "problems": the content's problems as the
## engine found them [{"path", "line", "message"}], "folder", "out", "zips":
## [one for each system], "content": the engine's report, "systems": [those
## the game runs on], "notes": [what did not go as asked but stopped nothing],
## "program": the built game's program for this computer, "stopped": the build
## was stopped, "seconds", "web": the web game's folder when one was made,
## "android": {"package": the app's ID, "key": where the creator's key is,
## "new_key": made at this build}}.
## `plan` may name another folder for the Android key ("android_key").
## Takes as long as the engine needs to check the game: call it on a thread,
## with a Progress to show how far it is and to stop it.
static func build(plan: Dictionary, progress: Progress = null) -> Dictionary:
	if progress == null: progress = Progress.new()
	var started := Time.get_ticks_msec()
	var result := {"ok": false, "errors": [], "problems": [], "folder": "", "out": str(plan.get("out", "")), "zips": [], "content": {}, "systems": [], "notes": [], "program": "", "stopped": false, "seconds": 0.0}
	var name := safe_name(str(plan.get("name", "")))
	var packs: Array = plan.get("packs", [])
	var engine := str(plan.get("engine", ""))
	var command := engine_command(engine)
	if name.is_empty(): result.errors.append("Give the game a name.")
	if packs.is_empty(): result.errors.append("Open a pack first.")
	if command.is_empty(): result.errors.append("The MAGE engine was not found. Put the engine (%s) in the same folder as the editor." % " or ".join(PROGRAMS.values()))
	if str(plan.get("out", "")).is_empty(): result.errors.append("Choose a folder to build the game in.")
	var extras: Array = []  # [the file's name, where it is]
	for path: String in plan.get("extras", []):
		if FileAccess.file_exists(path): extras.append([path.get_file(), path])
		else: result.errors.append("A file to put beside the game is not there: " + path)
	if not result.errors.is_empty(): return result
	var out := str(plan.out)
	var folder := out.path_join(name)
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		result.errors.append("The folder could not be made: " + folder)
		return result
	result.folder = folder
	# The engine checks the packs and writes the content file; its report says how it went.
	var content := folder.path_join("content.mage")
	var made_content := make_content(command, packs, content, progress)
	if made_content.has("stopped"):
		result.stopped = true
		result.errors.append("The build was stopped.")
		return result
	if made_content.has("error"):
		result.errors.append(str(made_content.error))
		return result
	var read: Dictionary = made_content.report
	result.content = read
	if not bool(read.get("ok", false)):
		for problem: Dictionary in read.get("errors", []):
			var path := str(problem.get("path", ""))
			result.problems.append(problem)
			result.errors.append(str(problem.get("message", "")) + ("" if path.is_empty() else "  (%s, line %d)" % [path.get_file(), int(problem.get("line", 0))]))
		if result.errors.is_empty(): result.errors.append("The engine did not build the game.")
		return result
	var given: Dictionary = plan.get("programs", programs(engine))
	var wanted: Array = SYSTEMS.filter(func(system: String) -> bool: return given.has(system) and (not plan.has("systems") or system in plan.systems))
	var zip_too := bool(plan.get("zip", true))
	var keep := bool(plan.get("keep_folder", true)) or not zip_too
	var version := str(read.get("version", ""))
	var id := str(read.get("id", ""))
	var icon := GameIcon.read(str(plan.get("icon", "")))
	if icon == null and not str(plan.get("icon", "")).is_empty(): result.notes.append("The icon's picture could not be read, so the game keeps the engine's icon: " + str(plan.icon))
	var desktop: Array = wanted.filter(func(system: String) -> bool: return PROGRAMS.has(system) or system not in [MAC, ANDROID, WEB])
	var readme := FileAccess.open(folder.path_join("README.txt"), FileAccess.WRITE)
	if readme != null:
		readme.store_string(readme_text(name, version, id, desktop))
		readme.close()
	for extra: Array in extras:
		if DirAccess.copy_absolute(str(extra[1]), folder.path_join(str(extra[0]))) != OK:
			result.errors.append("A file to put beside the game could not be copied: " + str(extra[1]))
			return result
	var key: Dictionary = {}
	if ANDROID in wanted:
		key = AndroidApp.creator_key(str(plan.get("android_key", "")))
		if key.has("error"):
			result.errors.append(str(key.error))
			return result
	# Each system's game is made on a thread of its own: most of the time goes into writing its archive.
	var jobs: Array = []  # [system, what makes it]
	for system: String in wanted:
		match system:
			MAC: jobs.append([system, _make_mac.bind(str(given[system]), content, out, name, version, id, extras, icon)])
			ANDROID: jobs.append([system, _make_android.bind(str(given[system]), content, out, name, id, key, icon, version)])
			WEB: jobs.append([system, _make_web.bind(str(given[system]), content, out, name, zip_too, icon)])
			_: jobs.append([system, _make_desktop.bind(system, str(given[system]), folder, out, name, version, id, zip_too, extras, icon, str(plan.get("company", "")))])
	var threads: Array = []
	for job: Array in jobs:
		var thread := Thread.new()
		thread.start(job[1])
		threads.append(thread)
	while true:
		var busy: Array = []
		for index in threads.size():
			if (threads[index] as Thread).is_alive(): busy.append(jobs[index][0])
		if busy.is_empty(): break
		progress.say("Making the game", "for " + systems_words(busy), 0.8 + 0.2 * float(jobs.size() - busy.size()) / jobs.size())
		OS.delay_msec(100)
	for index in threads.size():
		var made: Dictionary = (threads[index] as Thread).wait_to_finish()
		if made.has("error"):
			result.errors.append(str(made.error))
			continue
		result.systems.append(jobs[index][0])
		result.zips.append_array(made.get("zips", []))
		result.notes.append_array(made.get("notes", []))
		for extra_key: String in ["web", "android"]:
			if made.has(extra_key): result[extra_key] = made[extra_key]
		if jobs[index][0] == OS.get_name() and keep: result.program = str(made.get("program", ""))
	if not result.errors.is_empty(): return result
	if not keep:
		# Only the archives were asked for: the folder they were made from goes.
		for file_name: String in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file_name))
		DirAccess.remove_absolute(folder)
		result.folder = out
	progress.say("Done", "", 1.0)
	result.seconds = (Time.get_ticks_msec() - started) / 1000.0
	result.ok = true
	return result

## A computer's game: the engine's program under the game's name in the game's
## folder, and its zip (program, content, README and the extra files).
static func _make_desktop(system: String, program_from: String, folder: String, out: String, name: String, version: String, id: String, zip_too: bool, extras: Array, icon: Image, company: String) -> Dictionary:
	var made := {"zips": [], "notes": []}
	var program := name + str(ENDINGS.get(system, "." + program_from.get_extension()))
	var target := folder.path_join(program)
	if DirAccess.copy_absolute(program_from, target) != OK: return {"error": "The engine's program could not be copied: " + program_from}
	if system != "Windows": FileAccess.set_unix_permissions(target, STARTABLE)
	else:
		# Windows shows a program's own name, version and icon: the game's, not the engine's.
		var problem := WindowsProgram.dress(target, name, version, company, icon)
		if not problem.is_empty(): made.notes.append(problem)
	made["program"] = target
	if zip_too:
		# Players take the zip for their system: its program, the content and how to start it.
		var zip := out.path_join("%s-%s.zip" % [name, system.to_lower()])
		var entries: Array = [[program, target], ["content.mage", folder.path_join("content.mage")], ["README.txt", readme_text(name, version, id, [system]).to_utf8_buffer()]]
		for extra: Array in extras: entries.append([extra[0], extra[1]])
		var problem := zip_files(zip, name, entries)
		if not problem.is_empty(): return {"error": problem}
		made.zips.append(zip)
	return made

## The Mac's game: made straight into its zip, as it cannot be started on another system anyway.
static func _make_mac(runtime: String, content: String, out: String, name: String, version: String, id: String, extras: Array, icon: Image) -> Dictionary:
	var zip := out.path_join(name + "-macos.zip")
	var beside := {"README.txt": MacApp.readme_text(name, version, id)}
	for extra: Array in extras: beside[extra[0]] = FileAccess.get_file_as_bytes(str(extra[1]))
	var problem := MacApp.build(runtime, content, zip, name, beside, GameIcon.icns(icon) if icon != null else PackedByteArray())
	return {"error": problem} if not problem.is_empty() else {"zips": [zip]}

static func _make_android(runtime: String, content: String, out: String, name: String, id: String, key: Dictionary, icon: Image, version: String) -> Dictionary:
	var package := out.path_join(name + ".apk")
	var made := AndroidApp.build(runtime, content, package, name, id, key, icon, version)
	if made.has("error"): return {"error": str(made.error)}
	return {"zips": [package], "android": {"package": made.package, "key": key.folder, "new_key": key.made}}

static func _make_web(runtime: String, content: String, out: String, name: String, zip_too: bool, icon: Image) -> Dictionary:
	var made := {"zips": []}
	var problem := build_web(runtime, content, out, name, zip_too, made, icon)
	return {"error": problem} if not problem.is_empty() else made

## The game for the web: the engine's page and its files in `<out>/<name>-web`,
## with the game's content file and the game's name as the page's title, and a
## zip with the page at its top, as a web host wants it. Returns what went
## wrong, or nothing.
static func build_web(runtime: String, content: String, out: String, name: String, zip_too: bool, result: Dictionary, icon: Image = null) -> String:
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
		elif icon != null and file_name in WEB_ICONS:
			# The page's icon in a browser's tab, and on a phone's home screen.
			var picture := FileAccess.open(target, FileAccess.WRITE)
			if picture == null: return "The game's icon could not be written: " + target
			picture.store_buffer(GameIcon.png(icon, int(WEB_ICONS[file_name])))
			picture.close()
		elif DirAccess.copy_absolute(runtime.path_join(file_name), target) != OK:
			return "A file of the engine for the web could not be copied: " + file_name
		entries.append([file_name, target])
	if DirAccess.copy_absolute(content, folder.path_join("content.mage")) != OK: return "The content file could not be copied to " + folder
	entries.append(["content.mage", folder.path_join("content.mage")])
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
