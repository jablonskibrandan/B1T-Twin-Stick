class_name UpgradeDefinition
extends Resource


@export_category("Identity")

## Must be unique.
@export var upgrade_id: StringName

@export var title: String = "NEW UPGRADE"

@export_multiline var benefit_text: String

@export_multiline var downside_text: String

@export var icon: Texture2D


@export_category("Availability")

@export_range(1, 100, 1)
var minimum_wave: int = 1

@export_range(1, 100, 1)
var maximum_stacks: int = 1


@export_category("Effects")

## Add both the positive and negative effects here.
@export var effects: Array[UpgradeEffect] = []


func get_button_text() -> String:
	return "%s\n\n+ %s\n\n- %s" % [
		title,
		benefit_text,
		downside_text
	]
