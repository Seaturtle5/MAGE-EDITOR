class_name StoryFlow
extends RefCounted
## One story as a flow, read from left to right: what starts it, runs of text
## and actions, every check with a way out for each answer, the player's
## responses, fights, and where it ends or goes on. What follows a part stands
## to its right; what the ways out of a part lead to stand to its right too, one
## under the other, before whatever follows the part. The story's own line is
## broken like a line of text when it reaches the board's width.
## The board draws this for the story in focus; nothing here changes a file.

## More nodes than this and the parts further in are folded into one node each.
const MAX_NODES := 60
## Lines of text and actions told of in a run's tooltip.
const MAX_LINES := 5
## How wide a part is, the room between a part and what follows it, the room
## between two parts that stand under each other, and between two lines of the story.
const WIDTH := 192.0
const REACH := 36.0
const GAP := 14.0
const LINE_GAP := 34.0
## A part's own line, and a row under it for one of its ways out.
const HEAD := 30.0
const ROW := 24.0
const RUN := ["text", "effect", "show", "page_break", "play"]
## Letters of a line that are laid out; the rest is in its tooltip and in the side editor.
const SHOWN := 90
## What starts the stories that are part of other content: %s is that content's name.
const STARTS := {
	"talk": "When the player talks to %s", "use": "When the player uses %s", "encounter": "When the player meets %s in a fight",
	"victory": "When %s wins the fight", "defeated": "When %s is defeated", "enter": "When the player enters %s",
	"description": "When the player looks at %s", "scent": "When the player smells %s", "sex": "When the player has sex with %s",
	"presence": "While %s is at the player's place", "summon": "When %s is called to the party", "dismiss": "When %s is sent away",
	"gift": "When %s is given something", "attack": "When %s attacks", "each turn": "Every turn, while %s lasts", "ends": "When %s ends",
	"each round": "Every round of a fight with %s", "fight starts": "When a fight with %s starts", "intro": "When %s opens",
	"locked text": "When the player tries %s while it is locked", "going text": "When the player goes through %s",
}

## {name, kind, icon, title, line, keys, lines, rows, x, y, height}: x and y are counted from
## where the story's own part stands; `keys` are the blocks the node stands for (as
## StoryGraph.structure() names them) and `lines` the lines of the file that are its own
## (a check's conditions, not what they hold); a row is {text, muted, tip, port}
## where port is absent or says what its way out is: {kind: "next" | "response" | "continuation" | "play", ...}.
var nodes: Array[Dictionary] = []
## {from, port, to} between nodes and {from, port, story} to another story; from "start" is the story's own part.
var links: Array[Dictionary] = []
## How far the flow reaches to the right and down, and how many lines the story's own line was broken into.
var right := 0.0
var bottom := 0.0
var lines := 1
var folded := 0
## Where the part of a story this one leads to stands: {x, y} by story ID.
## Only stories whose part's height `place()` was told have one.
var slots: Dictionary = {}
## The width the story's own line is broken at.
var wrap := 1100.0

var _row: Dictionary
var _workspace: PackWorkspace
var _children: Dictionary = {}
var _is_menu := false
var _by_name: Dictionary = {}
## The flow as it is laid out: a list of {node, parts, ways} and {story, parts, ways},
## where each part is such a list again, one column further right, and `ways`
## names the way out each part is reached by (-1 when it is not one of the node's own).
var _items: Array = []
var _end := ""
var _slotted: Dictionary = {}
var _heights: Dictionary = {}

static var _kept: StoryFlow
static var _kept_mark := ""

## The flow of a story as the pack stands now: read once, for the board and the side editor alike.
static func of(row: Dictionary, workspace: PackWorkspace) -> StoryFlow:
	var d: FscParser.Definition = row.def
	var mark := "%s|%s|%s|%s|%d|%s|%d|%d" % [row.doc.path, d.type, d.id, d.mode, row.get("ordinal", 0), row.get("script_field", ""), workspace.revision, workspace.get_instance_id()]
	if _kept == null or mark != _kept_mark:
		_kept = build(row, workspace)
		_kept_mark = mark
	return _kept

