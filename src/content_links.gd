class_name ContentLinks
extends RefCounted
## How content is connected: what a definition mentions and what mentions it,
## in every loaded pack, with each mention put in plain words. A pure model:
## nothing here changes a file or draws.
##
## A mention is a line of one definition that names another by its ID. What
## kind of content the word means is read from the line through the block
## catalog (the feat in "give the feat X", the creature in "fight X:"), so a
## creature and a body form that share an ID are told apart, and a word that
## only happens to equal an ID (a fixed word of an action) is not a mention.

## Content with a story of its own, which "-> X" and "play X" can lead to.
const STORY_TYPES := ["scene", "menu", "event", "text", "epilogue", "captivity", "character", "creature", "item", "location"]
## Kinds that start by themselves: nothing has to lead to them.
const SELF_STARTING := ["event", "hook", "ending", "scenario", "command", "help", "filter", "level", "interest", "pack", "values", "image", "region", "zone", "cheat", "cheat_tab", "cheat_rules"]
## Kinds a bare word never means (`player.hp` does not point at the saved values named "player").
const NEVER_MEANT := ["values", "pack", "file"]

static var _token := RegEx.create_from_string("[a-z0-9_][a-z0-9_-]*")
static var _field := RegEx.create_from_string("^([a-z][a-z ]*?):\\s+(.*)$")
static var _if_tag := RegEx.create_from_string("\\[if ([^\\[\\]]+)\\]")

## Whether `text` holds `word` as a whole word that could name content (in
## "adam.trust" only the owner "adam" does).
static func has_word(text: String, word: String) -> bool:
	if word not in text: return false
	for matched: RegExMatch in _token.search_all(text):
		if matched.get_string() == word and (matched.get_start() == 0 or text[matched.get_start() - 1] != "."): return true
	return false

## What a word means in the slots of a line the catalog read:
## {ok: false} when it stands in no slot that holds content,
## {ok: true, types: [...]} with the kinds it can be ([]: any kind).
static func _slot_types(read: Dictionary, word: String) -> Dictionary:
	if read.is_empty(): return {"ok": true, "types": []}
	var types: Array = []
	var found := false
	for slot: Dictionary in read.entry.slots:
		var value := str(read.slots.get(slot.name, ""))
		if value.is_empty() or not has_word(value, word): continue
		var kind: String = slot.kind
		if ContentDB.SCHEMA.has(kind): types.append(kind)
		elif kind.begins_with("ids.") and ContentDB.SCHEMA.has(kind.substr(4)): types.append(kind.substr(4))
		elif kind.begins_with("word.") and ContentDB.SCHEMA.has(kind.substr(5)): types.append(kind.substr(5))
		elif kind == "script": types.append_array(STORY_TYPES)
		elif kind in ["who", "holder", "father"]: types.append_array(["character", "creature"])
		elif kind.begins_with("value") or kind in ["expr", "exprs", "amount", "token"]: return {"ok": true, "types": []}  # the owner of a value: any kind
		else: continue
		found = true
	return {"ok": found, "types": types}

static func _condition_types(text: String, word: String) -> Dictionary:
	var leaves: Array = []
	_leaves(BlockCatalog.condition_tree(text), leaves)
	var types: Array = []
	var found := false
	for leaf: String in leaves:
		if not has_word(leaf, word): continue
		var meant_here := _slot_types(BlockCatalog.read_predicate(leaf), word)
		if not meant_here.ok: continue
		if meant_here.types.is_empty(): return {"ok": true, "types": []}
		found = true
		types.append_array(meant_here.types)
	return {"ok": found, "types": types}

static func _leaves(tree: Dictionary, into: Array) -> void:
	match str(tree.op):
		"all", "any":
			for item: Dictionary in tree.items: _leaves(item, into)
		"not": _leaves(tree.item, into)
		_: into.append(str(tree.text))

static var _meant_kept: Dictionary = {}

## What `word` means in one line of a definition (the line without its indent).
static func meant(clean: String, word: String) -> Dictionary:
	var key := word + "\n" + clean
	if _meant_kept.has(key): return _meant_kept[key]
	var meaning := _meant(clean, word)
	if _meant_kept.size() > 60000: _meant_kept.clear()
	_meant_kept[key] = meaning
	return meaning

