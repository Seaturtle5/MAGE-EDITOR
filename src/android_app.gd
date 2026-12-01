class_name AndroidApp
extends RefCounted
## Makes a game's Android app from the engine's app package (MAGE-android.apk
## beside the editor), on any system and with no Android tools:
## - the game's content file goes into the package (the engine reads it from
##   among the app's own files);
## - the app gets the game's name and an ID of its own, so that two games can
##   be installed side by side and an update finds the game it updates;
## - the package is signed with the creator's key (Android installs nothing
##   unsigned, and an update must carry the same key as the game it updates).
##
## A package is a zip. Its files are copied as they are, packed bytes and all;
## files that are stored unpacked start at a multiple of four bytes, as
## Android wants them. The signature (APK Signature Scheme v2) lies between
## the files and the zip's list of files.

const CONTENT := "assets/content.mage"
const MANIFEST := "AndroidManifest.xml"
const RESOURCES := "resources.arsc"
## The name the engine's own package shows under its icon.
const ENGINE_NAME := "MAGE"
const KEY_FILE := "android-key.pem"
const CERTIFICATE_FILE := "android-certificate.pem"
const CHUNK := 1048576  ## the signature hashes the package in pieces of this size
const SIGNATURE_BLOCK := 0x7109871a
const RSA_SHA256 := 0x0103
const STORED := 0

# --- The creator's key -------------------------------------------------------

static func key_folder() -> String:
	return OS.get_user_data_dir().path_join("android-key")

## The key every Android game of this creator is signed with, made the first
## time: {"key": CryptoKey, "certificate": bytes, "public": bytes, "folder",
## "made": whether it was made now} or {"error"}.
static func creator_key(folder: String = "") -> Dictionary:
	if folder.is_empty(): folder = key_folder()
	var key_path := folder.path_join(KEY_FILE)
	var certificate_path := folder.path_join(CERTIFICATE_FILE)
	var key := CryptoKey.new()
	var certificate := X509Certificate.new()
	var made := false
	if FileAccess.file_exists(key_path) != FileAccess.file_exists(certificate_path):
		return {"error": "The Android key in %s is not whole (a key and a certificate belong together). Put your copy back, or remove both files to start with a new key; a new key cannot update games signed with the old one." % folder}
	if FileAccess.file_exists(key_path):
		if key.load(key_path) != OK or certificate.load(certificate_path) != OK: return {"error": "The Android key in %s could not be read." % folder}
	else:
		var crypto := Crypto.new()
		key = crypto.generate_rsa(2048)
		certificate = crypto.generate_self_signed_certificate(key, "CN=MAGE game creator,O=MAGE,C=XX", "20250101000000", "20550101000000")
		if key == null or certificate == null: return {"error": "An Android key could not be made."}
		DirAccess.make_dir_recursive_absolute(folder)
		if key.save(key_path) != OK or certificate.save(certificate_path) != OK: return {"error": "The Android key could not be kept in %s." % folder}
		made = true
	var public_bytes := from_pem(key.save_to_string(true))
	var certificate_bytes := from_pem(certificate.save_to_string())
	if public_bytes.is_empty() or certificate_bytes.is_empty(): return {"error": "The Android key in %s is not as expected." % folder}
	return {"key": key, "certificate": certificate_bytes, "public": public_bytes, "folder": folder, "made": made}

## The bytes inside a PEM text (what lies between its BEGIN and END lines).
static func from_pem(text: String) -> PackedByteArray:
	var body := ""
	for line: String in text.split("\n"):
		line = line.strip_edges()
		if not line.is_empty() and not line.begins_with("-----"): body += line
	return Marshalls.base64_to_raw(body)

## The app's ID: the creator's part (from their key) and the game's part, so
## it is theirs alone and the same at every build.
static func package_id(game_id: String, public_key: PackedByteArray) -> String:
	var part := ""
	for letter: String in game_id.to_lower():
		part += letter if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9") or letter == "_" else "_"
	if part.is_empty() or not (part[0] >= "a" and part[0] <= "z"): part = "g" + part
	return "games.mage.k%s.%s" % [_sha256(public_key).hex_encode().left(8), part]

# --- Building ----------------------------------------------------------------

