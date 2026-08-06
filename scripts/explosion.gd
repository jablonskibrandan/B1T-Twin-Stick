class_name ArcadeExplosion
extends Node2D

@export var duration: float = 0.32
@export var maximum_radius: float = 52.0
@export var ray_count: int = 10

var elapsed: float = 0.0
@export var animation_name: StringName = &"explode"
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
func _ready() -> void:
	if animated_sprite.sprite_frames == null:
		push_error(
			"DeathExplosion: AnimatedSprite2D has no SpriteFrames."
		)
		queue_free()
		return

	if not animated_sprite.sprite_frames.has_animation(
		animation_name
	):
		push_error(
			"DeathExplosion: Animation '%s' does not exist."
			% animation_name
		)
		queue_free()
		return

	animated_sprite.animation_finished.connect(
		_on_animation_finished
	)

	animated_sprite.play(animation_name)


func _on_animation_finished() -> void:
	queue_free()
