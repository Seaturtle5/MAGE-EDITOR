class_name MacApp
extends RefCounted
## Makes a game's macOS app from the engine's app (the zip MAGE-macos.zip
## beside the editor), on any system: the game's content file goes into the
## app, the app gets the game's name, and the app's seal is made whole again.
##
## Why the seal: a Mac with an Apple chip starts only signed programs, and the
## engine's app is signed without a certificate ("ad hoc"). That signature
## seals every file of the app: the app keeps a list with two hashes of each
## file (Contents/_CodeSignature/CodeResources), and the program keeps the
## hash of that list and of Info.plist in its signature. A file added later
## breaks the seal, and macOS calls a downloaded app with a broken seal
## "damaged". So the content file is added to the list, and the two hashes in
## the program's signature are written again, in place. The program's own code
## is not touched, and an ad hoc signature has nothing above those hashes that
## would need a key.

const CONTENT := "Contents/Resources/content.mage"
const LIST := "Contents/_CodeSignature/CodeResources"
const INFO := "Contents/Info.plist"
const STARTABLE := 493  ## rwxr-xr-x
const PLAIN := 420  ## rw-r--r--
# The signature's parts (Apple's code signing format; numbers are big-endian there).
const FAT := 0xcafebabe
const LC_CODE_SIGNATURE := 0x1d
const SUPERBLOB := 0xfade0cc0
const CODE_DIRECTORY := 0xfade0c02
const SLOT_INFO := 1
const SLOT_LIST := 3

const ICON := "Contents/Resources/icon.icns"

## Writes `<name>.app` with the content file into a new zip, with `beside`
## (file name -> text or bytes) next to the app. `icon` is the game's own icon
## file (GameIcon.icns), put in place of the engine's. Returns what went
## wrong, or nothing.
static func build(runtime_zip: String, content: String, out_zip: String, name: String, beside: Dictionary = {}, icon: PackedByteArray = PackedByteArray()) -> String:
	var source := ZIPReader.new()
	if source.open(runtime_zip) != OK: return "The engine's macOS app could not be opened: " + runtime_zip
	var files: Array = Array(source.get_files()).filter(func(entry: String) -> bool: return not entry.ends_with("/"))
	var root := ""
	for entry: String in files:
		if ".app/Contents/" in entry: root = entry.left(entry.find(".app/") + 5)
	if root.is_empty() or root + INFO not in files or root + LIST not in files: return "This is not the engine's macOS app: " + runtime_zip
	var program := ""
	for entry: String in files:
		if entry.begins_with(root + "Contents/MacOS/"): program = entry
	if program.is_empty(): return "The engine's macOS app has no program: " + runtime_zip
	if root + CONTENT in files: return "The engine's macOS app already holds a content file: " + runtime_zip
	# The app's name, and the content file in the list of sealed files.
	var info := named(source.read_file(root + INFO).get_string_from_utf8(), name).to_utf8_buffer()
	var hashes := file_hashes(content)
	if hashes.is_empty(): return "The content file could not be read: " + content
	var list_text := listed(source.read_file(root + LIST).get_string_from_utf8(), CONTENT.trim_prefix("Contents/"), hashes[0], hashes[1])
	if list_text.is_empty(): return "The seal of the engine's macOS app is not as expected; the app was not made."
	if not icon.is_empty() and root + ICON in files:
		# The icon is a sealed file too: its hashes in the list become the new icon's.
		var changed := relisted(list_text, ICON.trim_prefix("Contents/"), Marshalls.raw_to_base64(_hash(icon, HashingContext.HASH_SHA1)), Marshalls.raw_to_base64(_hash(icon, HashingContext.HASH_SHA256)))
		if changed.is_empty(): icon = PackedByteArray()  # listed another way: the app keeps the engine's icon
		else: list_text = changed
	var list := list_text.to_utf8_buffer()
	var code := source.read_file(program)
	var sealed := seal(code, info, list)
	if sealed < 1: return "The signature of the engine's macOS program is not as expected; the app was not made."
	var zip := ZIPPacker.new()
	if zip.open(out_zip) != OK: return "The zip could not be written: " + out_zip
	var top := name + ".app/"
	for entry: String in files:
		var inside := entry.trim_prefix(root)
		if not entry.begins_with(root): continue  # anything beside the app in the engine's zip
		zip.start_file(top + inside, STARTABLE if entry == program else PLAIN)
		zip.write_file(info if inside == INFO else list if inside == LIST else code if entry == program else icon if inside == ICON and not icon.is_empty() else source.read_file(entry))
		zip.close_file()
	var file := FileAccess.open(content, FileAccess.READ)
	zip.compression_level = 0  # packed already
	zip.start_file(top + CONTENT, PLAIN)
	while file.get_position() < file.get_length(): zip.write_file(file.get_buffer(4 * 1024 * 1024))
	zip.close_file()
	zip.compression_level = -1
	for file_name: String in beside:
		zip.start_file(file_name, PLAIN)
		zip.write_file(beside[file_name] if beside[file_name] is PackedByteArray else str(beside[file_name]).to_utf8_buffer())
		zip.close_file()
	source.close()
	return "" if zip.close() == OK else "The zip could not be finished: " + out_zip

