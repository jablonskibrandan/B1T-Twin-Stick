class_name MainMenu
extends Control


@export_file("*.tscn")
var game_scene_path: String

@export_category("Buttons")
@export var start_button: Button
@export var quit_button: Button

@export_category("Startup Warning")
@export var warning_overlay: Control
@export var warning_label: Label

@export_range(0.0, 5.0, 0.05)
var warning_fade_in_duration: float = 0.6

@export_range(0.0, 10.0, 0.1)
var warning_display_duration: float = 3.8

@export_range(0.0, 5.0, 0.05)
var warning_fade_out_duration: float = 0.6

@export_category("Menu Fade")
@export var fade_overlay: ColorRect

@export_range(0.0, 5.0, 0.05)
var menu_fade_duration: float = 0.75


func _ready() -> void:
	start_button.pressed.connect(_on_start_button_pressed)
	quit_button.pressed.connect(_on_quit_button_pressed)

	start_button.disabled = true
	quit_button.disabled = true

	_run_startup_sequence()


func _run_startup_sequence() -> void:
	# Keep the menu completely hidden behind black while the warning plays.
	if fade_overlay != null:
		fade_overlay.show()
		fade_overlay.modulate.a = 1.0

	if warning_overlay != null and warning_label != null:
		warning_overlay.show()
		warning_overlay.modulate.a = 1.0
		warning_label.modulate.a = 0.0

		var warning_tween := create_tween()
		warning_tween.tween_property(
			warning_label,
			"modulate:a",
			1.0,
			warning_fade_in_duration
		)
		warning_tween.tween_interval(
			warning_display_duration
		)
		warning_tween.tween_property(
			warning_label,
			"modulate:a",
			0.0,
			warning_fade_out_duration
		)

		await warning_tween.finished
		warning_overlay.hide()

	# Only after the warning is finished do we reveal the actual menu.
	if fade_overlay != null:
		var menu_tween := create_tween()
		menu_tween.tween_property(
			fade_overlay,
			"modulate:a",
			0.0,
			menu_fade_duration
		)
		await menu_tween.finished
		fade_overlay.hide()

	start_button.disabled = false
	quit_button.disabled = false
	start_button.grab_focus()


func _on_start_button_pressed() -> void:
	if game_scene_path.is_empty():
		push_error("MainMenu: No game scene has been assigned.")
		return

	var error := get_tree().change_scene_to_file(game_scene_path)

	if error != OK:
		push_error(
			"MainMenu: Failed to load game scene. Error: %s"
			% error_string(error)
		)


func _on_quit_button_pressed() -> void:
	get_tree().quit()
