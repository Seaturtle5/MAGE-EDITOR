class_name FlowBubbles
extends Control
## Shows which way the board's connections lead: small bubbles float along
## every line from where it starts to where it goes. With `still` set (the
## Reduce motion switch) the lines carry arrowheads instead, which do not move.
## It lies over the board, takes no input and draws only lines that are in view.

## Pixels between two bubbles on a line, and how far they float in a second.
const SPACING := 58.0
const SPEED := 34.0
## Bubbles are drawn this many times a second: enough to float, light on the processor.
const RATE := 30.0
## Two lines nearer than this run side by side.
const NEAR := 13.0

var graph: GraphEdit
var still := false
## The lines as drawn last: [{points, lengths, total, colour, quiet}], kept while the board does not move.
## `quiet` holds the stretches ([from, to] along the line) where it runs beside
## another line of the same node: there only one of them carries bubbles.
var lines: Array[Dictionary] = []
## Where the nodes stand: a line runs behind them, and so do its bubbles.
var _nodes: Array[Rect2] = []
## Where something dragged over the board would land: {} for nowhere, {"wire":
## [from, port, to]} for a line, {"after": Rect2} for the right edge of a part.
var mark: Dictionary = {}:
	set(value):
		if value == mark: return
		mark = value
		queue_redraw()
## Where the game went the last time it was played: {} for nowhere, or
## {"wires": [[from, port, to]], "nodes": [names]}.
var played: Dictionary = {}:
	set(value):
		if value == played: return
		played = value
		queue_redraw()
var _mark := ""
var _time := 0.0
var _since := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	if graph == null or not is_visible_in_tree(): return
	_time += delta
	_since += delta
	if _since < 1.0 / RATE: return
	_since = 0.0
	var mark := _board_mark()
	if mark != _mark:
		_mark = mark
		_measure()
		queue_redraw()
	elif not still and not lines.is_empty(): queue_redraw()

## The board has just moved its nodes: the lines are measured again at the next frame, not a moment later.
func hurry() -> void:
	_since = 1.0

## What the lines depend on, as text: they are measured again only when it changes.
func _board_mark() -> String:
	var links := graph.get_connection_list()
	var sum := Vector2.ZERO
	var count := 0
	for child: Node in graph.get_children():
		if child is GraphNode:
			sum += (child as GraphNode).position + (child as GraphNode).size
			count += 1
	return "%s|%s|%s|%d|%d|%s|%s" % [graph.scroll_offset, graph.zoom, sum, count, links.size(), links.hash(), size]

## Where a line runs on the board, from the node it leaves to the node it enters.
func _measure() -> void:
	lines.clear()
	_nodes.clear()
	for child: Node in graph.get_children():
		if child is GraphNode and (child as GraphNode).visible: _nodes.append(Rect2((child as GraphNode).position, (child as GraphNode).size * graph.zoom).grow(-5.0))
	var view := Rect2(Vector2.ZERO, size).grow(40.0)
	for link: Dictionary in graph.get_connection_list():
		var from := graph.get_node_or_null(NodePath(link.from_node)) as GraphNode
		var to := graph.get_node_or_null(NodePath(link.to_node)) as GraphNode
		if from == null or to == null or int(link.from_port) >= from.get_output_port_count() or int(link.to_port) >= to.get_input_port_count(): continue
		# The board is asked for the line as it draws it: in its own measure times
		# its zoom, which is then moved to where the board is scrolled to.
		var start := (from.position_offset + from.get_output_port_position(link.from_port)) * graph.zoom
		var end := (to.position_offset + to.get_input_port_position(link.to_port)) * graph.zoom
		var points := graph.get_connection_line(start, end)
		if points.size() < 2: continue
		var reach := Rect2(points[0] - graph.scroll_offset, Vector2.ZERO)
		for index in points.size():
			points[index] -= graph.scroll_offset
			reach = reach.expand(points[index])
		if not view.intersects(reach.grow(1.0)): continue
		var lengths := PackedFloat32Array([0.0])
		for index in range(1, points.size()): lengths.append(lengths[index - 1] + points[index - 1].distance_to(points[index]))
		lines.append({"points": points, "lengths": lengths, "total": lengths[-1], "colour": from.get_output_port_color(link.from_port), "quiet": [], "from": link.from_node, "port": int(link.from_port), "to": link.to_node})
	_hush()

## Lines that leave one node, or enter one, often run side by side for a while.
## Bubbles on each would run together into a bar: the later line is quiet there.
func _hush() -> void:
	var groups: Dictionary = {}
	for index in lines.size():
		for key: String in ["<" + str(lines[index].from), ">" + str(lines[index].to)]:
			if not groups.has(key): groups[key] = []
			groups[key].append(index)
	var stretches: Dictionary = {}
	for key: String in groups:
		var members: Array = groups[key]
		if members.size() < 2: continue
		for index: int in members:
			if not stretches.has(index): stretches[index] = _stretches(lines[index])
		for later in range(1, members.size()):
			for earlier in later:
				for mine: Dictionary in stretches[members[later]]:
					for other: Dictionary in stretches[members[earlier]]:
						if mine.upright != other.upright or absf(float(mine.at) - float(other.at)) > NEAR: continue
						var low := maxf(float(mine.low), float(other.low))
						var high := minf(float(mine.high), float(other.high))
						if high - low < 6.0: continue
						# Counted along this line, whichever way it runs there.
						var first: float = float(mine.start) + (low - float(mine.low) if mine.forward else float(mine.high) - high)
						(lines[members[later]].quiet as Array).append([first - 4.0, first + (high - low) + 4.0])

