class_name SleepyEyes
extends Node2D


enum EyeState {
	OPEN,
	HALF_CLOSED,
	CLOSED
}


@export_category("Eye Nodes")

@export var pupil_mask: Sprite2D
@export var pupils: Sprite2D
@export var eyelids_current: Sprite2D
@export var eyelids_next: Sprite2D
@export var look_origin: Marker2D
@export var eye_flash: CanvasItem


@export_category("Eyelid Textures")

@export var open_eyes_texture: Texture2D
@export var half_closed_eyes_texture: Texture2D
@export var closed_eyes_texture: Texture2D


@export_category("Eye Opening Masks")

@export var open_mask_texture: Texture2D
@export var half_closed_mask_texture: Texture2D
@export var closed_mask_texture: Texture2D


@export_category("Opacity")

@export_range(0.0, 1.0, 0.05)
var resting_opacity: float = 0.18

@export_range(0.0, 1.0, 0.05)
var alert_opacity: float = 1.0

@export_range(0.0, 5.0, 0.05)
var alert_hold_time: float = 0.45

@export_range(0.05, 5.0, 0.05)
var fade_duration: float = 0.85


@export_category("Player Tracking")

@export var player_path := NodePath("../../../World/Player")

@export_range(0.0, 30.0, 0.1)
var maximum_pupil_x: float = 7.0

@export_range(0.0, 30.0, 0.1)
var maximum_pupil_y: float = 4.0

@export_range(0.1, 30.0, 0.1)
var pupil_follow_speed: float = 12.0


@export_category("Sleepy Eye Movement")

## As the eyelids close, the eyes should move less so they remain centered
## inside the increasingly small eye opening.
@export_range(0.0, 1.0, 0.05)
var half_closed_movement_multiplier: float = 0.55

@export_range(0.0, 1.0, 0.05)
var closed_movement_multiplier: float = 0.12


var current_eye_state: EyeState = EyeState.OPEN
var pupil_rest_position := Vector2.ZERO
var player: Node2D
var opacity_tween: Tween
var wake_flash_tween: Tween


func _ready() -> void:
	if pupil_mask == null:
		push_error("SleepyEyes: Pupil Mask has not been assigned.")
		set_process(false)
		return

	if pupils == null:
		push_error("SleepyEyes: Pupils has not been assigned.")
		set_process(false)
		return

	if eyelids_current == null:
		push_error("SleepyEyes: Eyelids Current has not been assigned.")
		set_process(false)
		return

	if eyelids_next == null:
		push_error("SleepyEyes: Eyelids Next has not been assigned.")
		set_process(false)
		return

	if look_origin == null:
		push_error("SleepyEyes: Look Origin has not been assigned.")
		set_process(false)
		return

	player = get_node_or_null(player_path) as Node2D

	if player == null:
		push_warning(
			"SleepyEyes: Player was not found. Pupils will not track."
		)

	pupil_rest_position = pupils.position

	pupil_mask.centered = true
	pupils.centered = true
	eyelids_current.centered = true
	eyelids_next.centered = true

	# PupilMask is a fixed clipping stencil. Pupils move underneath it.
	pupil_mask.position = Vector2.ZERO
	pupils.position = pupil_rest_position
	eyelids_current.position = Vector2.ZERO
	eyelids_next.position = Vector2.ZERO

	pupil_mask.z_index = 0
	pupils.z_index = 0
	eyelids_current.z_index = 1
	eyelids_next.z_index = 2

	if eye_flash != null:
		eye_flash.z_index = 3
		eye_flash.modulate.a = 0.0

	modulate.a = resting_opacity
	_apply_eye_state(EyeState.OPEN)


func _process(delta: float) -> void:
	_update_pupil_position(delta)


func set_sleepiness_ratio(new_ratio: float) -> void:
	var sleep_ratio := clampf(new_ratio, 0.0, 1.0)
	var new_state := _get_eye_state(sleep_ratio)

	if new_state == current_eye_state:
		return

	current_eye_state = new_state
	_apply_eye_state(current_eye_state)
	_show_state_change()


func flash_wake_light() -> void:
	if opacity_tween != null:
		opacity_tween.kill()

	if wake_flash_tween != null:
		wake_flash_tween.kill()

	modulate.a = 1.0

	if eye_flash != null:
		eye_flash.modulate.a = 0.92

	wake_flash_tween = create_tween()
	wake_flash_tween.set_parallel(true)
	wake_flash_tween.tween_property(
		self,
		"modulate:a",
		resting_opacity,
		0.34
	)

	if eye_flash != null:
		wake_flash_tween.tween_property(
			eye_flash,
			"modulate:a",
			0.0,
			0.30
		)


func _get_eye_state(sleep_ratio: float) -> EyeState:
	if sleep_ratio < 0.33:
		return EyeState.OPEN

	if sleep_ratio < 0.66:
		return EyeState.HALF_CLOSED

	return EyeState.CLOSED


func _apply_eye_state(state: EyeState) -> void:
	eyelids_next.visible = false
	eyelids_current.visible = true
	pupils.visible = true

	match state:
		EyeState.OPEN:
			eyelids_current.texture = open_eyes_texture
			pupil_mask.texture = open_mask_texture

		EyeState.HALF_CLOSED:
			eyelids_current.texture = half_closed_eyes_texture
			pupil_mask.texture = half_closed_mask_texture

		EyeState.CLOSED:
			eyelids_current.texture = closed_eyes_texture
			pupil_mask.texture = closed_mask_texture


func _show_state_change() -> void:
	if opacity_tween != null:
		opacity_tween.kill()

	modulate.a = alert_opacity

	opacity_tween = create_tween()
	opacity_tween.tween_interval(alert_hold_time)
	opacity_tween.tween_property(
		self,
		"modulate:a",
		resting_opacity,
		fade_duration
	)


func _update_pupil_position(delta: float) -> void:
	var target_position := pupil_rest_position

	if is_instance_valid(player):
		var player_canvas_position := (
			player.get_global_transform_with_canvas().origin
		)
		var eye_canvas_position := (
			look_origin.get_global_transform_with_canvas().origin
		)
		var direction_to_player := (
			player_canvas_position - eye_canvas_position
		)

		if direction_to_player.length_squared() > 0.001:
			direction_to_player = direction_to_player.normalized()
		else:
			direction_to_player = Vector2.ZERO

		var movement_multiplier := 1.0

		match current_eye_state:
			EyeState.OPEN:
				movement_multiplier = 1.0
			EyeState.HALF_CLOSED:
				movement_multiplier = half_closed_movement_multiplier
			EyeState.CLOSED:
				movement_multiplier = closed_movement_multiplier

		target_position += Vector2(
			direction_to_player.x * maximum_pupil_x,
			direction_to_player.y * maximum_pupil_y
		) * movement_multiplier

	var follow_weight := 1.0 - exp(
		-pupil_follow_speed * delta
	)

	pupils.position = pupils.position.lerp(
		target_position,
		follow_weight
	)
