class_name DropSurface
extends GraphEdit
## The board: takes content dropped on it, and lets its owner say how a line
## between two dots runs (`line_maker`), in place of the curve it draws itself.

signal content_dropped(data: Dictionary, position: Vector2)
var workspace: PackWorkspace
## Called with where a line leaves and where it enters, both in the board's own
## measure times its zoom; returns the line's points.
var line_maker: Callable

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return workspace != null and not DragPayload.resolve(workspace, data).is_empty()

func _drop_data(position: Vector2, data: Variant) -> void:
	if _can_drop_data(position, data): content_dropped.emit(data, position)

func _get_connection_line(from_position: Vector2, to_position: Vector2) -> PackedVector2Array:
	if line_maker.is_valid(): return line_maker.call(from_position, to_position)
	return curve(from_position, to_position, connection_lines_curvature)

## The curve a board draws between two dots by itself.
static func curve(from: Vector2, to: Vector2, curvature: float) -> PackedVector2Array:
	var reach := absf(to.x - from.x) * curvature
	var line := Curve2D.new()
	line.add_point(from, Vector2.ZERO, Vector2(reach, 0.0))
	line.add_point(to, Vector2(-reach, 0.0), Vector2.ZERO)
	return line.tessellate(5, 4.0)
