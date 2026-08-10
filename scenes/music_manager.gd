class_name MusicManager
extends Node


enum MusicMode {
	GAMEPLAY,
	SHOP,
	GAME_OVER
}


enum GameplayTrack {
	AWAKE = 0,
	DROWSY = 1,
	VERY_SLEEPY = 2
}


@export_category("Gameplay Music")

@export var awake_music: AudioStream
@export var drowsy_music: AudioStream
@export var very_sleepy_music: AudioStream


@export_category("Special Music")

@export var shop_music: AudioStream
@export var game_over_music: AudioStream


@export_category("Transition")

@export_range(0.05, 2.0, 0.05)
var crossfade_duration: float = 0.30

@export_range(-80.0, 0.0, 1.0)
var music_volume_db: float = -10.0


@onready var gameplay_player: AudioStreamPlayer = $MusicPlayerA
@onready var special_player: AudioStreamPlayer = $MusicPlayerB


var synchronized_music: AudioStreamSynchronized

var music_mode: MusicMode = MusicMode.GAMEPLAY

var current_gameplay_track: GameplayTrack = (
	GameplayTrack.AWAKE
)

var gameplay_transition_tween: Tween
var special_transition_tween: Tween

var game_over_started: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_setup_synchronized_gameplay_music()

	special_player.volume_linear = 0.0


# ============================================================
# SETUP
# ============================================================


func _setup_synchronized_gameplay_music() -> void:
	if awake_music == null:
		push_error(
			"MusicManager: Awake Music is not assigned."
		)
		return

	if drowsy_music == null:
		push_error(
			"MusicManager: Drowsy Music is not assigned."
		)
		return

	if very_sleepy_music == null:
		push_error(
			"MusicManager: Very Sleepy Music is not assigned."
		)
		return

	# --------------------------------------------------------
	# IMPORTANT:
	#
	# All three gameplay tracks are placed inside ONE
	# AudioStreamSynchronized resource.
	#
	# Godot starts all three at exactly the same time.
	#
	# --------------------------------------------------------

	synchronized_music = AudioStreamSynchronized.new()

	synchronized_music.stream_count = 3

	synchronized_music.set_sync_stream(
		GameplayTrack.AWAKE,
		awake_music
	)

	synchronized_music.set_sync_stream(
		GameplayTrack.DROWSY,
		drowsy_music
	)

	synchronized_music.set_sync_stream(
		GameplayTrack.VERY_SLEEPY,
		very_sleepy_music
	)

	# Awake starts audible.
	synchronized_music.set_sync_stream_volume(
		GameplayTrack.AWAKE,
		0.0
	)

	# Other two are silent but PLAYING.
	synchronized_music.set_sync_stream_volume(
		GameplayTrack.DROWSY,
		-80.0
	)

	synchronized_music.set_sync_stream_volume(
		GameplayTrack.VERY_SLEEPY,
		-80.0
	)

	gameplay_player.stream = synchronized_music

	gameplay_player.volume_db = music_volume_db

	gameplay_player.play()


# ============================================================
# SLEEPINESS MUSIC
# ============================================================


func on_sleepiness_changed(
	current_sleepiness: float,
	maximum_sleepiness: float
) -> void:
	if maximum_sleepiness <= 0.0:
		return

	if synchronized_music == null:
		return

	var sleep_ratio := clampf(
		current_sleepiness
		/ maximum_sleepiness,
		0.0,
		1.0
	)

	var desired_track: GameplayTrack

	if sleep_ratio < 0.33:
		desired_track = GameplayTrack.AWAKE

	elif sleep_ratio < 0.66:
		desired_track = GameplayTrack.DROWSY

	else:
		desired_track = (
			GameplayTrack.VERY_SLEEPY
		)

	if desired_track == current_gameplay_track:
		return

	_crossfade_gameplay_track(
		current_gameplay_track,
		desired_track
	)

	current_gameplay_track = desired_track


# ============================================================
# GAMEPLAY TRACK CROSSFADE
# ============================================================


