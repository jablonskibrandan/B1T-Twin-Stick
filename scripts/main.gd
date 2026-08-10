extends Node2D


@export var explosion_scene: PackedScene


@onready var player: TwinStickPlayer = $World/Player
@onready var wave_manager: WaveManager = $WaveManager
@onready var effects: Node2D = $World/Effects
@onready var kid_display: KidDisplay = $HUD/KidDisplay

@onready var score_label: Label = $HUD/ScoreLabel
@onready var wave_label: Label = $HUD/WaveLabel
@onready var sleep_label: Label = $HUD/SleepLabel
@onready var announcement_label: Label = (
	$HUD/AnnouncementLabel
)

@onready var gameplay_flash: ColorRect = (
	$HUD/GameplayFlash
)

@onready var game_over_panel: Panel = (
	$HUD/GameOverPanel
)

@onready var game_over_label: Label = (
	$HUD/GameOverPanel/GameOverLabel
)

@onready var sound_manager: GameSoundManager = (
	$SoundManager
)

@onready var music_manager: MusicManager = (
	$MusicManager
)

@onready var upgrade_shop: UpgradeShop = (
	$HUD/UpgradeShop
)


var score: int = 0
var game_over: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_ensure_input_actions()

	_connect_player_signals()
	_connect_sound_signals()
	_connect_sleep_signals()
	_connect_wave_signals()
	_connect_shop_signals()

	kid_display.set_passive_sleep_enabled(
		false
	)

	_on_sleepiness_changed(
		kid_display.sleepiness,
		kid_display.maximum_sleepiness
	)

	music_manager.on_sleepiness_changed(
		kid_display.sleepiness,
		kid_display.maximum_sleepiness
	)

	score_label.text = "SCORE 000000"

	# Make absolutely sure this isn't visible
	# before a real game over occurs.
	game_over_panel.visible = false


# ============================================================
# SIGNAL CONNECTIONS
# ============================================================


func _connect_player_signals() -> void:
	player.hit.connect(
		kid_display.on_player_hit
	)

	if not player.charged_shot_fired.is_connected(
		kid_display.on_charged_shot_fired
	):
		player.charged_shot_fired.connect(
			kid_display.on_charged_shot_fired
		)


func _connect_sound_signals() -> void:
	player.normal_shot_fired.connect(
		sound_manager.on_normal_shot_fired
	)

	player.charge_started.connect(
		sound_manager.on_charge_started
	)

	player.charge_cancelled.connect(
		sound_manager.on_charge_cancelled
	)

	player.charged_shot_fired.connect(
		sound_manager.on_charged_shot_fired
	)

	player.hit.connect(
		sound_manager.on_player_hit
	)

	wave_manager.enemy_destroyed.connect(
		sound_manager.on_enemy_destroyed
	)

	wave_manager.enemy_shot_fired.connect(
		sound_manager.on_enemy_shot_fired
	)

	upgrade_shop.upgrade_selected.connect(
		sound_manager.on_upgrade_selected
	)


func _connect_sleep_signals() -> void:
	kid_display.sleepiness_changed.connect(
		_on_sleepiness_changed
	)

	kid_display.sleepiness_changed.connect(
		music_manager.on_sleepiness_changed
	)

	kid_display.fell_asleep.connect(
		_on_kid_fell_asleep
	)


func _connect_wave_signals() -> void:
	wave_manager.wave_started.connect(
		_on_wave_started
	)

	wave_manager.wave_cleared.connect(
		_on_wave_cleared
	)

	wave_manager.enemy_destroyed.connect(
		_on_enemy_destroyed
	)

	wave_manager.combat_state_changed.connect(
		kid_display.set_passive_sleep_enabled
	)

	wave_manager.upgrade_shop_occurs.connect(
		_on_upgrade_shop_opened
	)


func _connect_shop_signals() -> void:
	upgrade_shop.shop_closed.connect(
		_on_upgrade_shop_closed
	)


# ============================================================
# INPUT
# ============================================================


func _unhandled_input(
	event: InputEvent
) -> void:
	if (
		game_over
		and event.is_action_pressed(
			&"restart"
		)
	):
		get_tree().paused = false
		get_tree().reload_current_scene()


# ============================================================
# ENEMY DEATH
# ============================================================


func _on_enemy_destroyed(
	death_position: Vector2,
	score_value: int,
	wake_amount: float
) -> void:
	if game_over:
		return

	score += score_value

	score_label.text = (
		"SCORE %06d"
		% score
	)

	kid_display.apply_explosion_flash(
		wake_amount
	)

	_spawn_explosion(
		death_position
	)

	_flash_gameplay_screen()


func _spawn_explosion(
	death_position: Vector2
) -> void:
	if explosion_scene == null:
		return

	var explosion := (
		explosion_scene.instantiate()
	)

	effects.add_child(
		explosion
	)

	explosion.global_position = (
		death_position
	)


func _flash_gameplay_screen() -> void:
	gameplay_flash.modulate.a = 0.22

	var tween := create_tween()

	tween.tween_property(
		gameplay_flash,
		"modulate:a",
		0.0,
		0.18
	)


# ============================================================
# SLEEPINESS
# ============================================================


func _on_sleepiness_changed(
	current_sleepiness: float,
	maximum_sleepiness: float
) -> void:
	var sleep_percentage := roundi(
		current_sleepiness
		/ maximum_sleepiness
		* 100.0
	)

	sleep_label.text = (
		"SLEEP %03d%%"
		% sleep_percentage
	)


func _on_kid_fell_asleep() -> void:
	_end_game(
		"YOU FELL ASLEEP"
	)


# ============================================================
# WAVES
# ============================================================


