class_name EpilepsyWarning
extends Control


@export_file("*.tscn")
var main_menu_scene_path: String

@export_category("Timing")

@export_range(0.0, 5.0, 0.1)
var fade_in_duration: float = 0.6

@export_range(0.0, 10.0, 0.1)
var display_duration: float = 3.8

@export_range(0.0, 5.0, 0.1)
var fade_out_duration: float = 0.6

@export var warning_label: Label


func _ready() -> void:
	if warning_label == null:
		push_error(
			"EpilepsyWarning: Warning Label is not assigned."
		)
		return

	warning_label.modulate.a = 0.0
	_play_warning_sequence()


func _play_warning_sequence() -> void:
	var tween := create_tween()
	tween.tween_property(
		warning_label,
		"modulate:a",
		1.0,
		fade_in_duration
	)
	tween.tween_interval(display_duration)
	tween.tween_property(
		warning_label,
		"modulate:a",
		0.0,
		fade_out_duration
	)

	await tween.finished
	_go_to_main_menu()


func _go_to_main_menu() -> void:
	if main_menu_scene_path.is_empty():
		push_error(
			"EpilepsyWarning: Main menu scene has not been assigned."
		)
		return

	get_tree().change_scene_to_file(main_menu_scene_path)
