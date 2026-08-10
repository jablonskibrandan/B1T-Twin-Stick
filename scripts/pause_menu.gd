class_name PauseMenu
extends Control


@export_category("Blink")

@export_range(0.05, 2.0, 0.05)
var blink_interval: float = 0.4

@export var paused_label: Label


var blink_elapsed: float = 0.0


func _ready() -> void:
	# The pause menu must keep processing while the rest
	# of the SceneTree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Make the pause overlay and label fill the viewport.
	set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	if paused_label != null:
		paused_label.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)
		paused_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		paused_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return

	blink_elapsed += delta

	if blink_elapsed >= blink_interval:
		blink_elapsed = 0.0

		if paused_label != null:
			paused_label.visible = not paused_label.visible


func toggle_pause() -> void:
	var should_pause := not get_tree().paused

	get_tree().paused = should_pause

	if should_pause:
		_show_pause_menu()
	else:
		_hide_pause_menu()


func _show_pause_menu() -> void:
	blink_elapsed = 0.0

	if paused_label != null:
		paused_label.visible = true

	show()


func _hide_pause_menu() -> void:
	hide()
	blink_elapsed = 0.0

	if paused_label != null:
		paused_label.visible = true


func force_unpause() -> void:
	get_tree().paused = false
	_hide_pause_menu()


func _exit_tree() -> void:
	if get_tree() != null:
		get_tree().paused = false