static func build(row: Dictionary, workspace: PackWorkspace) -> StoryFlow:
	var flow := StoryFlow.new()
	flow._row = row
	flow._workspace = workspace
	flow._is_menu = (row.def.type == "menu" and not row.has("script_field")) or (row.has("script_field") and ContentDB.SCHEMA.get(row.def.type, {}).get(row.script_field, "") == "menu")
	for entry: Dictionary in StoryGraph.structure(row):
		if not flow._children.has(entry.parent): flow._children[entry.parent] = []
		flow._children[entry.parent].append(entry)
	var result := flow._sequence("", [["start", 0]], 0, {})
	flow._items = result.items
	var tails: Array = result.tails
	if not tails.is_empty():
		# Whatever runs to the end of the story meets here. From here the story
		# can be sent on to another one.
		var end := flow._node("end", "⏹", "Ends here", 0)
		end.rows.append({"text": "Back to the list of responses" if flow._is_menu else "The story is over.", "muted": true, "tip": ""})
		end.rows.append({"text": "➜ Then go on with…", "muted": true, "tip": "Drag this dot to another story to go on with it when this one is over.", "port": {"kind": "continuation"}})
		flow._size(end)
		flow._end = end.name
		for tail: Array in tails: flow.links.append({"from": tail[0], "port": tail[1], "to": end.name})
	flow.place()
	return flow

## Gives every node its place. `heights` holds what the board measured: a
## node's drawn height by its name, the story's own part as "start", and the part
## of a story it leads to as "story:" and its ID. Without them it reckons with
## the heights worked out from the rows. `wide` is the width to break the story's line at.
func place(heights: Dictionary = {}, wide: float = 0.0) -> void:
	_heights = heights
	if wide > 0.0: wrap = wide
	slots.clear()
	for entry: Dictionary in nodes:
		if heights.has(entry.name): entry.height = float(heights[entry.name])
	var top: Array = _items.duplicate()
	if not _end.is_empty(): top.append({"node": _end, "parts": [], "ways": []})
	# The story's own part stands first; what follows is put beside it, line by line.
	var x := WIDTH + REACH
	var y := 0.0
	var low := float(heights.get("start", HEAD))
	right = WIDTH
	lines = 1
	for item: Dictionary in top:
		var size := _measure(item)
		if size == Vector2.ZERO: continue
		if x > 0.0 and x + size.x > wrap:
			x = 0.0
			y = low + LINE_GAP
			lines += 1
		_put(item, x, y)
		right = maxf(right, x + size.x)
		low = maxf(low, y + size.y)
		x += size.x + REACH
	bottom = low

## How much room a part takes with everything its ways out lead to.
func _measure(item: Dictionary) -> Vector2:
	return _put(item, 0.0, 0.0, false)

## Puts a part at a place and what its ways out lead to beside it, each under the
## one before and level with its way out where there is room. Returns the room taken.
func _put(item: Dictionary, x: float, y: float, keep: bool = true) -> Vector2:
	var entry: Dictionary = {}
	var height := 0.0
	if item.has("story"):
		if not _heights.has("story:" + str(item.story)): return Vector2.ZERO
		height = float(_heights["story:" + str(item.story)])
		if keep: slots[str(item.story)] = {"x": x, "y": y}
	else:
		entry = node(str(item.node))
		height = float(entry.height)
		if keep:
			entry.x = x
			entry.y = y
	var low := height
	var at := 0.0
	var inner := 0.0
	for index in (item.parts as Array).size():
		var part: Array = item.parts[index]
		if part.is_empty(): continue
		var level := at
		if not entry.is_empty() and int(item.ways[index]) >= 0: level = maxf(at, _leaves(entry, int(item.ways[index])) - _enters(part[0]))
		var size := _put_sequence(part, x + WIDTH + REACH, y + level, keep)
		if size == Vector2.ZERO: continue
		inner = maxf(inner, size.x)
		low = maxf(low, level + size.y)
		at = level + size.y + GAP
	return Vector2(WIDTH + (REACH + inner if inner > 0.0 else 0.0), low)

## Puts the parts of one way one after the other, from left to right.
func _put_sequence(items: Array, x: float, y: float, keep: bool) -> Vector2:
	var at := x
	var tall := 0.0
	for item: Dictionary in items:
		var size := _put(item, at, y, keep)
		if size == Vector2.ZERO: continue
		tall = maxf(tall, size.y)
		at += size.x + REACH
	return Vector2(at - REACH - x, tall) if at > x else Vector2.ZERO