## The straight stretches of a line that run upright or level: {upright, at, low, high, start, forward}.
func _stretches(line: Dictionary) -> Array:
	var out: Array = []
	var points: PackedVector2Array = line.points
	var lengths: PackedFloat32Array = line.lengths
	for index in range(1, points.size()):
		var a := points[index - 1]
		var b := points[index]
		if a.distance_to(b) < 12.0: continue
		if absf(a.x - b.x) < 0.5: out.append({"upright": true, "at": a.x, "low": minf(a.y, b.y), "high": maxf(a.y, b.y), "start": lengths[index - 1], "forward": b.y > a.y})
		elif absf(a.y - b.y) < 0.5: out.append({"upright": false, "at": a.y, "low": minf(a.x, b.x), "high": maxf(a.x, b.x), "start": lengths[index - 1], "forward": b.x > a.x})
	return out

func _quiet(line: Dictionary, distance: float) -> bool:
	for stretch: Array in line.quiet:
		if distance >= float(stretch[0]) and distance <= float(stretch[1]): return true
	return false

## The point a distance along a line, and the direction the line runs in there.
static func along(line: Dictionary, distance: float) -> Array:
	var points: PackedVector2Array = line.points
	var lengths: PackedFloat32Array = line.lengths
	var low := 0
	var high := lengths.size() - 1
	while high - low > 1:
		var middle := (low + high) / 2
		if lengths[middle] <= distance: low = middle
		else: high = middle
	var span := lengths[high] - lengths[low]
	var part := clampf((distance - lengths[low]) / span, 0.0, 1.0) if span > 0.0 else 0.0
	return [points[low].lerp(points[high], part), (points[high] - points[low]).normalized()]

func _covered(point: Vector2) -> bool:
	for rect: Rect2 in _nodes:
		if rect.has_point(point): return true
	return false

func _draw() -> void:
	var zoom := graph.zoom if graph != null else 1.0
	_draw_played(zoom)
	_draw_mark()
	var radius := clampf(4.8 * zoom, 3.6, 5.2)
	var ring := Color(EditorTheme.color("well"), 0.9)
	var spacing := SPACING * clampf(zoom, 0.7, 1.0)
	for line: Dictionary in lines:
		var total: float = line.total
		if total < 26.0: continue
		# Paler than its line on the dark theme, deeper than it on the light one: either way it stands out.
		var colour: Color = (line.colour as Color).darkened(0.5) if EditorTheme.light else (line.colour as Color).lightened(0.62)
		if still:
			# Arrowheads that stay where they are: one in the middle of a short line, more on a long one.
			var heads := maxi(1, int(total / (spacing * 2.2)))
			for index in heads:
				if _quiet(line, total * (index + 0.5) / heads): continue
				var spot := along(line, total * (index + 0.5) / heads)
				if _covered(spot[0]): continue
				var tip: Vector2 = spot[0] + spot[1] * radius * 1.5
				var side: Vector2 = (spot[1] as Vector2).orthogonal() * radius * 1.35
				var back: Vector2 = tip - spot[1] * radius * 3.0
				draw_colored_polygon(PackedVector2Array([tip + spot[1] * 2.0, back - spot[1] * 1.5 + side * 1.25, back - spot[1] * 1.5 - side * 1.25]), ring)
				draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), colour)
			continue
		var distance := fposmod(_time * SPEED, spacing)
		while distance < total:
			# A bubble grows out of the dot it leaves and shrinks into the one it enters.
			var edge := minf(distance, total - distance)
			var size_now := radius * clampf(edge / 14.0, 0.0, 1.0)
			if size_now > 0.8 and not _quiet(line, distance):
				var spot := along(line, distance)
				if not _covered(spot[0]):
					draw_circle(spot[0], size_now + 1.5, ring)
					draw_circle(spot[0], size_now, colour)
			distance += spacing

## The way the game went: its lines drawn broad under the bubbles, the parts it played with a frame.
func _draw_played(zoom: float) -> void:
	if played.is_empty() or graph == null: return
	var colour := EditorTheme.color("good")
	for wire: Array in played.get("wires", []):
		for line: Dictionary in lines:
			if line.from == wire[0] and int(line.port) == int(wire[1]) and line.to == wire[2]: draw_polyline(line.points, Color(colour, 0.5), 9.0 * clampf(zoom, 0.6, 1.0), true)
	for name: Variant in played.get("nodes", []):
		var node := graph.get_node_or_null(NodePath(str(name))) as GraphNode
		if node != null and node.visible: draw_rect(Rect2(node.position, node.size * zoom).grow(3.0), colour, false, 2.0)

## The line or the part's edge a drop would land on, in the colour of every insert mark.
func _draw_mark() -> void:
	if mark.is_empty(): return
	var colour := EditorTheme.color("info")
	if mark.has("after"):
		var rect: Rect2 = mark.after
		draw_line(Vector2(rect.end.x + 3.0, rect.position.y - 2.0), Vector2(rect.end.x + 3.0, rect.end.y + 2.0), colour, 3.0)
		return
	var wire: Array = mark.get("wire", [])
	for line: Dictionary in lines:
		if wire.size() < 3 or line.from != wire[0] or int(line.port) != int(wire[1]) or line.to != wire[2]: continue
		draw_polyline(line.points, colour, 5.0, true)
		var middle: Vector2 = along(line, float(line.total) * 0.5)[0]
		draw_circle(middle, 8.0, colour)
		draw_line(middle - Vector2(4.0, 0.0), middle + Vector2(4.0, 0.0), EditorTheme.color("well"), 2.0)
		draw_line(middle - Vector2(0.0, 4.0), middle + Vector2(0.0, 4.0), EditorTheme.color("well"), 2.0)