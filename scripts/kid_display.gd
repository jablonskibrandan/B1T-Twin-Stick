## May need to be changed a bit in the future
class_name KidDisplay
extends Control

signal sleepiness_changed(current_sleepiness: float, maximum_sleepiness: float)
signal fell_asleep

@export_category("Sleep Loop")
@export var maximum_sleepiness: float = 100.0
@export var passive_sleep_per_second: float = 2.1
@export var sleep_per_player_hit: float = 12.0

@onready var left_eye: Polygon2D = $Kid/Head/LeftEye
@onready var right_eye: Polygon2D = $Kid/Head/RightEye
@onready var screen_flash: ColorRect = $GameScreen/ScreenFlash
@onready var light_beam: Polygon2D = $LightBeam
@onready var state_label: Label = $StateLabel

var sleepiness: float = 12.0
var sleeping: bool = false


func _ready() -> void:
	_update_visuals()
	sleepiness_changed.emit(sleepiness, maximum_sleepiness)


func _process(delta: float) -> void:
	if sleeping:
		return
	add_sleepiness(passive_sleep_per_second * delta)


func add_sleepiness(amount: float) -> void:
	if amount <= 0.0:
		return

	sleepiness = clampf(sleepiness + amount, 0.0, maximum_sleepiness)
	_update_visuals()
	sleepiness_changed.emit(sleepiness, maximum_sleepiness)

	if sleepiness >= maximum_sleepiness and not sleeping:
		sleeping = true
		fell_asleep.emit()


func on_player_hit(_damage: int) -> void:
	add_sleepiness(sleep_per_player_hit)
	var tween := create_tween()
	tween.tween_property($Kid, "position:x", 234.0, 0.04)
	tween.tween_property($Kid, "position:x", 250.0, 0.08)


func apply_explosion_flash(wake_amount: float) -> void:
	sleepiness = clampf(sleepiness - wake_amount, 0.0, maximum_sleepiness)
	sleeping = false
	_update_visuals()
	sleepiness_changed.emit(sleepiness, maximum_sleepiness)

	screen_flash.modulate.a = 0.95
	light_beam.modulate.a = 0.58
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(screen_flash, "modulate:a", 0.0, 0.28)
	tween.tween_property(light_beam, "modulate:a", 0.0, 0.34)


func _update_visuals() -> void:
	var openness := clampf(1.0 - sleepiness / maximum_sleepiness, 0.06, 1.0)
	left_eye.scale.y = openness
	right_eye.scale.y = openness

	if sleepiness < 35.0:
		state_label.text = "AWAKE"
	elif sleepiness < 70.0:
		state_label.text = "DROWSY"
	elif sleepiness < maximum_sleepiness:
		state_label.text = "BARELY AWAKE"
	else:
		state_label.text = "ASLEEP"
