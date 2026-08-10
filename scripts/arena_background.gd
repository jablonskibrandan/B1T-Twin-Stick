extends Node2D


@export var arena_rect := Rect2(
	20.0,
	280.0,
	1240.0,
	420.0
)

@export var grid_size: float = 40.0

@export_range(1.0, 8.0, 0.5)
var grid_line_width: float = 2.0

@export_range(0.0, 1.0, 0.05)
var grid_opacity: float = 0.35

@export_range(1.0, 12.0, 0.5)
var border_width: float = 4.0


func _ready() -> void:
	queue_redraw()


func _draw() -> void:
	# Black playfield.
	draw_rect(
		arena_rect,
		Color.BLACK,
		true
	)

	# Outer white border.
	draw_rect(
		arena_rect,
		Color.WHITE,
		false,
		border_width
	)

	var grid_color := Color(
		1.0,
		1.0,
		1.0,
		grid_opacity
	)

	var x := arena_rect.position.x

	while x <= arena_rect.end.x:
		draw_line(
			Vector2(
				x,
				arena_rect.position.y
			),
			Vector2(
				x,
				arena_rect.end.y
			),
			grid_color,
			grid_line_width,
			false
		)

		x += grid_size

	var y := arena_rect.position.y

	while y <= arena_rect.end.y:
		draw_line(
			Vector2(
				arena_rect.position.x,
				y
			),
			Vector2(
				arena_rect.end.x,
				y
			),
			grid_color,
			grid_line_width,
			false
		)

		y += grid_size
