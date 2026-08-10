class_name GameSoundManager
extends Node


@export_category("Player Sounds")

@export var normal_shot_sound: AudioStream
@export var charged_shot_sound: AudioStream
@export var player_hit_sound: AudioStream


@export_category("Enemy Sounds")

@export var enemy_death_sound: AudioStream
@export var enemy_shoot_sound: AudioStream


@export_category("Game Sounds")

@export var upgrade_selected_sound: AudioStream


@export_category("Settings")

@export_range(1, 64, 1)
var maximum_simultaneous_sounds: int = 32

@export var normal_shot_volume_db: float = -6.0
@export var charged_shot_volume_db: float = -2.0
@export var enemy_death_volume_db: float = -3.0
@export var enemy_shoot_volume_db: float = -5.0
@export var player_hit_volume_db: float = 0.0
@export var upgrade_selected_volume_db: float = -2.0


@onready var sfx_player: AudioStreamPlayer = $SFXPlayer


var polyphonic_playback: AudioStreamPlaybackPolyphonic


func _ready() -> void:
	var polyphonic_stream := AudioStreamPolyphonic.new()
	polyphonic_stream.polyphony = maximum_simultaneous_sounds

	sfx_player.stream = polyphonic_stream
	sfx_player.play()

	polyphonic_playback = (
		sfx_player.get_stream_playback()
		as AudioStreamPlaybackPolyphonic
	)

	if polyphonic_playback == null:
		push_error(
			"SoundManager: Could not initialize "
			+ "AudioStreamPlaybackPolyphonic."
		)


# ============================================================
# PLAYER EVENTS
# ============================================================


func on_normal_shot_fired() -> void:
	_play_sound(
		normal_shot_sound,
		normal_shot_volume_db,
		randf_range(0.95, 1.05)
	)


func on_charged_shot_fired(
	_charge_ratio: float
) -> void:
	# If a separate charged-shot clip has not been assigned,
	# reuse the regular shot sound instead of staying silent.
	var sound := charged_shot_sound

	if sound == null:
		sound = normal_shot_sound

	_play_sound(
		sound,
		charged_shot_volume_db,
		0.9
	)


func on_player_hit(
	_sleep_damage: int
) -> void:
	_play_sound(
		player_hit_sound,
		player_hit_volume_db,
		1.0
	)


# ============================================================
# ENEMY EVENTS
# ============================================================


func on_enemy_destroyed(
	_death_position: Vector2,
	_score_value: int,
	_wake_amount: float
) -> void:
	_play_sound(
		enemy_death_sound,
		enemy_death_volume_db,
		randf_range(0.92, 1.08)
	)


func on_enemy_shot_fired() -> void:
	_play_sound(
		enemy_shoot_sound,
		enemy_shoot_volume_db,
		randf_range(0.96, 1.04)
	)


# ============================================================
# GAME EVENTS
# ============================================================


func on_upgrade_selected(
	_upgrade_id: StringName
) -> void:
	_play_sound(
		upgrade_selected_sound,
		upgrade_selected_volume_db,
		1.0
	)


# ============================================================
# INTERNAL PLAYBACK
# ============================================================


func _play_sound(
	audio_stream: AudioStream,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> void:
	if audio_stream == null:
		push_warning(
			"SoundManager: A requested sound has no AudioStream assigned."
		)
		return

	if polyphonic_playback == null:
		push_warning(
			"SoundManager: Polyphonic playback has not been initialized."
		)
		return

	polyphonic_playback.play_stream(
		audio_stream,
		0.0,
		volume_db,
		pitch_scale
	)
