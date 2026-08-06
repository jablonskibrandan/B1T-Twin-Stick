## May need to be changed a bit in the future
class_name KidDisplay
extends Control


signal sleepiness_changed(
	current_sleepiness: float,
	maximum_sleepiness: float
)

signal fell_asleep


@export_category("Charged Shot Sleep Cost")

## Sleep added even when releasing with almost no charge.
@export_range(0.0, 100.0, 0.5)
var minimum_charged_shot_sleep: float = 3.0

## Sleep added when releasing at full charge.
@export_range(0.0, 100.0, 0.5)
var maximum_charged_shot_sleep: float = 11.0


@export_category("Sleep Loop")

## Initial sleep gained each second.
@export_range(0.0, 20.0, 0.1)
var passive_sleep_per_second: float = 2.5

## How much the passive rate increases every second.
@export_range(0.0, 2.0, 0.01)
var sleep_rate_acceleration: float = 0.08

## Prevents the passive rate from increasing forever.
@export_range(0.0, 50.0, 0.1)
var maximum_passive_sleep_rate: float = 6.0

@export var maximum_sleepiness: float = 100.0
@export var sleep_per_player_hit: float = 12.0


@onready var sleepy_eyes: SleepyEyes = $Eyes
@onready var screen_flash: ColorRect = $GameScreen/ScreenFlash
@onready var light_beam: Polygon2D = $LightBeam
@onready var state_label: Label = $StateLabel


var sleepiness: float = 12.0
var sleeping: bool = false
var current_passive_sleep_rate: float = 0.0
var passive_sleep_enabled: bool = false


func _ready() -> void:
	current_passive_sleep_rate = passive_sleep_per_second
	_update_visuals()

	sleepiness_changed.emit(
		sleepiness,
		maximum_sleepiness
	)


func _process(delta: float) -> void:
	if sleeping or not passive_sleep_enabled:
		return

	current_passive_sleep_rate = minf(
		current_passive_sleep_rate
		+ sleep_rate_acceleration * delta,
		maximum_passive_sleep_rate
	)

	add_sleepiness(
		current_passive_sleep_rate * delta
	)


func set_passive_sleep_enabled(enabled: bool) -> void:
	passive_sleep_enabled = enabled


func add_sleepiness(amount: float) -> void:
	if amount <= 0.0:
		return

	sleepiness = clampf(
		sleepiness + amount,
		0.0,
		maximum_sleepiness
	)

	_update_visuals()

	sleepiness_changed.emit(
		sleepiness,
		maximum_sleepiness
	)

	if sleepiness >= maximum_sleepiness and not sleeping:
		sleeping = true
		fell_asleep.emit()


func on_player_hit(sleep_damage: int) -> void:
	var damage_multiplier := maxi(1, sleep_damage)

	add_sleepiness(
		sleep_per_player_hit
		* float(damage_multiplier)
	)

	var tween := create_tween()
	tween.tween_property($Kid, "position:x", 234.0, 0.04)
	tween.tween_property($Kid, "position:x", 250.0, 0.08)


func apply_explosion_flash(wake_amount: float) -> void:
	sleepiness = clampf(
		sleepiness - wake_amount,
		0.0,
		maximum_sleepiness
	)

	sleeping = false
	_update_visuals()

	sleepiness_changed.emit(
		sleepiness,
		maximum_sleepiness
	)

	screen_flash.modulate.a = 0.95
	light_beam.modulate.a = 0.58

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(
		screen_flash,
		"modulate:a",
		0.0,
		0.28
	)
	tween.tween_property(
		light_beam,
		"modulate:a",
		0.0,
		0.34
	)


func _update_visuals() -> void:
	var sleep_ratio := clampf(
		sleepiness / maxf(maximum_sleepiness, 0.001),
		0.0,
		1.0
	)

	# This connection was missing. Without it, SleepyEyes always
	# remained at its default target ratio of zero.
	if sleepy_eyes != null:
		sleepy_eyes.set_sleepiness_ratio(sleep_ratio)

	if sleepiness < 35.0:
		state_label.text = "AWAKE"
	elif sleepiness < 70.0:
		state_label.text = "DROWSY"
	elif sleepiness < maximum_sleepiness:
		state_label.text = "BARELY AWAKE"
	else:
		state_label.text = "ASLEEP"


func on_charged_shot_fired(charge_ratio: float) -> void:
	var clamped_charge := clampf(
		charge_ratio,
		0.0,
		1.0
	)

	var sleep_cost := lerpf(
		minimum_charged_shot_sleep,
		maximum_charged_shot_sleep,
		clamped_charge
	)

	add_sleepiness(sleep_cost)