static func _meant(clean: String, word: String) -> Dictionary:
	if clean.begins_with("~"): return _slot_types(BlockCatalog.read_line(clean.substr(1).strip_edges()), word)
	if clean.begins_with("fight ") and clean.ends_with(":"): return {"ok": true, "types": ["creature"]}
	if clean.begins_with("->") or clean.begins_with("play "): return {"ok": true, "types": STORY_TYPES}
	if (clean.begins_with("if ") or clean.begins_with("else if ")) and clean.ends_with(":"):
		return _condition_types(clean.trim_suffix(":").trim_prefix("else ").trim_prefix("if ").strip_edges(), word)
	if clean.begins_with("* "):
		for tag: RegExMatch in _if_tag.search_all(clean):
			if has_word(tag.get_string(1), word): return _condition_types(tag.get_string(1), word)
		return {"ok": true, "types": []}
	var named := _field.search(clean)
	if named != null:
		var key := named.get_string(1)
		if VisualDetails.REFERENCES.has(key): return {"ok": true, "types": VisualDetails.REFERENCES[key]}
		if not Condition.compile(named.get_string(2)).has("error"): return _condition_types(named.get_string(2), word)
	return {"ok": true, "types": []}

## One row per kind of content with this ID: the defining one, else an extension.
static func _defined(workspace: PackWorkspace, id: String) -> Array:
	var by_type: Dictionary = {}
	for candidate: Dictionary in workspace.rows_with_id(id):
		var type: String = candidate.def.type
		if type in NEVER_MEANT: continue
		if not by_type.has(type) or (by_type[type].def.mode == "extend" and candidate.def.mode != "extend"): by_type[type] = candidate
	return by_type.values()

## The mentions of `word` in a block, for content of kind `type`: [{line, text}].
static func _mentions_in(workspace: PackWorkspace, user: Dictionary, word: String, type: String) -> Array:
	var out: Array = []
	var found: Dictionary = workspace._block_words(user.doc.block(user.def))
	for at: int in found.words.get(word, []):
		var clean: String = found.lines[at][1]
		var meaning := meant(clean, word)
		if not meaning.ok or (not meaning.types.is_empty() and type not in meaning.types): continue
		out.append({"line": int(user.def.line) + int(found.lines[at][0]), "text": clean})
	return out

## Everything one definition mentions: [{row, uses: [{line, text}]}], one entry
## for each piece of content meant, in the order it is first mentioned.
static func outgoing(workspace: PackWorkspace, row: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var found: Dictionary = workspace._block_words(row.doc.block(row.def))
	for word: String in found.words:
		if word == row.def.id: continue
		for candidate: Dictionary in _defined(workspace, word):
			var uses := _mentions_in(workspace, row, word, candidate.def.type)
			if not uses.is_empty(): out.append({"row": candidate, "uses": uses})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.uses[0].line) < int(b.uses[0].line))
	return out

## Which files of the other packs hold each ID: made once for the loaded packs
## on another thread (`prepare`), so looking up what mentions a piece of
## content reads only the few files that do. Until it is there, and for an ID
## made since, every file's text is searched instead.
static var _index: Dictionary = {}
static var _index_known: Dictionary = {}
static var _index_key := "-"
static var _index_thread: Thread
static var _index_job_key := ""
static var _index_result: Dictionary = {}

## Starts the index for the packs loaded now, unless it is there or under way.
static func prepare(workspace: PackWorkspace) -> void:
	_adopt_index()
	var key := workspace._reference_cache_key
	if key == _index_key or _index_thread != null or key.is_empty(): return
	var paths: PackedStringArray = []
	var texts: Array[String] = []
	var known: Dictionary = {}
	for path: String in workspace.documents:
		var doc: PackDocument = workspace.documents[path]
		if doc.writable: continue
		paths.append(path)
		texts.append(doc.text)
	for row: Dictionary in workspace.rows: known[row.def.id] = true
	if paths.is_empty():
		_index = {}
		_index_known = known
		_index_key = key
		return
	_index_job_key = key
	_index_thread = Thread.new()
	_index_thread.start(_index_job.bind(paths, texts, known))

static func _index_job(paths: PackedStringArray, texts: Array[String], known: Dictionary) -> void:
	var out: Dictionary = {}
	# Every run of other characters becomes one space, so the words can be split off at once.
	var other := RegEx.create_from_string("[^a-z0-9_]+")
	for at in texts.size():
		var seen: Dictionary = {}
		for word: String in other.sub(texts[at], " ", true).split(" ", false):
			if seen.has(word) or not known.has(word): continue
			seen[word] = true
			if out.has(word): out[word].append(paths[at])
			else: out[word] = PackedStringArray([paths[at]])
	_index_result = {"index": out, "known": known}