## Writes the game's package. `icon` is the game's own icon picture, put in
## place of the engine's in every size the package holds (GameIcon.android);
## `version` is the game's version, put where the engine's was.
## Returns {"ok", "package": the app's ID} or {"error"}.
static func build(runtime: String, content: String, out: String, name: String, game_id: String, key: Dictionary, icon: Image = null, version: String = "") -> Dictionary:
	var source := FileAccess.open(runtime, FileAccess.READ)
	if source == null: return {"error": "The engine's Android package could not be opened: " + runtime}
	var list := entries(source)
	if list.is_empty(): return {"error": "This is not the engine's Android package: " + runtime}
	var by_name: Dictionary = {}
	for entry: Dictionary in list: by_name[entry.name] = entry
	if not by_name.has(MANIFEST) or not by_name.has(RESOURCES): return {"error": "This is not the engine's Android package: " + runtime}
	if by_name.has(CONTENT): return {"error": "The engine's Android package already holds a content file: " + runtime}
	var package := package_id(game_id, key.public)
	var manifest := renamed_manifest(unpacked(source, by_name[MANIFEST]), package)
	var resources := renamed_resources(unpacked(source, by_name[RESOURCES]), name)
	if manifest.is_empty() or resources.is_empty(): return {"error": "The engine's Android package is not as expected (its manifest or its names); the app was not made."}
	manifest = versioned_manifest(manifest, version)  # the game's version, where Android shows it and compares it
	var pictures: Dictionary = {}
	if icon != null:
		var now: Dictionary = {}
		for entry: Dictionary in list:
			if str(entry.name).begins_with("res/mipmap") and str(entry.name).get_file().begins_with("icon"): now[entry.name] = unpacked(source, entry)
		pictures = GameIcon.android(icon, now)
	var writer := Writer.new()
	if not writer.start(out): return {"error": "The package could not be written: " + out}
	for entry: Dictionary in list:
		if str(entry.name).begins_with("META-INF/") and str(entry.name).get_extension().to_upper() in ["SF", "RSA", "DSA", "EC", "MF"]: continue  # an older kind of signature
		if entry.name == MANIFEST: writer.add_bytes(MANIFEST, manifest)
		elif entry.name == RESOURCES: writer.add_bytes(RESOURCES, resources)
		elif pictures.has(entry.name): writer.add_bytes(str(entry.name), pictures[entry.name])
		else: writer.add_as_it_is(entry, source)
	if not writer.add_file(CONTENT, content): return {"error": "The content file could not be read: " + content}
	var problem := writer.finish(key)
	if not problem.is_empty(): return {"error": problem}
	return {"ok": true, "package": package}

## The manifest with the app's ID changed, wherever the old one is named (the
## ID itself and the names made from it). Empty when it is not as expected.
static func renamed_manifest(manifest: PackedByteArray, package: String) -> PackedByteArray:
	var strings := pool_strings(manifest, 8)
	var old := ""
	for text: String in strings:
		if "." in text and (text + ".fileprovider") in strings: old = text
	if old.is_empty(): return PackedByteArray()
	return restrung(manifest, 8, 4, func(text: String) -> String:
		return package if text == old else package + text.substr(old.length()) if text.begins_with(old + ".") else text)

## Android's numbers for the two version settings of an app, as its manifest names them.
const VERSION_CODE := 0x0101021b
const VERSION_NAME := 0x0101021c

## The number Android compares to tell a newer app from an older one, from a
## version in words: 1.2.3 is 1020300 (each part two digits; 0 when the
## version has no number in it).
static func version_code(version: String) -> int:
	var parts: Array = []
	for found: RegExMatch in RegEx.create_from_string("\\d+").search_all(version):
		if parts.size() < 4: parts.append(mini(int(found.get_string()), 99))
	if parts.is_empty(): return 0
	while parts.size() < 4: parts.append(0)
	return mini(int(parts[0]), 2000) * 1000000 + int(parts[1]) * 10000 + int(parts[2]) * 100 + int(parts[3])