func _crossfade_gameplay_track(
	from_track: GameplayTrack,
	to_track: GameplayTrack
) -> void:
	if synchronized_music == null:
		return

	if gameplay_transition_tween != null:
		gameplay_transition_tween.kill()

	# Force all non-relevant tracks silent first.
	for index in range(3):
		if (
			index != from_track
			and index != to_track
		):
			synchronized_music.set_sync_stream_volume(
				index,
				-80.0
			)

	gameplay_transition_tween = create_tween()

	gameplay_transition_tween.set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)

	gameplay_transition_tween.set_parallel(
		true
	)

	# Fade old layer out using linear amplitude.
	gameplay_transition_tween.tween_method(
		func(value: float) -> void:
			_set_sync_volume_linear(
				from_track,
				value
			),
		1.0,
		0.0,
		crossfade_duration
	)

	# Fade new layer in at the SAME timeline position.
	gameplay_transition_tween.tween_method(
		func(value: float) -> void:
			_set_sync_volume_linear(
				to_track,
				value
			),
		0.0,
		1.0,
		crossfade_duration
	)

	await gameplay_transition_tween.finished

	_set_sync_volume_linear(
		from_track,
		0.0
	)

	_set_sync_volume_linear(
		to_track,
		1.0
	)


func _set_sync_volume_linear(
	track: int,
	linear_volume: float
) -> void:
	if synchronized_music == null:
		return

	linear_volume = clampf(
		linear_volume,
		0.0,
		1.0
	)

	var volume_db: float

	if linear_volume <= 0.0001:
		volume_db = -80.0

	else:
		volume_db = linear_to_db(
			linear_volume
		)

	synchronized_music.set_sync_stream_volume(
		track,
		volume_db
	)


# ============================================================
# SHOP
# ============================================================


func on_shop_opened() -> void:
	if game_over_started:
		return

	if music_mode == MusicMode.SHOP:
		return

	music_mode = MusicMode.SHOP

	if special_transition_tween != null:
		special_transition_tween.kill()

	if shop_music == null:
		# Still pause gameplay music even if there is
		# accidentally no shop music.
		gameplay_player.stream_paused = true
		return

	special_player.stop()

	special_player.stream = shop_music
	special_player.volume_linear = 0.0
	special_player.play()

	var target_volume := db_to_linear(
		music_volume_db
	)

	special_transition_tween = create_tween()

	special_transition_tween.set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)

	special_transition_tween.set_parallel(
		true
	)

	special_transition_tween.tween_property(
		gameplay_player,
		"volume_linear",
		0.0,
		crossfade_duration
	)

	special_transition_tween.tween_property(
		special_player,
		"volume_linear",
		target_volume,
		crossfade_duration
	)

	await special_transition_tween.finished

	# Pause the synchronized battle tracks exactly where
	# they are instead of saving/seeking a timestamp.
	gameplay_player.stream_paused = true

	gameplay_player.volume_linear = (
		target_volume
	)


func on_shop_closed() -> void:
	if game_over_started:
		return

	if music_mode != MusicMode.SHOP:
		return

	music_mode = MusicMode.GAMEPLAY

	if special_transition_tween != null:
		special_transition_tween.kill()

	# Resume all three synchronized battle layers at the
	# exact position where they were paused.
	gameplay_player.stream_paused = false
	gameplay_player.volume_linear = 0.0

	var target_volume := db_to_linear(
		music_volume_db
	)

	special_transition_tween = create_tween()

	special_transition_tween.set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)

	special_transition_tween.set_parallel(
		true
	)

	special_transition_tween.tween_property(
		special_player,
		"volume_linear",
		0.0,
		crossfade_duration
	)

	special_transition_tween.tween_property(
		gameplay_player,
		"volume_linear",
		target_volume,
		crossfade_duration
	)

	await special_transition_tween.finished

	special_player.stop()

	special_player.volume_linear = 0.0

	gameplay_player.volume_linear = (
		target_volume
	)


# ============================================================
# GAME OVER
# ============================================================


func on_game_over() -> void:
	if game_over_started:
		return

	game_over_started = true
	music_mode = MusicMode.GAME_OVER

	if gameplay_transition_tween != null:
		gameplay_transition_tween.kill()

	if special_transition_tween != null:
		special_transition_tween.kill()

	# Make sure gameplay is not left paused from the shop.
	gameplay_player.stream_paused = false

	if game_over_music == null:
		gameplay_player.stop()
		return

	special_player.stop()

	special_player.stream = game_over_music
	special_player.volume_linear = 0.0

	special_player.play()

	var target_volume := db_to_linear(
		music_volume_db
	)

	special_transition_tween = create_tween()

	special_transition_tween.set_pause_mode(
		Tween.TWEEN_PAUSE_PROCESS
	)

	special_transition_tween.set_parallel(
		true
	)

	special_transition_tween.tween_property(
		gameplay_player,
		"volume_linear",
		0.0,
		crossfade_duration
	)

	special_transition_tween.tween_property(
		special_player,
		"volume_linear",
		target_volume,
		crossfade_duration
	)

	await special_transition_tween.finished

	gameplay_player.stop()

	gameplay_player.volume_linear = (
		target_volume
	)

	special_player.volume_linear = (
		target_volume
	)
