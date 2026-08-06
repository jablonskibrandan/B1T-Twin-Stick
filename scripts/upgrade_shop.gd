class_name UpgradeShop
extends Control


signal upgrade_selected(upgrade_id: StringName)
signal shop_closed


@export_category("Upgrade Pool")

@export var upgrade_pool: UpgradePool


@export_category("Scene References")

@export var wave_manager_path := NodePath(
	"../../WaveManager"
)

@export var player_path := NodePath(
	"../../World/Player"
)

@export var kid_display_path := NodePath(
	"../KidDisplay"
)


@export var title_label: Label 
@export var subtitle_label: Label

@export var option_one_button: Button
@export var option_two_button: Button
@export var option_three_button: Button


@onready var wave_manager: WaveManager = get_node(
	wave_manager_path
) as WaveManager

@onready var player: TwinStickPlayer = get_node(
	player_path
) as TwinStickPlayer

@onready var kid_display: KidDisplay = get_node(
	kid_display_path
) as KidDisplay


var option_buttons: Array[Button] = []

var current_options: Array[UpgradeDefinition] = []

## Stores upgrade ID → number of times selected.
var upgrade_stacks: Dictionary = {}

## Used to avoid presenting the same upgrades in consecutive shops.
var previous_offer_ids: Array[StringName] = []

var shop_is_open: bool = false

var random := RandomNumberGenerator.new()


func _ready() -> void:
	# Allows the shop to keep processing
	process_mode = Node.PROCESS_MODE_ALWAYS

	random.randomize()
	hide()

	option_buttons = [
		option_one_button,
		option_two_button,
		option_three_button
	]

	for index in range(option_buttons.size()):
		var button := option_buttons[index]

		button.custom_minimum_size.y = 88.0

		button.pressed.connect(
			_on_upgrade_button_pressed.bind(index)
		)

	if wave_manager == null:
		push_error(
			"UpgradeShop: WaveManager was not found."
		)
		return

	if player == null:
		push_error(
			"UpgradeShop: Player was not found."
		)
		return

	if kid_display == null:
		push_error(
			"UpgradeShop: KidDisplay was not found."
		)
		return

	if not wave_manager.upgrade_shop_occurs.is_connected(
		_on_upgrade_shop_occurs
	):
		wave_manager.upgrade_shop_occurs.connect(
			_on_upgrade_shop_occurs
		)


func _on_upgrade_shop_occurs(
	completed_wave_number: int
) -> void:
	if shop_is_open:
		return

	shop_is_open = true

	title_label.text = (
		"WAVE %d COMPLETE"
		% completed_wave_number
	)

	subtitle_label.text = (
		"CHOOSE ONE — EVERY UPGRADE HAS A COST"
	)

	_generate_random_options()

	_set_gameplay_enabled(false)

	show()
	_focus_first_available_button()


func _generate_random_options() -> void:
	var available_upgrades := _get_available_upgrades()

	var non_repeating_upgrades: Array[UpgradeDefinition] = []

	# Prefer upgrades that were not shown in the previous shop.
	for upgrade: UpgradeDefinition in available_upgrades:
		if not previous_offer_ids.has(
			upgrade.upgrade_id
		):
			non_repeating_upgrades.append(upgrade)

	# Only filter previous choices when at least three alternatives exist.
	if non_repeating_upgrades.size() >= option_buttons.size():
		available_upgrades = non_repeating_upgrades

	current_options.clear()
	previous_offer_ids.clear()

	_reset_option_buttons()

	var option_count := mini(
		option_buttons.size(),
		available_upgrades.size()
	)

	for option_index in range(option_count):
		var random_index := random.randi_range(
			0,
			available_upgrades.size() - 1
		)

		var selected_upgrade: UpgradeDefinition = (
			available_upgrades[random_index]
		)

		# Removing the selected upgrade prevents duplicate
		# choices in the current shop.
		available_upgrades.remove_at(random_index)

		current_options.append(selected_upgrade)

		previous_offer_ids.append(
			selected_upgrade.upgrade_id
		)

		_configure_option_button(
			option_buttons[option_index],
			selected_upgrade
		)

	if current_options.is_empty():
		subtitle_label.text = (
			"NO UPGRADES ARE CURRENTLY AVAILABLE"
		)