## The manifest with the game's version where the engine's was: the words
## Android shows for the app, and the number it compares at an update. As it
## was when the version has no number in it, or the manifest is not laid out
## as expected.
static func versioned_manifest(manifest: PackedByteArray, version: String) -> PackedByteArray:
	var code := version_code(version)
	var pool := _pool(manifest, 8)
	if code <= 0 or pool.is_empty(): return manifest
	var strings := pool_strings(manifest, 8)
	var out := manifest.duplicate()
	var names: Dictionary = {}  # Android's number of a setting -> where its name is in the table of strings
	var shown := ""  # the version's words as they are now
	var at := 8 + int(pool.size)
	while at + 8 <= manifest.size():
		var kind := manifest.decode_u16(at)
		var head := manifest.decode_u16(at + 2)
		var size := manifest.decode_u32(at + 4)
		if size < 8 or head < 8 or at + size > manifest.size(): return manifest
		if kind == 0x0180:  # the list of the settings' numbers, in the order of their names
			for index in (size - head) / 4: names[manifest.decode_u32(at + head + index * 4)] = index
		elif kind == 0x0102:  # the first element is the manifest itself, with the version among its settings
			if at + head + 20 > manifest.size(): return manifest
			var first := at + head + manifest.decode_u16(at + head + 8)
			var each := manifest.decode_u16(at + head + 10)
			for index in manifest.decode_u16(at + head + 12):
				var setting := first + index * each
				if each < 20 or setting + 20 > at + size: return manifest
				var named := manifest.decode_u32(setting + 4)
				if names.get(VERSION_CODE, -1) == named and manifest[setting + 15] == 0x10: out.encode_u32(setting + 16, code)
				elif names.get(VERSION_NAME, -2) == named and manifest[setting + 15] == 0x03 and int(manifest.decode_u32(setting + 16)) < strings.size(): shown = str(strings[manifest.decode_u32(setting + 16)])
			break
		at += size
	if shown.is_empty() or shown == version: return out
	var changed := restrung(out, 8, 4, func(text: String) -> String: return version if text == shown else text)
	return changed if not changed.is_empty() else out

## The app's resources with the game's name where the engine's was.
static func renamed_resources(resources: PackedByteArray, name: String) -> PackedByteArray:
	if ENGINE_NAME not in pool_strings(resources, 12): return PackedByteArray()
	return restrung(resources, 12, 4, func(text: String) -> String: return name if text == ENGINE_NAME else text)

# --- Android's compiled files: their table of strings ------------------------

## One string of a table, read at `at`: [the text, the bytes it takes].
static func _string_at(data: PackedByteArray, at: int, utf8: bool) -> Array:
	var start := at
	if utf8:
		for part in 2:  # the length in characters, then in bytes: one byte each, or two when the first has its top bit set
			var length := data[at]
			at += 1
			if length & 0x80:
				length = ((length & 0x7f) << 8) | data[at]
				at += 1
			if part == 1:
				return [data.slice(at, at + length).get_string_from_utf8(), at + length + 1 - start]
	var count := data.decode_u16(at)
	at += 2
	if count & 0x8000:
		count = ((count & 0x7fff) << 16) | data.decode_u16(at)
		at += 2
	return [data.slice(at, at + count * 2).get_string_from_utf16(), at + count * 2 + 2 - start]

static func _string_bytes(text: String, utf8: bool) -> PackedByteArray:
	var out := PackedByteArray()
	var units := text.to_utf16_buffer().size() / 2
	if utf8:
		var bytes := text.to_utf8_buffer()
		for length: int in [units, bytes.size()]:
			if length > 0x7f: out.append(0x80 | (length >> 8))
			out.append(length & 0xff)
		out.append_array(bytes)
		out.append(0)
		return out
	if units > 0x7fff:
		out.append_array(_u16(0x8000 | (units >> 16)))
	out.append_array(_u16(units & 0xffff))
	out.append_array(text.to_utf16_buffer())
	out.append_array(_u16(0))
	return out

## Where a table of strings is and how it is written, or nothing when there is none at `at`.
static func _pool(data: PackedByteArray, at: int) -> Dictionary:
	if at + 28 > data.size() or data.decode_u16(at) != 0x0001: return {}
	var pool := {"header": data.decode_u16(at + 2), "size": data.decode_u32(at + 4), "count": data.decode_u32(at + 8), "styles": data.decode_u32(at + 12),
		"flags": data.decode_u32(at + 16), "strings": data.decode_u32(at + 20)}
	return pool if at + int(pool.size) <= data.size() and int(pool.header) >= 28 else {}

## The strings of the table at `at`.
static func pool_strings(data: PackedByteArray, at: int) -> Array:
	var pool := _pool(data, at)
	var out: Array = []
	for index in int(pool.get("count", 0)):
		out.append(_string_at(data, at + int(pool.strings) + data.decode_u32(at + int(pool.header) + index * 4), int(pool.flags) & 0x100 != 0)[0])
	return out

