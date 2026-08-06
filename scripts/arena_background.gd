extends Node2D

@export var arena_rect := Rect2(20.0, 280.0, 1240.0, 420.0)
@export var grid_size: float = 40.0


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(arena_rect, Color("000000ff"), true)
	draw_rect(arena_rect, Color("ffffffff"), false, 4.0)

	var x := arena_rect.position.x
	while x <= arena_rect.end.x:
		draw_line(
			Vector2(x, arena_rect.position.y),
			Vector2(x, arena_rect.end.y),
			Color(1.0, 1.0, 1.0, .2),
			1.0
		)
		x += grid_size

	var y := arena_rect.position.y
	while y <= arena_rect.end.y:
		draw_line(
			Vector2(arena_rect.position.x, y),
			Vector2(arena_rect.end.x, y),
			Color(1.0, 1.0, 1.0, .2),
			1.0
		)
		y += grid_size
