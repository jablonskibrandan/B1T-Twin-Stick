class_name MusicManager
extends Node


enum MusicMode {
	GAMEPLAY,
	SHOP,
	GAME_OVER
}


@export_category("Gameplay Music")

@export var awake_music: AudioStream
@export var drowsy_music: AudioStream
@export var very_sleepy_music: AudioStream


@export_category("Special Music")

@export var shop_music: AudioStream
@export var game_over_music: AudioStream


@export_category("Transition")

## How long it takes to blend from one track to another.
@export_range(0.1, 5.0, 0.1)
var crossfade_duration: float = 1.25

## Normal music volume.
@export_range(-80.0, 0.0, 1.0)
var music_volume_db: float = -8.0


@onready var player_a: AudioStreamPlayer = $MusicPlayerA
@onready var player_b: AudioStreamPlayer = $MusicPlayerB


var active_player: AudioStreamPlayer
var inactive_player: AudioStreamPlayer

var current_stream: AudioStream
var current_gameplay_stream: AudioStream

var music_mode: MusicMode = MusicMode.GAMEPLAY

var transition_tween: Tween

## Position of the gameplay music when entering the shop.
var saved_gameplay_position: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	active_player = player_a
	inactive_player = player_b

	player_a.volume_db = music_volume_db
	player_b.volume_db = -80.0

	current_gameplay_stream = awake_music

	_start_initial_music()


func _start_initial_music() -> void:
	if awake_music == null:
		push_warning(
			"MusicManager: Awake Music has not been assigned."
		)
		return

	active_player.stream = awake_music
	active_player.volume_db = music_volume_db
	active_player.play()

	current_stream = awake_music
	current_gameplay_stream = awake_music


# ----------------------------------------------------
# SLEEPINESS MUSIC
# ----------------------------------------------------


func on_sleepiness_changed(
	current_sleepiness: float,
	maximum_sleepiness: float
) -> void:
	if maximum_sleepiness <= 0.0:
		return

	var sleep_ratio := clampf(
		current_sleepiness / maximum_sleepiness,
		0.0,
		1.0
	)

	var desired_stream: AudioStream

	if sleep_ratio < 0.33:
		desired_stream = awake_music

	elif sleep_ratio < 0.66:
		desired_stream = drowsy_music

	else:
		desired_stream = very_sleepy_music

	if desired_stream == null:
		return

	# Always remember what gameplay track should currently
	# be active, even if the shop is open.
	current_gameplay_stream = desired_stream

	# Do not replace shop or game-over music.
	if music_mode != MusicMode.GAMEPLAY:
		return

	# Sleep-state songs preserve the current song position.
	_crossfade_to(
		desired_stream,
		true
	)


# ----------------------------------------------------
# SHOP MUSIC
# ----------------------------------------------------


func on_shop_opened() -> void:
	if music_mode == MusicMode.GAME_OVER:
		return

	if music_mode == MusicMode.SHOP:
		return

	# Remember exactly where the gameplay song was.
	if active_player.playing:
		saved_gameplay_position = (
			active_player.get_playback_position()
		)

	music_mode = MusicMode.SHOP

	# Shop music starts at the beginning.
	_crossfade_to(
		shop_music,
		false,
		0.0
	)


func on_shop_closed() -> void:
	if music_mode == MusicMode.GAME_OVER:
		return

	if music_mode != MusicMode.SHOP:
		return

	music_mode = MusicMode.GAMEPLAY

	# Return to whichever sleep-state song is currently
	# appropriate, at the position where gameplay music
	# stopped when the shop opened.
	_crossfade_to(
		current_gameplay_stream,
		false,
		saved_gameplay_position
	)


# ----------------------------------------------------
# GAME OVER
# ----------------------------------------------------


func on_game_over() -> void:
	if music_mode == MusicMode.GAME_OVER:
		return

	music_mode = MusicMode.GAME_OVER

	# Game-over music always begins from the start.
	_crossfade_to(
		game_over_music,
		false,
		0.0
	)


# ----------------------------------------------------
# CROSSFADE
# ----------------------------------------------------


func _crossfade_to(
	new_stream: AudioStream,
	keep_playback_position: bool = false,
	forced_position: float = -1.0
) -> void:
	if new_stream == null:
		return

	# Don't restart the exact same track.
	if new_stream == current_stream:
		return

	if transition_tween != null:
		transition_tween.kill()

	var playback_position := 0.0

	# An explicitly supplied position takes priority.
	if forced_position >= 0.0:
		playback_position = forced_position

	# Otherwise gameplay-state transitions inherit
	# the current playback time.
	elif (
		keep_playback_position
		and active_player.playing
	):
		playback_position = (
			active_player.get_playback_position()
		)

	var outgoing_player := active_player
	var incoming_player := inactive_player

	incoming_player.stop()

	incoming_player.stream = new_stream
	incoming_player.volume_db = -80.0

	# Start the incoming song at the correct timestamp.
	incoming_player.play(
		playback_position
	)

	current_stream = new_stream

	transition_tween = create_tween()

	# Music transitions should continue even when the
	# SceneTree is paused by the shop/game over.
	transition_tween.set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)

	transition_tween.set_parallel(
		true
	)

	# Fade old music out.
	transition_tween.tween_property(
		outgoing_player,
		"volume_db",
		-80.0,
		crossfade_duration
	)

	# Fade new music in.
	transition_tween.tween_property(
		incoming_player,
		"volume_db",
		music_volume_db,
		crossfade_duration
	)

	await transition_tween.finished

	outgoing_player.stop()

	# Swap the players.
	active_player = incoming_player
	inactive_player = outgoing_player

	inactive_player.volume_db = -80.0