## What a player needs to know to open an app that Apple has not checked.
static func readme_text(name: String, version: String, id: String) -> String:
	return "\n".join(PackedStringArray([name + ("" if version.is_empty() else " " + version), "",
		"Starting the game",
		"  Move \"%s.app\" to your Applications folder (or anywhere you like)." % name,
		"  The app is not checked by Apple, so macOS asks before it opens it the",
		"  first time:",
		"  - Control-click (right-click) the app, choose \"Open\", then \"Open\" again.",
		"    On macOS 15 and newer: try to open it once, then go to System Settings",
		"    > Privacy & Security and choose \"Open Anyway\".",
		"  - If macOS says the app \"is damaged\" or offers no way to open it, open",
		"    Terminal and run (with the app's real place):",
		"      xattr -dr com.apple.quarantine \"/Applications/%s.app\"" % name,
		"  Keys: Esc opens the menu, F5 quicksaves, F9 quickloads.", "",
		"Saves and settings are kept in",
		"  ~/Library/Application Support/Godot/app_userdata/MAGE/games/%s" % id, "",
		"Made with MAGE, the Modular Adventure Game Engine."])) + "\n"

## Info.plist with the game's name where the menu bar and Finder show it.
## The program's file name and the app's identifier stay the engine's: the
## signature names them.
static func named(info: String, name: String) -> String:
	for key: String in ["CFBundleName", "CFBundleDisplayName"]:
		var at := info.find("<key>%s</key>" % key)
		if at < 0: continue
		var open := info.find("<string>", at)
		var close := info.find("</string>", open)
		if open < 0 or close < 0: continue
		info = info.left(open + 8) + name.xml_escape() + info.substr(close)
	return info

## A file's two hashes as the seal lists them (SHA-1 and SHA-256, in base64); empty when it cannot be read.
static func file_hashes(path: String) -> Array:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return []
	var one := HashingContext.new()
	var two := HashingContext.new()
	one.start(HashingContext.HASH_SHA1)
	two.start(HashingContext.HASH_SHA256)
	while file.get_position() < file.get_length():
		var part := file.get_buffer(4 * 1024 * 1024)
		one.update(part)
		two.update(part)
	return [Marshalls.raw_to_base64(one.finish()), Marshalls.raw_to_base64(two.finish())]

