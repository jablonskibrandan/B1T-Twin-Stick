class_name SleepyEyes
extends Node2D


@export_category("Eye Nodes")

@export var pupils: Sprite2D
@export var eyelids_current: Sprite2D
@export var eyelids_next: Sprite2D
@export var look_origin: Marker2D


@export_category("Eyelid Textures")

## Eye-cover texture shown at 25% sleepiness.
@export var open_eyes_texture: Texture2D

## Eye-cover texture shown at 50% sleepiness.
@export var half_closed_eyes_texture: Texture2D

## Eye-cover texture shown at 100% sleepiness.
@export var closed_eyes_texture: Texture2D


@export_category("Player Tracking")

## This default is correct for:
## Main/HUD/KidDisplay/Eyes -> Main/World/Player
@export var player_path := NodePath("../../../World/Player")

## Maximum movement of the combined pupil sprite.
@export_range(0.0, 30.0, 0.1)
var maximum_pupil_x: float = 4.0

@export_range(0.0, 30.0, 0.1)
var maximum_pupil_y: float = 2.0

@export_range(0.1, 30.0, 0.1)
var pupil_follow_speed: float = 10.0


@export_category("Transition")

## How quickly the visible eye state catches up to sleepiness.
@export_range(0.1, 30.0, 0.1)
var transition_speed: float = 5.0


var target_sleep_ratio: float = 0.0
var displayed_sleep_ratio: float = 0.0
var pupil_rest_position := Vector2.ZERO
var player: Node2D


func _ready() -> void:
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
			(
				"SleepyEyes: Player was not found at '%s'. "
				+ "The eyelids will still work, but the pupils will not track."
			) % player_path
		)

	pupil_rest_position = pupils.position

	# Force all layers to use the same alignment and position.
	pupils.centered = true
	eyelids_current.centered = true
	eyelids_next.centered = true

	eyelids_current.position = pupils.position
	eyelids_next.position = pupils.position

	pupils.z_index = 0
	eyelids_current.z_index = 1
	eyelids_next.z_index = 2

	displayed_sleep_ratio = target_sleep_ratio
	_update_eyelid_textures(displayed_sleep_ratio)


func _process(delta: float) -> void:
	var transition_weight := 1.0 - exp(
		-transition_speed * delta
	)

	displayed_sleep_ratio = lerpf(
		displayed_sleep_ratio,
		target_sleep_ratio,
		transition_weight
	)

	# Snap once close enough so 100% becomes exactly closed.
	if absf(displayed_sleep_ratio - target_sleep_ratio) < 0.001:
		displayed_sleep_ratio = target_sleep_ratio

	_update_eyelid_textures(displayed_sleep_ratio)
	_update_pupil_position(displayed_sleep_ratio, delta)


## Pass a value from 0.0 to 1.0.
func set_sleepiness_ratio(new_ratio: float) -> void:
	target_sleep_ratio = clampf(new_ratio, 0.0, 1.0)


func _update_eyelid_textures(sleep_ratio: float) -> void:
	var blend_amount: float = 0.0

	# 0%: pupils/open-eye image only.
	# 25%: first eyelid texture.
	# 50%: second eyelid texture.
	# 100%: fully closed texture.
	if sleep_ratio <= 0.25:
		eyelids_current.texture = null
		eyelids_next.texture = open_eyes_texture
		blend_amount = sleep_ratio / 0.25
	elif sleep_ratio <= 0.50:
		eyelids_current.texture = open_eyes_texture
		eyelids_next.texture = half_closed_eyes_texture
		blend_amount = (sleep_ratio - 0.25) / 0.25
	else:
		eyelids_current.texture = half_closed_eyes_texture
		eyelids_next.texture = closed_eyes_texture
		blend_amount = (sleep_ratio - 0.50) / 0.50

	blend_amount = smoothstep(
		0.0,
		1.0,
		clampf(blend_amount, 0.0, 1.0)
	)

	var current_color := eyelids_current.modulate
	current_color.a = 1.0
	eyelids_current.modulate = current_color

	var next_color := eyelids_next.modulate
	next_color.a = blend_amount
	eyelids_next.modulate = next_color

	# The eyelid textures render above the pupils. This final fade is
	# only a safety measure near fully closed so no pupil pixels leak out.
	var pupil_color := pupils.modulate
	pupil_color.a = 1.0 - smoothstep(
		0.90,
		1.0,
		sleep_ratio
	)
	pupils.modulate = pupil_color


func _update_pupil_position(
	sleep_ratio: float,
	delta: float
) -> void:
	var target_position := pupil_rest_position

	if is_instance_valid(player):
		# Canvas coordinates work even though the eyes are under HUD and
		# the player is under the gameplay World node.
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

		# Restrict pupil travel as the eyelids close.
		var eye_openness := 1.0 - sleep_ratio

		var pupil_offset := Vector2(
			direction_to_player.x * maximum_pupil_x,
			direction_to_player.y * maximum_pupil_y
		)

		pupil_offset *= eye_openness
		target_position += pupil_offset

	var follow_weight := 1.0 - exp(
		-pupil_follow_speed * delta
	)

	pupils.position = pupils.position.lerp(
		target_position,
		follow_weight
	)
