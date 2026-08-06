class_name UpgradeEffect
extends Resource


enum EffectType {
	NUMERIC_PROPERTY,
	CHANGE_MAXIMUM_HEALTH
}


enum Target {
	PLAYER,
	KID_DISPLAY,
	WAVE_MANAGER
}


enum Operation {
	ADD,
	MULTIPLY,
	SET
}


@export_category("Effect")

@export var effect_type: EffectType = EffectType.NUMERIC_PROPERTY

@export var target: Target = Target.PLAYER

## The exact exported variable name to modify.
## Examples:
## move_speed
## shots_per_second
## passive_sleep_per_second
## enemy_health_multiplier
@export var property_name: StringName

@export var operation: Operation = Operation.ADD

## ADD: value is added.
## MULTIPLY: current value is multiplied by value.
## SET: property becomes value.
@export var value: float = 0.0


@export_category("Optional Limits")

@export var use_minimum: bool = false
@export var minimum_value: float = 0.0

@export var use_maximum: bool = false
@export var maximum_value: float = 100.0


@export_category("Maximum Health Effect")

## Used only when Effect Type is CHANGE_MAXIMUM_HEALTH.
@export var maximum_health_change: int = 0

## Health immediately restored after changing maximum health.
@export var heal_amount: int = 0


func can_apply(
	player: TwinStickPlayer,
	kid_display: KidDisplay,
	wave_manager: WaveManager
) -> bool:
	match effect_type:
		EffectType.NUMERIC_PROPERTY:
			var target_object := _get_target_object(
				player,
				kid_display,
				wave_manager
			)

			if target_object == null:
				push_error(
					"UpgradeEffect: Target object is null."
				)
				return false

			if property_name.is_empty():
				push_error(
					"UpgradeEffect: Property name is empty."
				)
				return false

			if not _object_has_property(
				target_object,
				property_name
			):
				push_error(
					"UpgradeEffect: %s does not have property '%s'."
					% [
						target_object.name,
						property_name
					]
				)
				return false

			var current_value: Variant = target_object.get(
				property_name
			)

			var current_type := typeof(current_value)

			if (
				current_type != TYPE_INT
				and current_type != TYPE_FLOAT
			):
				push_error(
					"UpgradeEffect: Property '%s' is not numeric."
					% property_name
				)
				return false

			return true

		EffectType.CHANGE_MAXIMUM_HEALTH:
			push_warning(
				"UpgradeEffect: Health upgrades are disabled because "
				+ "the player no longer uses HP."
			)
			return false

	return false


func apply(
	player: TwinStickPlayer,
	kid_display: KidDisplay,
	wave_manager: WaveManager
) -> bool:
	if not can_apply(
		player,
		kid_display,
		wave_manager
	):
		return false

	match effect_type:
		EffectType.NUMERIC_PROPERTY:
			return _apply_numeric_property(
				player,
				kid_display,
				wave_manager
			)

		EffectType.CHANGE_MAXIMUM_HEALTH:
			return false

	return false


func _apply_numeric_property(
	player: TwinStickPlayer,
	kid_display: KidDisplay,
	wave_manager: WaveManager
) -> bool:
	var target_object := _get_target_object(
		player,
		kid_display,
		wave_manager
	)

	var current_value: Variant = target_object.get(
		property_name
	)

	var current_number := float(current_value)
	var new_number := current_number

	match operation:
		Operation.ADD:
			new_number = current_number + value

		Operation.MULTIPLY:
			new_number = current_number * value

		Operation.SET:
			new_number = value

	if use_minimum:
		new_number = maxf(
			new_number,
			minimum_value
		)

	if use_maximum:
		new_number = minf(
			new_number,
			maximum_value
		)

	# Preserve integer properties as integers.
	if typeof(current_value) == TYPE_INT:
		target_object.set(
			property_name,
			roundi(new_number)
		)
	else:
		target_object.set(
			property_name,
			new_number
		)

	return true


func _get_target_object(
	player: TwinStickPlayer,
	kid_display: KidDisplay,
	wave_manager: WaveManager
) -> Object:
	match target:
		Target.PLAYER:
			return player

		Target.KID_DISPLAY:
			return kid_display

		Target.WAVE_MANAGER:
			return wave_manager

	return null


func _object_has_property(
	target_object: Object,
	wanted_property: StringName
) -> bool:
	for property_information: Dictionary in (
		target_object.get_property_list()
	):
		var found_name := StringName(
			property_information.get("name", "")
		)

		if found_name == wanted_property:
			return true

	return false