## Takes the finished index over; true while one is still being made.
static func _adopt_index() -> bool:
	if _index_thread == null: return false
	if _index_thread.is_alive(): return true
	_index_thread.wait_to_finish()
	_index_thread = null
	_index = _index_result.get("index", {})
	_index_known = _index_result.get("known", {})
	_index_key = _index_job_key
	_index_result = {}
	return false

## Waits for an index under way (before the editor closes, and in tests).
static func settle() -> void:
	if _index_thread != null:
		_index_thread.wait_to_finish()
		_index_thread = null
		_index = _index_result.get("index", {})
		_index_known = _index_result.get("known", {})
		_index_key = _index_job_key
		_index_result = {}

## The files of the other packs that may mention an ID.
static func _files_with(workspace: PackWorkspace, id: String) -> Array:
	_adopt_index()
	# A word with "-" or "." is split by the index; an ID made after it was built is not in it.
	if _index_key == workspace._reference_cache_key and _index_known.has(id) and "-" not in id and "." not in id: return Array(_index.get(id, PackedStringArray()))
	var out: Array = []
	for path: String in workspace.documents:
		var doc: PackDocument = workspace.documents[path]
		if not doc.writable and id in doc.text: out.append(path)
	return out

## Everything that mentions one definition, in every loaded pack:
## [{row, uses: [{line, text}]}]. An extension of it in another pack counts
## (its uses then hold the extension's header).
static func incoming(workspace: PackWorkspace, row: Dictionary) -> Array[Dictionary]:
	var id: String = row.def.id
	var type: String = row.def.type
	# Kept until something changes: going back to a page costs nothing.
	var kept_key := "%d|%d|%s|%s|%d|%s|%s|%s" % [workspace.get_instance_id(), workspace.revision, workspace._reference_cache_key, row.doc.path, int(row.def.line), type, id, row.def.mode]
	if _incoming_kept.has(kept_key): return _incoming_kept[kept_key]
	var out: Array[Dictionary] = []
	var timing := Perf.start()
	for path: String in workspace._own_rows:
		for user: Dictionary in workspace._rows_using(path, id):
			if user.def.id == id and user.def.type == type:
				if user.def.mode == "extend" and not (user.doc.path == row.doc.path and user.def.line == row.def.line): out.append({"row": user, "uses": [{"line": int(user.def.line), "text": "== extend"}]})
				continue
			var uses := _mentions_in(workspace, user, id, type)
			if not uses.is_empty(): out.append({"row": user, "uses": uses})
	Perf.stop("links: own pack", timing)
	timing = Perf.start()
	# In the other packs: the lines that hold the ID as a whole word ("ace" is
	# not in "face"), found in each file's text in one go; only those lines are read.
	var whole := RegEx.create_from_string("(?<![a-z0-9_.-])" + id.replace(".", "\\.") + "(?![a-z0-9_-])")
	for path: String in _files_with(workspace, id):
		if not workspace.documents.has(path): continue
		var doc: PackDocument = workspace.documents[path]
		if doc.writable: continue
		var hits := whole.search_all(doc.text)
		if hits.is_empty(): continue
		var entries: Array = workspace._reference_rows_of(path).duplicate()
		entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.def.line < b.def.line)
		var lines := doc.lines()
		var at := 0
		for user: Dictionary in entries:
			var span := doc.block_range(user.def)
			while at < hits.size() and hits[at].get_start() < span.x: at += 1
			if at >= hits.size(): break
			var uses: Array = []
			var last := -1
			while at < hits.size() and hits[at].get_start() < span.y:
				var number := doc.line_at(hits[at].get_start())
				at += 1
				if number == last or number == int(user.def.line): continue
				last = number
				var raw := lines[number - 1].trim_suffix("\r")
				var clean := raw.strip_edges()
				if clean.is_empty() or clean.begins_with("//") or not has_word(ContentTools.code_text(raw), id): continue
				var meaning := meant(clean, id)
				if meaning.ok and (meaning.types.is_empty() or type in meaning.types): uses.append({"line": number, "text": clean})
			if user.def.id == id and user.def.type == type:
				if user.def.mode == "extend": out.append({"row": user, "uses": [{"line": int(user.def.line), "text": "== extend"}]})
			elif not uses.is_empty(): out.append({"row": user, "uses": uses})
	Perf.stop("links: other packs", timing)
	if _incoming_kept.size() > 40: _incoming_kept.clear()
	_incoming_kept[kept_key] = out
	return out

