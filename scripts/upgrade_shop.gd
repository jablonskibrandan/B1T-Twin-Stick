class_name UpgradeShop
extends Control


signal upgrade_selected(upgrade_id: StringName)
signal shop_closed


@export_category("Scene References")

## These defaults are correct when this scene is instanced as HUD/UpgradeShop.
@export var wave_manager_path: NodePath = NodePath("../../WaveManager")
@export var player_path: NodePath = NodePath("../../World/Player")


@export_category("Upgrade Values")

@export_range(0.1, 10.0, 0.05)
var fire_rate_increase: float = 1.25

@export_range(1.0, 200.0, 1.0)
var move_speed_increase: float = 30.0

@export_range(0.1, 10.0, 0.05)
var charged_damage_increase: float = 0.75

@export_range(1, 10, 1)
var charged_pierce_increase: int = 1


@onready var title_label: Label = %Title
@onready var subtitle_label: Label = %Subtitle
@onready var fire_rate_button: Button = %FireRateButton
@onready var move_speed_button: Button = %MoveSpeedButton
@onready var charge_button: Button = %ChargeButton


var wave_manager: Node
var player: Node
var shop_is_open: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

	fire_rate_button.pressed.connect(_on_fire_rate_selected)
	move_speed_button.pressed.connect(_on_move_speed_selected)
	charge_button.pressed.connect(_on_charge_selected)

	wave_manager = get_node_or_null(wave_manager_path)
	player = get_node_or_null(player_path)

	if wave_manager == null:
		push_error(
			(
				"UpgradeShop: Could not find the WaveManager at %s. "
				+ "Assign Wave Manager Path in the Inspector."
			) % wave_manager_path
		)
		return

	if player == null:
		push_error(
			(
				"UpgradeShop: Could not find the player at %s. "
				+ "Assign Player Path in the Inspector."
			) % player_path
		)
		return

	if not wave_manager.has_signal(&"upgrade_shop_occurs"):
		push_error(
			"UpgradeShop: WaveManager does not have an "
			+ "upgrade_shop_occurs signal."
		)
		return

	var shop_callable := Callable(
		self,
		&"_on_upgrade_shop_occurs"
	)

	if not wave_manager.is_connected(
		&"upgrade_shop_occurs",
		shop_callable
	):
		wave_manager.connect(
			&"upgrade_shop_occurs",
			shop_callable
		)

	_refresh_button_availability()


## The default value lets this work with either:
## signal upgrade_shop_occurs()
## or:
## signal upgrade_shop_occurs(completed_wave_number: int)
func _on_upgrade_shop_occurs(
	completed_wave_number: int = -1
) -> void:
	if shop_is_open:
		return

	shop_is_open = true

	var displayed_wave := completed_wave_number
	if displayed_wave < 0 and _has_property(
		wave_manager,
		&"wave_number"
	):
		displayed_wave = int(
			wave_manager.get(&"wave_number")
		)

	if displayed_wave >= 0:
		title_label.text = (
			"WAVE %d COMPLETE"
			% displayed_wave
		)
	else:
		title_label.text = "UPGRADE BREAK"

	subtitle_label.text = "CHOOSE ONE UPGRADE"
	_refresh_button_availability()
	_set_player_controls(false)
	show()
	fire_rate_button.grab_focus()


func _on_fire_rate_selected() -> void:
	if not _increase_numeric_property(
		player,
		&"shots_per_second",
		fire_rate_increase
	):
		_show_upgrade_error(
			"Player is missing shots_per_second."
		)
		return

	upgrade_selected.emit(&"fire_rate")
	_finish_shop()


func _on_move_speed_selected() -> void:
	if not _increase_numeric_property(
		player,
		&"move_speed",
		move_speed_increase
	):
		_show_upgrade_error(
			"Player is missing move_speed."
		)
		return

	upgrade_selected.emit(&"move_speed")
	_finish_shop()


func _on_charge_selected() -> void:
	var upgraded_something := false

	if _increase_numeric_property(
		player,
		&"maximum_charge_damage_multiplier",
		charged_damage_increase
	):
		upgraded_something = true

	if _increase_integer_property(
		player,
		&"maximum_charged_enemy_hits",
		charged_pierce_increase
	):
		upgraded_something = true

	if not upgraded_something:
		_show_upgrade_error(
			"Add the charged-shot variables to the player first."
		)
		return

	upgrade_selected.emit(&"charged_shot")
	_finish_shop()


func _finish_shop() -> void:
	if not shop_is_open:
		return

	shop_is_open = false
	hide()
	_set_player_controls(true)
	shop_closed.emit()

	if wave_manager != null and wave_manager.has_method(
		&"complete_upgrade_shop"
	):
		wave_manager.call(&"complete_upgrade_shop")
	else:
		push_error(
			"UpgradeShop: WaveManager needs a "
			+ "complete_upgrade_shop() method before the next "
			+ "wave can begin."
		)


func _set_player_controls(enabled: bool) -> void:
	if player == null:
		return

	player.set_process_unhandled_input(enabled)
	player.set_process_input(enabled)

	if _has_property(player, &"controls_enabled"):
		player.set(&"controls_enabled", enabled)
	else:
		# This fallback works with the original template player.
		player.set_physics_process(enabled)

	if not enabled and player is CharacterBody2D:
		(player as CharacterBody2D).velocity = Vector2.ZERO


func _refresh_button_availability() -> void:
	if player == null:
		return

	fire_rate_button.disabled = not _has_property(
		player,
		&"shots_per_second"
	)

	move_speed_button.disabled = not _has_property(
		player,
		&"move_speed"
	)

	charge_button.disabled = not (
		_has_property(
			player,
			&"maximum_charge_damage_multiplier"
		)
		or _has_property(
			player,
			&"maximum_charged_enemy_hits"
		)
	)


func _increase_numeric_property(
	object: Object,
	property_name: StringName,
	amount: float
) -> bool:
	if not _has_property(object, property_name):
		return false

	var current_value: Variant = object.get(property_name)
	var value_type := typeof(current_value)

	if value_type != TYPE_FLOAT and value_type != TYPE_INT:
		return false

	object.set(
		property_name,
		float(current_value) + amount
	)
	return true


func _increase_integer_property(
	object: Object,
	property_name: StringName,
	amount: int
) -> bool:
	if not _has_property(object, property_name):
		return false

	var current_value: Variant = object.get(property_name)
	if typeof(current_value) != TYPE_INT:
		return false

	object.set(
		property_name,
		int(current_value) + amount
	)
	return true


func _has_property(
	object: Object,
	property_name: StringName
) -> bool:
	for property_data: Dictionary in object.get_property_list():
		if StringName(property_data["name"]) == property_name:
			return true

	return false


func _show_upgrade_error(message: String) -> void:
	subtitle_label.text = message