## The list of sealed files with one more file in both of its parts ("files"
## with the first hash, "files2" with both); empty when the list is not as expected.
static func listed(list: String, path: String, sha1: String, sha256: String) -> String:
	var first := "\t<key>files</key>\n\t<dict>\n"
	var second := "\t<key>files2</key>\n\t<dict>\n"
	if list.count(first) != 1 or list.count(second) != 1 or ("<key>%s</key>" % path) in list: return ""
	var key := "\t\t<key>%s</key>\n" % path.xml_escape()
	list = list.replace(first, first + key + "\t\t<data>\n\t\t%s\n\t\t</data>\n" % sha1)
	return list.replace(second, second + key + "\t\t<dict>\n\t\t\t<key>hash</key>\n\t\t\t<data>\n\t\t\t%s\n\t\t\t</data>\n\t\t\t<key>hash2</key>\n\t\t\t<data>\n\t\t\t%s\n\t\t\t</data>\n\t\t</dict>\n" % [sha1, sha256])

## The list of sealed files with the hashes of a file that is already in it
## changed, in both of its parts ("files" has the first hash, "files2" both);
## empty when the file is not listed as expected.
static func relisted(list: String, path: String, sha1: String, sha256: String) -> String:
	var key := "<key>%s</key>" % path.xml_escape()
	if list.count(key) != 2: return ""
	var first := list.find(key)
	var out := _with_data(list, first, sha1)
	var second := out.find(key, first + key.length())
	out = _with_data(out, second, sha1)
	return _with_data(out, out.find("</data>", second) + 7, sha256) if not out.is_empty() else ""

## The text with what the next <data> after `from` holds changed to `value`.
static func _with_data(text: String, from: int, value: String) -> String:
	var open := text.find("<data>", from) if from >= 0 and not text.is_empty() else -1
	var close := text.find("</data>", open) if open >= 0 else -1
	if close < 0: return ""
	var inner := text.substr(open + 6, close - open - 6)
	var kept := inner.strip_edges()
	var lead := inner.left(inner.find(kept)) if not kept.is_empty() else inner
	var trail := inner.substr(lead.length() + kept.length())
	return text.left(open + 6) + lead + value + trail + text.substr(close)

static func _big(data: PackedByteArray, at: int) -> int:
	return (data[at] << 24) | (data[at + 1] << 16) | (data[at + 2] << 8) | data[at + 3]

static func _hash(data: PackedByteArray, type: int) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA1 if type == 1 else HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish()

## Writes the hashes of Info.plist and of the list of sealed files into the
## program's signature, for each kind of Mac in the program and each list of
## hashes there. Returns how many lists were written (0: no signature found).
static func seal(code: PackedByteArray, info: PackedByteArray, list: PackedByteArray) -> int:
	var parts: Array = []  # where each Mac's program starts in the file
	if code.size() < 32: return 0
	if _big(code, 0) == FAT:
		for index in _big(code, 4): parts.append(_big(code, 8 + index * 20 + 8))
	else:
		parts.append(0)
	var written := 0
	for start: int in parts:
		if start + 32 > code.size(): return 0
		var commands := code.decode_u32(start + 16)
		var at := start + 32
		for index in commands:
			if at + 16 > code.size(): return 0
			if code.decode_u32(at) == LC_CODE_SIGNATURE:
				written += _seal_signature(code, start + code.decode_u32(at + 8), info, list)
			at += code.decode_u32(at + 4)
	return written

static func _seal_signature(code: PackedByteArray, at: int, info: PackedByteArray, list: PackedByteArray) -> int:
	if at + 12 > code.size() or _big(code, at) != SUPERBLOB: return 0
	var written := 0
	for index in _big(code, at + 8):
		var blob := at + _big(code, at + 12 + index * 8 + 4)
		if blob + 40 > code.size() or _big(code, blob) != CODE_DIRECTORY: continue
		var hashes_at := blob + _big(code, blob + 16)
		var special := _big(code, blob + 24)
		var size := code[blob + 36]
		var type := code[blob + 37]
		if special < SLOT_LIST or type not in [1, 2] or size != (20 if type == 1 else 32): continue
		for slot: Array in [[SLOT_INFO, info], [SLOT_LIST, list]]:
			var hash := _hash(slot[1], type)
			for byte in size: code[hashes_at - int(slot[0]) * size + byte] = hash[byte]
		written += 1
	return written