## The rows drawn under a part's own line, as places in its `rows`: every way
## out of a check, a list of responses or a fight; of any other part the ways
## after the first, which leaves from the part's own line.
func shown_rows(entry: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var rows: Array = entry.rows
	var first := true
	for index in rows.size():
		var line: Dictionary = rows[index]
		if entry.kind in ["if", "choices", "fight"]:
			if line.has("port") or (line.get("muted", false) and entry.kind == "choices") or (entry.kind == "fight" and index == 0): out.append(index)
		elif line.has("port"):
			if not first: out.append(index)
			first = false
	return out

## What a part says on its own line: {text, prose, more}, where `more` counts the blocks it holds beyond the one named.
func head(entry: Dictionary) -> Dictionary:
	match str(entry.kind):
		"run":
			for line: Dictionary in entry.rows:
				if line.get("muted", false) or line.get("port", {}).get("kind", "") == "play": continue
				return {"text": str(line.text), "prose": line.get("prose", false), "more": (entry.keys as Array).size() - 1}
			return {"text": "Plays a story" if (entry.keys as Array).size() == 1 else "Plays stories", "prose": false, "more": 0}
		"end": return {"text": "Back to the responses" if _is_menu else "The story is over", "prose": false, "more": 0}
	return {"text": str(entry.title), "prose": false, "more": 0}

## How far under a node's top the line of one of its ways out leaves it.
func _leaves(entry: Dictionary, way: int) -> float:
	var seen := 0
	var shown := shown_rows(entry)
	for index in (entry.rows as Array).size():
		if not entry.rows[index].has("port"): continue
		if seen == way:
			var at := shown.find(index)
			return HEAD * 0.5 if at < 0 else HEAD + at * ROW + ROW * 0.5
		seen += 1
	return HEAD * 0.5

## How far under its top a line enters a part.
func _enters(_item: Dictionary) -> float:
	return HEAD * 0.5

## The place kept for the card of a story the flow leads to: the first way to it has one.
func _slot(story: String) -> Array:
	if story.is_empty() or _slotted.has(story): return []
	_slotted[story] = true
	return [{"story": story, "parts": [], "ways": []}]

func node(name: String) -> Dictionary:
	return _by_name.get(name, {})

## What a way out of a node is: {} when it has none there.
func port(name: String, index: int) -> Dictionary:
	var at := 0
	for row: Dictionary in node(name).get("rows", []):
		if not row.has("port"): continue
		if at == index: return row.port
		at += 1
	return {}

## The row a way out of a node belongs to (with `part`, the response, answer or
## result it stands for, where it has one): {} when the node has no such way.
func way(name: String, index: int) -> Dictionary:
	var at := 0
	for row: Dictionary in node(name).get("rows", []):
		if not row.has("port"): continue
		if at == index: return row
		at += 1
	return {}

## The node a line of the file belongs to, or "".
func node_at(line: int) -> String:
	for entry: Dictionary in nodes:
		if line in entry.lines: return entry.name
	return ""

## The node that stands for a block, or "" (a block further in than the board draws has none).
func node_of(key: String) -> String:
	for entry: Dictionary in nodes:
		if key in entry.keys: return entry.name
	return ""

## The stories this one leads to, by ID.
func targets() -> Array:
	var out: Array = []
	for link: Dictionary in links:
		if link.has("story") and link.story not in out: out.append(link.story)
	return out

func _node(kind: String, icon: String, title: String, line: int) -> Dictionary:
	var entry := {"name": "flow_%d" % nodes.size(), "kind": kind, "icon": icon, "title": title, "line": line, "keys": [], "lines": [], "rows": [], "x": 0.0, "y": 0.0, "height": 0.0}
	nodes.append(entry)
	_by_name[entry.name] = entry
	return entry

## How tall a node is drawn: its own line, and a row for each way out shown under it.
func _size(entry: Dictionary) -> void:
	entry.height = HEAD + ROW * shown_rows(entry).size()

## The output port a row of a node is.
func _port_index(entry: Dictionary, row_index: int) -> int:
	var at := 0
	for index in row_index:
		if entry.rows[index].has("port"): at += 1
	return at

## Reads the blocks inside `parent`, reached from `tails` ([node, port] pairs),
## into nodes. Returns them as they are laid out (see `_items`) and the ways out
## that run on to whatever follows.
func _sequence(parent: String, tails: Array, depth: int, option: Dictionary) -> Dictionary:
	var kids: Array = _children.get(parent, [])
	var items: Array = []
	var index := 0
	while index < kids.size():
		var entry: Dictionary = kids[index]
		var kind: String = entry.node.kind
		if nodes.size() >= MAX_NODES:
			# Too much to draw: the rest of this part is one node that opens in the side editor.
			var rest := kids.size() - index
			var more := _node("more", "⋯", "%d more block%s" % [rest, "" if rest == 1 else "s"], int(entry.line))
			for at in range(index, kids.size()):
				more.keys.append(kids[at].key)
				more.lines.append_array(range(int(kids[at].line), int(kids[at].end_line)))
			more.rows.append({"text": "Shown in the blocks on the right", "muted": true, "tip": "This story is long: the board draws its first parts. Click to find these blocks in the side editor.", "port": {"kind": "next"}})
			_size(more)
			folded += rest
			for tail: Array in tails: links.append({"from": tail[0], "port": tail[1], "to": more.name})
			items.append({"node": more.name, "parts": [], "ways": []})
			return {"items": items, "tails": [[more.name, 0]]}
		if kind in RUN:
			var run: Array = []
			while index < kids.size() and str(kids[index].node.kind) in RUN:
				run.append(kids[index])
				index += 1
			var made := _run(run)
			for tail: Array in tails: links.append({"from": tail[0], "port": tail[1], "to": made.name})
			tails = [[made.name, 0]]
			var item := {"node": made.name, "parts": [], "ways": []}
			# A story it plays stands beside it.
			for row_index in (made.rows as Array).size():
				var line: Dictionary = made.rows[row_index]
				if line.get("port", {}).get("kind", "") != "play": continue
				var played := _slot(StoryGraph.play_target(line.port.node))
				if played.is_empty(): continue
				(item.parts as Array).append(played)
				(item.ways as Array).append(_port_index(made, row_index))
			items.append(item)
			continue
		index += 1
		if kind == "goto":
			var target: String = entry.node.target
			var last := index == kids.size()
			for tail: Array in tails:
				# A way that ends in "go to" can be sent elsewhere by dragging its dot.
				var way := port(tail[0], tail[1])
				if way.get("kind", "") == "next" and last:
					if depth == 0: way.kind = "continuation"
					elif not option.is_empty() and depth == 1 and bool(StoryGraph.transition(option).editable):
						way.kind = "response"
						way.line = int(option.line)
				if target not in ["end", "back"]: links.append({"from": tail[0], "port": tail[1], "story": target})
			if target not in ["end", "back"] and not tails.is_empty():
				# The story it goes to stands where the way to it leaves: as what this
				# part holds, or beside the node before it.
				var place_for := _slot(target)
				if not place_for.is_empty():
					if items.is_empty(): items.append_array(place_for)
					else:
						(items[-1].parts as Array).append(place_for)
						(items[-1].ways as Array).append(int(tails[0][1]) if tails[0][0] == items[-1].get("node", "") else -1)
			if target in ["end", "back"] and not tails.is_empty():
				var stop := _node("stop", "⏹" if target == "end" else "↩", "Ends here" if target == "end" else "Goes back", int(entry.line))
				stop.keys.append(entry.key)
				stop.lines.append(int(entry.line))
				stop.rows.append({"text": "The story is over." if target == "end" else "Back to the conversation it came from.", "muted": true, "tip": ""})
				_size(stop)
				for tail: Array in tails: links.append({"from": tail[0], "port": tail[1], "to": stop.name})
				items.append({"node": stop.name, "parts": [], "ways": []})
			tails = []
			continue
		if kind not in ["if", "fight", "choices"]: continue
		var parts: Array = _children.get(entry.key, [])
		var made: Dictionary
		match kind:
			"if":
				made = _node("if", "◇", "Check", int(entry.line))
				made.rows.append({"text": "Which of these holds?", "muted": true, "tip": "The first line that holds is followed."})
				for part: Dictionary in parts:
					var condition: String = part.node.condition
					var words := BlockCatalog.condition_sentence(condition, _workspace) if not condition.is_empty() else ""
					made.rows.append({"text": ("If " + _lower(words)).left(SHOWN) if not condition.is_empty() else "Otherwise", "tip": ("Only if " + _lower(words) + ".") if not condition.is_empty() else "When none of the lines above holds.", "port": {"kind": "next"}, "part": part.key})
				if not (entry.node["else"] is Array):
					made.rows.append({"text": "Otherwise: carries on", "muted": true, "tip": "When none of the lines above holds, the story goes on with what follows.", "port": {"kind": "next"}, "through": true})
			"fight":
				made = _node("fight", "⚔", "Fight", int(entry.line))
				made.rows.append({"text": "Against " + BlockCatalog.content_label("creature", str(entry.node.creature), _workspace), "tip": "The story waits here until the fight is over."})
				for part: Dictionary in parts:
					made.rows.append({"text": StoryEditor.OUTCOMES.get(str(part.node.label), str(part.node.label).capitalize()), "tip": "What happens after this result.", "port": {"kind": "next"}, "part": part.key})
				if parts.size() < 3:
					made.rows.append({"text": "Any other result: carries on", "muted": true, "tip": "After a result without its own part, the story goes on with what follows.", "port": {"kind": "next"}, "through": true})
			"choices":
				made = _node("choices", "☰", "The player chooses", int(entry.line))
				for part: Dictionary in parts:
					var condition: String = part.node.get("condition", "")
					var editable: bool = StoryGraph.transition(part.node).editable
					made.rows.append({"text": "› " + str(part.node.label) + ("  ◈" if not condition.is_empty() else ""), "tip": "A response the player can choose." + (" Offered only if " + _lower(BlockCatalog.condition_sentence(condition, _workspace)) + "." if not condition.is_empty() else "") + (" Drag its dot to a story to go there." if editable else ""), "port": {"kind": "response", "line": int(part.node.line)} if editable else {"kind": "next"}, "part": part.key})
				if parts.is_empty(): made.rows.append({"text": "No responses yet", "muted": true, "tip": ""})
		# The responses are the blocks of a list of responses; a check or a fight is one block.
		if kind == "choices" and not parts.is_empty():
			for part: Dictionary in parts: made.keys.append(part.key)
		else: made.keys.append(entry.key)
		made.lines.append(int(entry.line))
		for part: Dictionary in parts: made.lines.append(int(part.line))
		_size(made)
		for tail: Array in tails: links.append({"from": tail[0], "port": tail[1], "to": made.name})
		var item := {"node": made.name, "parts": [], "ways": []}
		items.append(item)
		var outs: Array = []
		for row_index in (made.rows as Array).size():
			var line: Dictionary = made.rows[row_index]
			if not line.has("port"): continue
			var from := [made.name, _port_index(made, row_index)]
			if line.get("through", false):
				outs.append(from)
				continue
			var part_entry: Dictionary = {}
			for part: Dictionary in parts:
				if part.key == line.part: part_entry = part
			var inner := _sequence(str(line.part), [from], depth + 1, part_entry.node if kind == "choices" else {})
			(item.parts as Array).append(inner.items)
			(item.ways as Array).append(int(from[1]))
			# After a response of a conversation the list shows again: nothing runs on.
			if not (kind == "choices" and _is_menu and depth == 0): outs.append_array(inner.tails)
		tails = outs
	return {"items": items, "tails": tails}

## A run of text and actions as one node: its first lines, and how much more there is.
func _run(run: Array) -> Dictionary:
	var texts := 0
	for entry: Dictionary in run:
		if entry.node.kind == "text": texts += 1
	var made := _node("run", "💬" if texts > 0 else "⚙", "Text" if texts > 0 else "Actions", int(run[0].line))
	var shown := 0
	for entry: Dictionary in run:
		made.keys.append(entry.key)
		made.lines.append_array(range(int(entry.line), maxi(int(entry.end_line), int(entry.line) + 1)))
		var item: Dictionary = entry.node
		var line := {"text": "", "tip": "", "line": int(entry.line)}
		match str(item.kind):
			"text":
				# Two lines are shown: only the start is put in words (a long passage is slow to lay out).
				var source := str(item.text)
				var words := Wording.words(source.left(SHOWN * 2) if source.length() > SHOWN * 2 else source, _workspace)
				line.text = "“" + (words.left(SHOWN) + "…" if words.length() > SHOWN else words + "”")
				line.tip = words.left(400)
				line.prose = true
			"effect":
				var read := BlockCatalog.read_line(str(item.text))
				line.text = (str(read.entry.icon) if not read.is_empty() else "🔒") + " " + BlockCatalog.sentence(str(item.text), _workspace)
				line.tip = line.text
				if str(line.text).length() > SHOWN: line.text = str(line.text).left(SHOWN) + "…"
			"show": line.text = "🖼 Shows " + (BlockCatalog.content_label("image", str(item.image), _workspace) if not str(item.image).is_empty() else "no picture")
			"page_break": line.text = "⏸ Waits for the player"
			"play":
				var target := StoryGraph.play_target(item)
				line.text = "▶ Plays " + (BlockCatalog.content_label("scene", target, _workspace) if not target.is_empty() else str(item.target))
				line.tip = "Plays another story, then comes back here. Drag its dot to play a different story."
				if not target.is_empty(): line.port = {"kind": "play", "node": item}
		# The first row carries the way on; a played story keeps a row of its own.
		if shown >= MAX_LINES and not line.has("port"): continue
		if (made.rows as Array).is_empty() and line.has("port"): made.rows.append({"text": "In order:", "muted": true, "tip": "", "port": {"kind": "next"}})
		if (made.rows as Array).is_empty(): line.port = {"kind": "next"}
		made.rows.append(line)
		shown += 1
	if run.size() > shown: made.rows.append({"text": "+ %d more" % (run.size() - shown), "muted": true, "tip": "The rest is in the blocks on the right."})
	_size(made)
	for row_index in (made.rows as Array).size():
		var line: Dictionary = made.rows[row_index]
		if line.get("port", {}).get("kind", "") == "play": links.append({"from": made.name, "port": _port_index(made, row_index), "story": StoryGraph.play_target(line.port.node)})
	return made

static func _lower(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1) if text.length() > 1 and text.substr(1, 1) == text.substr(1, 1).to_lower() else text

## What starts a story, in sentences: an event's trigger, what the story is a
## part of, or the stories that lead to it.
static func starts(row: Dictionary, workspace: PackWorkspace) -> Array[String]:
	var out: Array[String] = []
	var d: FscParser.Definition = row.def
	var key := StoryBlocks.script_key(row)
	var owner := Wording.title(row)
	if d.type == "event" and key == "play":
		var found: String = d.fields["found by"].value if d.fields.has("found by") else ""
		for sentence: String in (EventTriggers.describe(workspace, found) if not found.is_empty() else "Started by another story").split("\nOR "): out.append(sentence)
		var needs: String = d.fields["requires"].value if d.fields.has("requires") else ""
		if not needs.is_empty(): out.append("Only if " + _lower(EventTriggers.describe_condition(workspace, needs)))
		var repeat: String = d.fields["repeat"].value if d.fields.has("repeat") else ""
		out.append({"": "Happens once", "once": "Happens once", "always": "Every time", "until resolved": "Until a story finishes it"}.get(repeat, "Repeats: " + repeat))
		if d.fields.has("active") and d.fields["active"].value == "no": out.append("Off until a story turns it on")
		return out
	if d.type == "hook":
		var moment: String = d.fields["on"].value if d.fields.has("on") else ""
		out.append(VisualDetails.MOMENT_WORDS.get(moment, "At the moment: " + moment) if not moment.is_empty() else "No moment chosen yet")
		return out
	if d.type in ["scene", "menu", "text"] and not row.has("script_field"):
		var seen := leads(row, workspace)
		for index in mini(seen.size(), 3): out.append(str(seen[index].text))
		if seen.size() > 3: out.append("and %d more stories" % (seen.size() - 3))
		if out.is_empty(): out.append("⚠ Nothing leads here yet" if not workspace.is_used(d.id) else "Used by other content")
		return out
	if STARTS.has(key): out.append(str(STARTS[key]) % owner)
	else: out.append("%s of %s" % [StoryEditor.story_name(row), owner])
	return out

## The stories that lead to a story, each once: {text, row}, where the text is
## the sentence `starts()` says of it and the row what to open to see it.
static func leads(row: Dictionary, workspace: PackWorkspace) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d: FscParser.Definition = row.def
	if d.type not in ["scene", "menu", "text"] or row.has("script_field"): return out
	var seen: Dictionary = {}
	for link: Dictionary in workspace.links_touching(d.id):
		if link.target != d.id or link.from.def.id == d.id: continue
		var from := Wording.title(link.from) + (" · " + StoryEditor.story_name(link.from) if link.from.has("script_field") else "")
		if seen.has(from): continue
		seen[from] = true
		out.append({"text": "After " + from, "row": link.from})
	return out