func _get_available_upgrades() -> Array[UpgradeDefinition]:
	var available: Array[UpgradeDefinition] = []

	if upgrade_pool == null:
		push_error(
			"UpgradeShop: Upgrade Pool is not assigned."
		)
		return available

	for upgrade: UpgradeDefinition in upgrade_pool.upgrades:
		if upgrade == null:
			continue

		if upgrade.upgrade_id.is_empty():
			push_warning(
				"UpgradeShop: An upgrade has no Upgrade ID."
			)
			continue

		if wave_manager.wave_number < upgrade.minimum_wave:
			continue

		var current_stack_count := get_upgrade_stack_count(
			upgrade.upgrade_id
		)

		if current_stack_count >= upgrade.maximum_stacks:
			continue

		if not _upgrade_can_apply(upgrade):
			continue

		available.append(upgrade)

	return available


func _upgrade_can_apply(
	upgrade: UpgradeDefinition
) -> bool:
	if upgrade == null:
		return false

	if upgrade.effects.is_empty():
		push_warning(
			"UpgradeShop: '%s' has no effects."
			% upgrade.title
		)
		return false

	for effect: UpgradeEffect in upgrade.effects:
		if effect == null:
			push_warning(
				"UpgradeShop: '%s' contains an empty effect."
				% upgrade.title
			)
			return false

		if not effect.can_apply(
			player,
			kid_display,
			wave_manager
		):
			return false

	return true


func _reset_option_buttons() -> void:
	for button: Button in option_buttons:
		button.disabled = true
		button.text = "NO UPGRADE AVAILABLE"
		button.tooltip_text = ""


func _configure_option_button(
	button: Button,
	upgrade: UpgradeDefinition
) -> void:
	button.disabled = false
	button.text = upgrade.get_button_text()

	var current_stack_count := get_upgrade_stack_count(
		upgrade.upgrade_id
	)

	button.tooltip_text = (
		"Current stacks: %d / %d"
		% [
			current_stack_count,
			upgrade.maximum_stacks
		]
	)


func _on_upgrade_button_pressed(
	option_index: int
) -> void:
	if not shop_is_open:
		return

	if option_index < 0:
		return

	if option_index >= current_options.size():
		return

	var selected_upgrade := current_options[option_index]

	if selected_upgrade == null:
		return

	# Disable the buttons immediately to prevent double-clicking.
	_set_option_buttons_disabled(true)

	if not _apply_upgrade(selected_upgrade):
		subtitle_label.text = (
			"THE UPGRADE COULD NOT BE APPLIED"
		)

		_set_option_buttons_disabled(false)
		return

	var upgrade_id := selected_upgrade.upgrade_id

	upgrade_stacks[upgrade_id] = (
		get_upgrade_stack_count(upgrade_id) + 1
	)

	upgrade_selected.emit(upgrade_id)

	print(
		"Upgrade selected: ",
		selected_upgrade.title,
		" | Stacks: ",
		get_upgrade_stack_count(upgrade_id),
		" / ",
		selected_upgrade.maximum_stacks
	)

	_finish_shop()


func _apply_upgrade(
	upgrade: UpgradeDefinition
) -> bool:
	if upgrade == null:
		return false

	# Validate every effect before modifying any values.
	# This prevents an upgrade from being partially applied.
	for effect: UpgradeEffect in upgrade.effects:
		if effect == null:
			return false

		if not effect.can_apply(
			player,
			kid_display,
			wave_manager
		):
			push_error(
				"UpgradeShop: Cannot apply upgrade '%s'."
				% upgrade.title
			)
			return false

	# Apply every effect after validation succeeds.
	for effect: UpgradeEffect in upgrade.effects:
		var applied_successfully := effect.apply(
			player,
			kid_display,
			wave_manager
		)

		if not applied_successfully:
			push_error(
				"UpgradeShop: An effect failed while applying '%s'."
				% upgrade.title
			)
			return false

	return true


func _set_option_buttons_disabled(
	disabled: bool
) -> void:
	for button: Button in option_buttons:
		if button.text == "NO UPGRADE AVAILABLE":
			button.disabled = true
		else:
			button.disabled = disabled


func _set_gameplay_enabled(
	enabled: bool
) -> void:
	if player != null:
		player.set_controls_enabled(enabled)

	if kid_display != null:
		# Prevents passive sleepiness from increasing
		# while the player reads the shop.
		kid_display.set_process(enabled)


func _focus_first_available_button() -> void:
	for button: Button in option_buttons:
		if not button.disabled:
			button.grab_focus()
			return


func _finish_shop() -> void:
	if not shop_is_open:
		return

	shop_is_open = false

	hide()

	_set_gameplay_enabled(true)

	current_options.clear()

	shop_closed.emit()

	wave_manager.complete_upgrade_shop()


func get_upgrade_stack_count(
	upgrade_id: StringName
) -> int:
	return int(
		upgrade_stacks.get(upgrade_id, 0)
	)
