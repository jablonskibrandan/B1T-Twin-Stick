class_name ArcadeExplosion
extends Node2D

@export var duration: float = 0.32
@export var maximum_radius: float = 52.0
@export var ray_count: int = 10

var elapsed: float = 0.0


func _ready() -> void:
	rotation = randf_range(0.0, TAU)
	queue_redraw()


func _process(delta: float) -> void:
	elapsed += delta
	queue_redraw()
	if elapsed >= duration:
		queue_free()


func _draw() -> void:
	var progress := clampf(elapsed / duration, 0.0, 1.0)
	var radius := lerpf(4.0, maximum_radius, progress)
	var alpha := 1.0 - progress

	draw_circle(Vector2.ZERO, radius * 0.42, Color(1.0, 1.0, 1.0, alpha))
	draw_arc(
		Vector2.ZERO,
		radius,
		0.0,
		TAU,
		32,
		Color(1.0, 0.66, 0.18, alpha),
		6.0
	)

	for index in ray_count:
		var angle := TAU * float(index) / float(ray_count)
		var inner := Vector2.from_angle(angle) * radius * 0.55
		var outer := Vector2.from_angle(angle) * radius * 1.35
		draw_line(inner, outer, Color(1.0, 0.92, 0.45, alpha), 4.0)