## The file with the strings of its table changed by `change` (text -> text).
## `total_at` is where the file keeps its own size. Empty when the table is
## not as expected (one with text styles is left alone).
static func restrung(data: PackedByteArray, at: int, total_at: int, change: Callable) -> PackedByteArray:
	var pool := _pool(data, at)
	if pool.is_empty() or int(pool.styles) != 0: return PackedByteArray()
	var utf8 := int(pool.flags) & 0x100 != 0
	var offsets := PackedByteArray()
	var strings := PackedByteArray()
	for index in int(pool.count):
		var where := at + int(pool.strings) + data.decode_u32(at + int(pool.header) + index * 4)
		var read := _string_at(data, where, utf8)
		var text: String = change.call(read[0])
		offsets.append_array(_u32(strings.size()))
		# An unchanged string keeps its very bytes.
		strings.append_array(data.slice(where, where + int(read[1])) if text == read[0] else _string_bytes(text, utf8))
	while strings.size() % 4 != 0: strings.append(0)
	var header := data.slice(at, at + int(pool.header))
	var first := int(pool.header) + offsets.size()
	header.encode_u32(4, first + strings.size())
	header.encode_u32(20, first)
	header.encode_u32(24, 0)
	var out := data.slice(0, at) + header + offsets + strings + data.slice(at + int(pool.size))
	out.encode_u32(total_at, out.size())
	return out

# --- Zip ---------------------------------------------------------------------

## The files of a zip, from the list at its end: [{"name", "method", "crc",
## "packed", "size", "at" (where its entry starts), "time", "date", "flags",
## "attributes"}]; empty when it is not a zip this code reads.
static func entries(file: FileAccess) -> Array:
	var length := file.get_length()
	var tail_size := mini(length, 65557)
	file.seek(length - tail_size)
	var tail := file.get_buffer(tail_size)
	var end := -1
	for at in range(tail.size() - 22, -1, -1):
		if tail.decode_u32(at) == 0x06054b50:
			end = at
			break
	if end < 0: return []
	var count := tail.decode_u16(end + 10)
	file.seek(tail.decode_u32(end + 16))
	var list := file.get_buffer(tail.decode_u32(end + 12))
	var out: Array = []
	var at := 0
	for index in count:
		if at + 46 > list.size() or list.decode_u32(at) != 0x02014b50: return []
		var name_size := list.decode_u16(at + 28)
		out.append({"name": list.slice(at + 46, at + 46 + name_size).get_string_from_utf8(), "flags": list.decode_u16(at + 8), "method": list.decode_u16(at + 10),
			"time": list.decode_u16(at + 12), "date": list.decode_u16(at + 14), "crc": list.decode_u32(at + 16), "packed": list.decode_u32(at + 20),
			"size": list.decode_u32(at + 24), "attributes": list.decode_u32(at + 38), "at": list.decode_u32(at + 42)})
		at += 46 + name_size + list.decode_u16(at + 30) + list.decode_u16(at + 32)
	return out

## Where a file's packed bytes start.
static func _data_at(file: FileAccess, entry: Dictionary) -> int:
	file.seek(int(entry.at) + 26)
	var name_size := file.get_16()
	return int(entry.at) + 30 + name_size + file.get_16()

## A file of the zip, unpacked.
static func unpacked(file: FileAccess, entry: Dictionary) -> PackedByteArray:
	file.seek(_data_at(file, entry))
	var data := file.get_buffer(int(entry.packed))
	if int(entry.method) == STORED: return data
	# A zip keeps only the packed bytes; dressed as a gzip file (a header before, the check number and the size after) they unpack.
	var dressed := PackedByteArray([0x1f, 0x8b, 8, 0, 0, 0, 0, 0, 0, 3]) + data + _u32(int(entry.crc)) + _u32(int(entry.size))
	return dressed.decompress(int(entry.size), FileAccess.COMPRESSION_GZIP)

