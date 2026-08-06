class_name SceneCursor
extends Node


@export var cursor_texture: Texture2D

## The pixel in the image that counts as the actual cursor position.
## Use Vector2.ZERO for the top-left corner.
@export var cursor_hotspot := Vector2.ZERO


func _ready() -> void:
	if cursor_texture == null:
		push_warning("SceneCursor: Cursor Texture is not assigned.")
		return

	Input.set_custom_mouse_cursor(
		cursor_texture,
		Input.CURSOR_ARROW,
		cursor_hotspot
	)

	# Keeps the custom cursor when hovering over buttons.
	Input.set_custom_mouse_cursor(
		cursor_texture,
		Input.CURSOR_POINTING_HAND,
		cursor_hotspot
	)


func _exit_tree() -> void:
	# Restore the normal system cursors when leaving this scene.
	Input.set_custom_mouse_cursor(
		null,
		Input.CURSOR_ARROW
	)

	Input.set_custom_mouse_cursor(
		null,
		Input.CURSOR_POINTING_HAND
	)
