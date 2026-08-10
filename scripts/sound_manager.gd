class_name GameSoundManager
extends Node


enum ChargePhase {
	NONE,
	INTRO,
	SUSTAIN
}


@export_category("Player Sounds")

@export var normal_shot_sound: AudioStream
@export var player_hit_sound: AudioStream


@export_group("Charged Shot")

@export var player_charge_sound: AudioStream
@export var player_charge_sustain_sound: AudioStream
@export var player_charge_release_sound: AudioStream


@export_category("Enemy Sounds")

@export var enemy_death_sound: AudioStream
@export var enemy_shoot_sound: AudioStream


@export_category("Game Sounds")

@export var upgrade_selected_sound: AudioStream

## Played before the game-over screen appears.
@export var game_over_sound: AudioStream


@export_category("Settings")

@export_range(1, 64, 1)
var maximum_simultaneous_sounds: int = 32


@export_group("Volumes")

@export var normal_shot_volume_db: float = -6.0
@export var player_hit_volume_db: float = 0.0

@export var charge_volume_db: float = -3.0
@export var charge_sustain_volume_db: float = -5.0
@export var charge_release_volume_db: float = -2.0

@export var enemy_death_volume_db: float = -3.0
@export var enemy_shoot_volume_db: float = -5.0

@export var upgrade_selected_volume_db: float = -2.0
@export var game_over_volume_db: float = 0.0


@onready var sfx_player: AudioStreamPlayer = $SFXPlayer
@onready var charge_player: AudioStreamPlayer = $ChargePlayer
@onready var game_over_player: AudioStreamPlayer = $GameOverPlayer


var polyphonic_playback: AudioStreamPlaybackPolyphonic

var charging: bool = false
var charge_phase: ChargePhase = ChargePhase.NONE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	var polyphonic_stream := AudioStreamPolyphonic.new()

	polyphonic_stream.polyphony = (
		maximum_simultaneous_sounds
	)

	sfx_player.stream = polyphonic_stream
	sfx_player.play()

	polyphonic_playback = (
		sfx_player.get_stream_playback()
		as AudioStreamPlaybackPolyphonic
	)

	if polyphonic_playback == null:
		push_error(
			"SoundManager: Could not initialize "
			+ "polyphonic playback."
		)

	if charge_player == null:
		push_error(
			"SoundManager: ChargePlayer is missing."
		)
		return

	if game_over_player == null:
		push_error(
			"SoundManager: GameOverPlayer is missing."
		)
		return

	charge_player.finished.connect(
		_on_charge_player_finished
	)


# ============================================================
# PLAYER
# ============================================================


func on_normal_shot_fired() -> void:
	_play_sound(
		normal_shot_sound,
		normal_shot_volume_db,
		randf_range(
			0.95,
			1.05
		)
	)


func on_charge_started() -> void:
	_stop_charge_audio()

	charging = true
	charge_phase = ChargePhase.INTRO

	if player_charge_sound == null:
		_start_charge_sustain()
		return

	charge_player.stream = (
		player_charge_sound
	)

	charge_player.volume_db = (
		charge_volume_db
	)

	charge_player.play()


func _on_charge_player_finished() -> void:
	if not charging:
		return

	match charge_phase:
		ChargePhase.INTRO:
			_start_charge_sustain()

		ChargePhase.SUSTAIN:
			# Loop manually as a backup in case the
			# imported sustain sound isn't looping.
			charge_player.play()


func _start_charge_sustain() -> void:
	if not charging:
		return

	if player_charge_sustain_sound == null:
		return

	charge_phase = ChargePhase.SUSTAIN

	charge_player.stop()

	charge_player.stream = (
		player_charge_sustain_sound
	)

	charge_player.volume_db = (
		charge_sustain_volume_db
	)

	charge_player.play()


func on_charged_shot_fired(
	_charge_ratio: float
) -> void:
	charging = false
	charge_phase = ChargePhase.NONE

	charge_player.stop()

	_play_sound(
		player_charge_release_sound,
		charge_release_volume_db,
		1.0
	)


func on_charge_cancelled() -> void:
	charging = false
	charge_phase = ChargePhase.NONE

	charge_player.stop()


func on_player_hit(
	_sleep_damage: int
) -> void:
	_play_sound(
		player_hit_sound,
		player_hit_volume_db,
		1.0
	)


# ============================================================
# ENEMIES
# ============================================================


func on_enemy_destroyed(
	_death_position: Vector2,
	_score_value: int,
	_wake_amount: float
) -> void:
	_play_sound(
		enemy_death_sound,
		enemy_death_volume_db,
		randf_range(
			0.92,
			1.08
		)
	)


func on_enemy_shot_fired() -> void:
	_play_sound(
		enemy_shoot_sound,
		enemy_shoot_volume_db,
		randf_range(
			0.96,
			1.04
		)
	)


# ============================================================
# GAME
# ============================================================


func on_upgrade_selected(
	_upgrade_id: StringName
) -> void:
	_play_sound(
		upgrade_selected_sound,
		upgrade_selected_volume_db,
		1.0
	)


## Plays the game-over sting and does not return until
## the sound has completely finished.
func play_game_over_sound() -> void:
	# Kill any charging sound that might still be active.
	charging = false
	charge_phase = ChargePhase.NONE
	charge_player.stop()

	if game_over_sound == null:
		push_warning(
			"SoundManager: Game Over Sound "
			+ "has not been assigned."
		)
		return

	game_over_player.stop()

	game_over_player.stream = game_over_sound
	game_over_player.volume_db = (
		game_over_volume_db
	)

	game_over_player.play()

	await game_over_player.finished


# ============================================================
# INTERNAL
# ============================================================


func _stop_charge_audio() -> void:
	charge_player.stop()
	charge_phase = ChargePhase.NONE


func _play_sound(
	audio_stream: AudioStream,
	volume_db: float = 0.0,
	pitch_scale: float = 1.0
) -> int:
	if audio_stream == null:
		return (
			AudioStreamPlaybackPolyphonic.INVALID_ID
		)

	if polyphonic_playback == null:
		return (
			AudioStreamPlaybackPolyphonic.INVALID_ID
		)

	return polyphonic_playback.play_stream(
		audio_stream,
		0.0,
		volume_db,
		pitch_scale
	)