## Writes a package: its files, then the signature, then the list of files.
class Writer:
	extends RefCounted
	var file: FileAccess
	var path := ""
	var listed: Array = []  # what the list at the end says of each file

	func start(out: String) -> bool:
		path = out
		file = FileAccess.open(out, FileAccess.WRITE_READ)
		return file != null

	func _begin(name: String, entry: Dictionary) -> void:
		var name_bytes := name.to_utf8_buffer()
		# A file stored unpacked starts at a multiple of four: Android reads such files in place.
		var pad := 0
		if int(entry.method) == AndroidApp.STORED: pad = (4 - (file.get_position() + 30 + name_bytes.size()) % 4) % 4
		entry["name_bytes"] = name_bytes
		entry["at"] = file.get_position()
		file.store_32(0x04034b50)
		file.store_16(20)
		file.store_16(int(entry.flags) & 0x0800)  # only "the name is UTF-8" is kept: the sizes are known now
		file.store_16(int(entry.method))
		file.store_16(int(entry.time))
		file.store_16(int(entry.date))
		file.store_32(int(entry.crc))
		file.store_32(int(entry.packed))
		file.store_32(int(entry.size))
		file.store_16(name_bytes.size())
		file.store_16(pad)
		file.store_buffer(name_bytes)
		for index in pad: file.store_8(0)
		listed.append(entry)

	## A file of another zip with its packed bytes as they are.
	func add_as_it_is(entry: Dictionary, source: FileAccess) -> void:
		var from := AndroidApp._data_at(source, entry)
		_begin(str(entry.name), entry.duplicate())
		source.seek(from)
		var left := int(entry.packed)
		while left > 0:
			var part := source.get_buffer(mini(left, 4 * 1024 * 1024))
			if part.is_empty(): break
			file.store_buffer(part)
			left -= part.size()

	## A new file, stored unpacked.
	func add_bytes(name: String, data: PackedByteArray) -> void:
		_begin(name, {"flags": 0x0800, "method": AndroidApp.STORED, "time": 0, "date": AndroidApp.DATE, "crc": AndroidApp.crc32(data), "packed": data.size(), "size": data.size(), "attributes": 0})
		file.store_buffer(data)

	## A file from the disk, stored unpacked (the content file is packed already).
	func add_file(name: String, from: String) -> bool:
		var source := FileAccess.open(from, FileAccess.READ)
		if source == null: return false
		var crc := 0
		while source.get_position() < source.get_length():
			var part := source.get_buffer(4 * 1024 * 1024)
			crc = AndroidApp.crc32_joined(crc, AndroidApp.crc32(part), part.size())
		_begin(name, {"flags": 0x0800, "method": AndroidApp.STORED, "time": 0, "date": AndroidApp.DATE, "crc": crc, "packed": source.get_length(), "size": source.get_length(), "attributes": 0})
		source.seek(0)
		while source.get_position() < source.get_length(): file.store_buffer(source.get_buffer(4 * 1024 * 1024))
		return true

	func _list() -> PackedByteArray:
		var out := PackedByteArray()
		for entry: Dictionary in listed:
			var head := PackedByteArray()
			head.resize(46)
			head.encode_u32(0, 0x02014b50)
			head.encode_u16(4, 20)
			head.encode_u16(6, 20)
			head.encode_u16(8, int(entry.flags) & 0x0800)
			head.encode_u16(10, int(entry.method))
			head.encode_u16(12, int(entry.time))
			head.encode_u16(14, int(entry.date))
			head.encode_u32(16, int(entry.crc))
			head.encode_u32(20, int(entry.packed))
			head.encode_u32(24, int(entry.size))
			head.encode_u16(28, (entry.name_bytes as PackedByteArray).size())
			head.encode_u32(38, int(entry.attributes))
			head.encode_u32(42, int(entry.at))
			out.append_array(head)
			out.append_array(entry.name_bytes)
		return out

	static func _end(count: int, list_size: int, list_at: int) -> PackedByteArray:
		var out := PackedByteArray()
		out.resize(22)
		out.encode_u32(0, 0x06054b50)
		out.encode_u16(8, count)
		out.encode_u16(10, count)
		out.encode_u32(12, list_size)
		out.encode_u32(16, list_at)
		return out

	## Signs and closes the package. Returns what went wrong, or nothing.
	func finish(key: Dictionary) -> String:
		var files_end := file.get_position()
		var list := _list()
		# The signature covers the files, the list, and the zip's end as if the list followed the files directly.
		var digests := PackedByteArray()
		var chunks := 0
		file.seek(0)
		var left := files_end
		while left > 0:
			var part := file.get_buffer(mini(left, AndroidApp.CHUNK))
			if part.is_empty(): return "The package could not be read back to be signed: " + path
			digests.append_array(AndroidApp._chunk_digest(part))
			chunks += 1
			left -= part.size()
		for section: PackedByteArray in [list, _end(listed.size(), list.size(), files_end)]:
			var at := 0
			while at < section.size():
				digests.append_array(AndroidApp._chunk_digest(section.slice(at, at + AndroidApp.CHUNK)))
				chunks += 1
				at += AndroidApp.CHUNK
		var block := AndroidApp.signature_block(AndroidApp._sha256(PackedByteArray([0x5a]) + AndroidApp._u32(chunks) + digests), key)
		if block.is_empty(): return "The package could not be signed with the key in %s." % str(key.get("folder", ""))
		file.seek(files_end)
		file.store_buffer(block)
		file.store_buffer(list)
		file.store_buffer(_end(listed.size(), list.size(), files_end + block.size()))
		var failed := file.get_error() != OK
		file.close()
		return "The package could not be written to the end (is the disk full?): " + path if failed else ""

