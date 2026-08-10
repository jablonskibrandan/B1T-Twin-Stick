class_name MainMenu
extends Control


@export_file("*.tscn")
var game_scene_path: String


@export_category("Buttons")

@export var start_button: Button
@export var quit_button: Button


@export_category("Startup Warning")

@export var warning_overlay: ColorRect
@export var warning_label: Label

@export_range(0.0, 5.0, 0.05)
var warning_fade_in_duration: float = 0.55

@export_range(0.0, 10.0, 0.1)
var warning_hold_duration: float = 3.5

@export_range(0.0, 5.0, 0.05)
var warning_fade_out_duration: float = 0.55


@export_category("Menu Fade")

@export var fade_overlay: ColorRect

@export_range(0.0, 5.0, 0.05)
var menu_fade_duration: float = 0.75


@export_category("Menu Eyes")

@export var menu_eyes: TextureRect

@export_range(0.0, 1.0, 0.05)
var eyes_minimum_opacity: float = 0.06

@export_range(0.0, 1.0, 0.05)
var eyes_maximum_opacity: float = 0.90

@export_range(0.1, 10.0, 0.1)
var eyes_fade_in_duration: float = 3.0

@export_range(0.0, 10.0, 0.1)
var eyes_visible_hold_duration: float = 0.8

@export_range(0.1, 10.0, 0.1)
var eyes_fade_out_duration: float = 3.5

@export_range(0.0, 10.0, 0.1)
var eyes_hidden_hold_duration: float = 1.5


var eyes_tween: Tween


func _ready() -> void:
	if start_button == null or quit_button == null:
		push_error("MainMenu: Start Button and Quit Button must be assigned.")
		return

	start_button.pressed.connect(_on_start_button_pressed)
	quit_button.pressed.connect(_on_quit_button_pressed)

	start_button.disabled = true
	quit_button.disabled = true

	# The old scene had FadeOverlay and WarningOverlay visible at the
	# same time. WarningOverlay was drawn above FadeOverlay, so the menu
	# stayed covered even while FadeOverlay was fading out.
	if fade_overlay != null:
		fade_overlay.hide()
		fade_overlay.modulate.a = 1.0

	if menu_eyes != null:
		menu_eyes.show()
		menu_eyes.modulate.a = eyes_minimum_opacity

	_play_startup_sequence()


func _play_startup_sequence() -> void:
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
		warning_tween.tween_interval(warning_hold_duration)
		warning_tween.tween_property(
			warning_label,
			"modulate:a",
			0.0,
			warning_fade_out_duration
		)

		await warning_tween.finished
		warning_overlay.hide()

	await _fade_in_menu()

	start_button.disabled = false
	quit_button.disabled = false
	start_button.grab_focus()

	_start_eye_animation()


func _fade_in_menu() -> void:
	if fade_overlay == null:
		return

	fade_overlay.show()
	fade_overlay.modulate.a = 1.0

	var tween := create_tween()
	tween.tween_property(
		fade_overlay,
		"modulate:a",
		0.0,
		menu_fade_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await tween.finished
	fade_overlay.hide()


func _start_eye_animation() -> void:
	if menu_eyes == null:
		push_warning("MainMenu: Menu Eyes has not been assigned.")
		return

	if eyes_tween != null:
		eyes_tween.kill()

	menu_eyes.show()
	menu_eyes.modulate.a = eyes_minimum_opacity

	eyes_tween = create_tween()
	eyes_tween.set_loops()

	eyes_tween.tween_property(
		menu_eyes,
		"modulate:a",
		eyes_maximum_opacity,
		eyes_fade_in_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	eyes_tween.tween_interval(eyes_visible_hold_duration)

	eyes_tween.tween_property(
		menu_eyes,
		"modulate:a",
		eyes_minimum_opacity,
		eyes_fade_out_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	eyes_tween.tween_interval(eyes_hidden_hold_duration)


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