func _on_wave_started(
	new_wave: int,
	enemy_count: int
) -> void:
	wave_label.text = (
		"WAVE %02d"
		% new_wave
	)

	_show_announcement(
		"WAVE %d  //  %d ENEMIES"
		% [
			new_wave,
			enemy_count
		]
	)


func _on_wave_cleared(
	cleared_wave: int
) -> void:
	_show_announcement(
		"WAVE %d CLEAR"
		% cleared_wave
	)


func _show_announcement(
	message: String
) -> void:
	announcement_label.text = message
	announcement_label.modulate.a = 1.0

	var tween := create_tween()

	tween.tween_interval(
		0.8
	)

	tween.tween_property(
		announcement_label,
		"modulate:a",
		0.0,
		0.35
	)


# ============================================================
# SHOP / MUSIC
# ============================================================


func _on_upgrade_shop_opened(
	_completed_wave_number: int
) -> void:
	music_manager.on_shop_opened()


func _on_upgrade_shop_closed() -> void:
	music_manager.on_shop_closed()


# ============================================================
# GAME OVER
# ============================================================


func _end_game(
	reason: String
) -> void:
	if game_over:
		return

	# Set immediately so nothing can trigger another game over
	# while we're waiting for the sting.
	game_over = true

	# Stop spawning / wave progression.
	wave_manager.stop()

	# Stop sleep from changing further.
	kid_display.set_passive_sleep_enabled(
		false
	)

	# Stop the player immediately.
	# This also cancels an active charge sound.
	player.set_controls_enabled(
		false
	)

	# Do NOT show the game-over UI yet.
	game_over_panel.visible = false

	# Freeze the actual game.
	get_tree().paused = true

	# ------------------------------------------------
	# GAME IS NOW COMPLETELY FROZEN.
	# ------------------------------------------------

	# Play the sting and wait for the entire sound.
	await sound_manager.play_game_over_sound()

	# ------------------------------------------------
	# STING HAS FINISHED.
	# ------------------------------------------------

	# Start game-over music now.
	music_manager.on_game_over()

	# Build the game-over message.
	game_over_label.text = (
		"%s\n\n"
		+ "FINAL SCORE: %06d\n\n"
		+ "PRESS R TO RESTART"
	) % [
		reason,
		score
	]

	# Finally reveal everything.
	game_over_panel.visible = true


# ============================================================
# INPUT SETUP
# ============================================================


func _ensure_input_actions() -> void:
	_add_key_action(
		&"move_left",
		KEY_A
	)

	_add_key_action(
		&"move_right",
		KEY_D
	)

	_add_key_action(
		&"move_up",
		KEY_W
	)

	_add_key_action(
		&"move_down",
		KEY_S
	)

	_add_key_action(
		&"aim_left",
		KEY_LEFT
	)

	_add_key_action(
		&"aim_right",
		KEY_RIGHT
	)

	_add_key_action(
		&"aim_up",
		KEY_UP
	)

	_add_key_action(
		&"aim_down",
		KEY_DOWN
	)

	_add_key_action(
		&"shoot",
		KEY_SPACE
	)

	_add_mouse_button_action(
		&"shoot",
		MOUSE_BUTTON_LEFT
	)

	_add_joy_axis_action(
		&"move_left",
		JOY_AXIS_LEFT_X,
		-1.0
	)

	_add_joy_axis_action(
		&"move_right",
		JOY_AXIS_LEFT_X,
		1.0
	)

	_add_joy_axis_action(
		&"move_up",
		JOY_AXIS_LEFT_Y,
		-1.0
	)

	_add_joy_axis_action(
		&"move_down",
		JOY_AXIS_LEFT_Y,
		1.0
	)

	_add_joy_axis_action(
		&"aim_left",
		JOY_AXIS_RIGHT_X,
		-1.0
	)

	_add_joy_axis_action(
		&"aim_right",
		JOY_AXIS_RIGHT_X,
		1.0
	)

	_add_joy_axis_action(
		&"aim_up",
		JOY_AXIS_RIGHT_Y,
		-1.0
	)

	_add_joy_axis_action(
		&"aim_down",
		JOY_AXIS_RIGHT_Y,
		1.0
	)

	_add_joy_axis_action(
		&"shoot",
		JOY_AXIS_TRIGGER_RIGHT,
		1.0
	)

	_add_mouse_button_action(
		&"charge_shot",
		MOUSE_BUTTON_RIGHT
	)

	_add_key_action(
		&"restart",
		KEY_R
	)

	_add_key_action(
		&"pause",
		KEY_ESCAPE
	)


func _add_key_action(
	action: StringName,
	keycode: Key
) -> void:
	_ensure_action(
		action
	)

	var event := InputEventKey.new()

	event.physical_keycode = keycode

	if not InputMap.action_has_event(
		action,
		event
	):
		InputMap.action_add_event(
			action,
			event
		)


func _add_mouse_button_action(
	action: StringName,
	button: MouseButton
) -> void:
	_ensure_action(
		action
	)

	var event := InputEventMouseButton.new()

	event.button_index = button

	if not InputMap.action_has_event(
		action,
		event
	):
		InputMap.action_add_event(
			action,
			event
		)


func _add_joy_axis_action(
	action: StringName,
	axis: JoyAxis,
	axis_value: float
) -> void:
	_ensure_action(
		action
	)

	var event := InputEventJoypadMotion.new()

	event.axis = axis
	event.axis_value = axis_value

	if not InputMap.action_has_event(
		action,
		event
	):
		InputMap.action_add_event(
			action,
			event
		)


func _ensure_action(
	action: StringName
) -> void:
	if not InputMap.has_action(
		action
	):
		InputMap.add_action(
			action,
			0.2
		)