const DATE := (46 << 9) | (1 << 5) | 1  ## 1 January 2026, for the files the editor adds

# --- The signature -----------------------------------------------------------

static func _chunk_digest(part: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(PackedByteArray([0xa5]) + _u32(part.size()))
	context.update(part)
	return context.finish()

## The signature as it lies in the package (APK Signature Scheme v2), for the
## package's digest; empty when the key cannot sign.
static func signature_block(digest: PackedByteArray, key: Dictionary) -> PackedByteArray:
	# What is signed: the digest, the certificate, and no further attributes.
	var signed := _sized(_sized(_u32(RSA_SHA256) + _sized(digest))) + _sized(_sized(key.certificate)) + _sized(PackedByteArray())
	var signature := Crypto.new().sign(HashingContext.HASH_SHA256, _sha256(signed), key.key)
	if signature.is_empty(): return PackedByteArray()
	var signer := _sized(signed) + _sized(_sized(_u32(RSA_SHA256) + _sized(signature))) + _sized(key.public)
	var value := _sized(_sized(signer))
	var pair := _u64(4 + value.size()) + _u32(SIGNATURE_BLOCK) + value
	var size := pair.size() + 8 + 16
	return _u64(size) + pair + _u64(size) + "APK Sig Block 42".to_ascii_buffer()

# --- Bytes -------------------------------------------------------------------

static func _u16(value: int) -> PackedByteArray:
	return PackedByteArray([value & 0xff, (value >> 8) & 0xff])

static func _u32(value: int) -> PackedByteArray:
	return PackedByteArray([value & 0xff, (value >> 8) & 0xff, (value >> 16) & 0xff, (value >> 24) & 0xff])

static func _u64(value: int) -> PackedByteArray:
	return _u32(value & 0xffffffff) + _u32((value >> 32) & 0xffffffff)

static func _big(value: int) -> PackedByteArray:
	return PackedByteArray([(value >> 24) & 0xff, (value >> 16) & 0xff, (value >> 8) & 0xff, value & 0xff])

## Bytes with their length before them.
static func _sized(data: PackedByteArray) -> PackedByteArray:
	return _u32(data.size()) + data

static func _sha256(data: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish()

## A zip's check number (CRC-32) of some bytes. Godot has none to call, but
## its gzip packer writes one at the end of what it packs.
static func crc32(data: PackedByteArray) -> int:
	if data.is_empty(): return 0
	var packed := data.compress(FileAccess.COMPRESSION_GZIP)
	return packed.decode_u32(packed.size() - 8)

## The check number of two runs of bytes one after the other, from each run's
## own number and the second run's length (as zlib's crc32_combine does it).
static func crc32_joined(first: int, second: int, second_size: int) -> int:
	if second_size <= 0: return first
	var even: Array = []
	var odd: Array = [0xedb88320]
	for bit in 31: odd.append(1 << bit)
	even.resize(32)
	_square(even, odd)
	_square(odd, even)
	while true:
		_square(even, odd)
		if second_size & 1: first = _times(even, first)
		second_size >>= 1
		if second_size == 0: break
		_square(odd, even)
		if second_size & 1: first = _times(odd, first)
		second_size >>= 1
		if second_size == 0: break
	return (first ^ second) & 0xffffffff

static func _times(matrix: Array, vector: int) -> int:
	var sum := 0
	var index := 0
	while vector != 0:
		if vector & 1: sum ^= int(matrix[index])
		vector >>= 1
		index += 1
	return sum

static func _square(square: Array, matrix: Array) -> void:
	for index in 32: square[index] = _times(matrix, int(matrix[index]))