static var _incoming_kept: Dictionary = {}

## One mention in plain words: what the line of `user` does with the content it names.
static func describe(workspace: PackWorkspace, user: Dictionary, text: String) -> String:
	var clean := text.strip_edges()
	if clean == "== extend": return "Adds to it from the pack “%s”" % str(user.get("pack", ""))
	if clean.begins_with("~"): return BlockCatalog.sentence(clean.substr(1).strip_edges(), workspace)
	if clean.begins_with("fight ") and clean.ends_with(":"):
		var who := clean.trim_prefix("fight ").trim_suffix(":").get_slice(" ", 0).trim_suffix(",")
		return "Starts a fight with " + _title(workspace, "creature", who)
	if clean.begins_with("->"): return "Goes on to " + _story_title(workspace, clean.substr(2).strip_edges())
	if clean.begins_with("play "): return "Plays %s, then comes back" % _story_title(workspace, clean.substr(5).strip_edges().get_slice(" ", 0))
	if (clean.begins_with("if ") or clean.begins_with("else if ")) and clean.ends_with(":"):
		return "Checks: " + BlockCatalog.condition_sentence(clean.trim_suffix(":").trim_prefix("else ").trim_prefix("if ").strip_edges(), workspace)
	if clean.begins_with("* "):
		var label := clean.substr(2)
		var tag := _if_tag.search(clean)
		for cut: String in [" -- ", " ["]:
			if cut in label: label = label.left(label.find(cut))
		if tag != null: return "The response “%s” is offered only if %s" % [label.strip_edges(), _lower(BlockCatalog.condition_sentence(tag.get_string(1), workspace))]
		return "In the response “%s”" % label.strip_edges()
	var named := _field.search(clean)
	if named != null:
		var key := named.get_string(1)
		var kind: String = ContentDB.SCHEMA.get(user.def.type, {}).get(key, "")
		if not kind.is_empty():
			var title: String = AuthoringCatalog.property(user.def.type, key, kind).title
			var value := named.get_string(2)
			if VisualDetails.REFERENCES.has(key):
				var names: Array[String] = []
				for part: String in value.split(","): names.append(_title(workspace, VisualDetails.REFERENCES[key][0], part.strip_edges()))
				return "%s: %s" % [title, ", ".join(names)]
			if not Condition.compile(value).has("error"): return "%s: %s" % [title, _lower(BlockCatalog.condition_sentence(value, workspace))]
			return "%s: %s" % [title, value]
	var prose := Wording.prose(clean)
	return "In its text: “%s”" % (prose if prose.length() <= 90 else prose.left(88) + "…")

static func _lower(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)

static func _title(workspace: PackWorkspace, type: String, id: String) -> String:
	var title := workspace.title_of(type, id)
	return "“%s”" % (title if not title.is_empty() else Wording.readable(id))

static func _story_title(workspace: PackWorkspace, id: String) -> String:
	for candidate: Dictionary in workspace.rows_with_id(id):
		if candidate.def.type not in NEVER_MEANT: return "“%s”" % Wording.title(candidate)
	return "“%s”" % Wording.readable(id)

## Content of the working pack that nothing mentions, though something has to
## lead to it before a player meets it: [row], in the library's order.
static func loose_ends(workspace: PackWorkspace) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var used := workspace.uses_index()
	for row: Dictionary in workspace.rows:
		if not row.doc.writable or row.def.mode == "extend" or row.def.type in SELF_STARTING or row.def.type in NEVER_MEANT or str(row.def.type).ends_with("_rules"): continue
		# Met through where it lives or is found, with nothing else naming it.
		if row.def.fields.has("lives at") or row.def.fields.has("found in") or row.def.fields.has("found by"): continue
		if "." in str(row.def.id) and not workspace.rows_with_id(str(row.def.id).get_slice(".", 0)).is_empty(): continue  # a character's own story belongs to the character
		var mentioned := false
		for use: Dictionary in used.get(row.def.id, []):
			if not (use.row.doc.path == row.doc.path and use.row.def.line == row.def.line):
				mentioned = true
				break
		if not mentioned: out.append(row)
	return out
