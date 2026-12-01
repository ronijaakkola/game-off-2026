class_name SettingsMenu
extends MenuScreen
## The settings screen: one control per setting, bound to [code]Settings[/code]. Each control
## is named after its setting in PascalCase and marked [code]unique_name_in_owner[/code]:
## [code]%MasterVolume[/code] drives [code]Settings.master_volume[/code]. A float setting
## takes a Range (an HSlider), a bool one a BaseButton (a CheckButton). The name is the only
## link, so a new setting without its control fails as the screen loads.
## A menu opens it over itself ([MenuScreen]).
## The last card holds Share gameplay data where the game can go online
## ([method Online.can_go_online]), and, where [member offers_campaign_reset] is on, a Reset
## campaign button, held to confirm, which forgets the run and how far the player has got
## ([method Campaign.reset]), as well as the tutorial and the feature hints seen, so the
## game starts as on a first visit. With nothing to reset it is off, and says so. With
## neither row, the card isn't there. Its heading names what it holds: Data and progress,
## Gameplay data or Campaign progress.

## The campaign was reset from the screen.
signal campaign_reset

## The last card's heading and icon: by whether it holds Share gameplay data, then Reset
## campaign.
const DATA_HEADINGS: Dictionary[bool, Dictionary] = {
	true: {true: "Data and progress", false: "Gameplay data"},
	false: {true: "Campaign progress", false: ""},
}
const DATA_ICON := preload("res://ui/icons/chart_no_axes_column.svg")
const PROGRESS_ICON := preload("res://shared/icons/flag.svg")

## Whether the screen offers to reset the campaign. The main menu's does; the pause menu's
## doesn't, since the run under it would save over the reset at the next planet.
@export var offers_campaign_reset := false

# Each setting's control, by the setting's name.
var _controls: Dictionary[String, Control] = {}


func _ready() -> void:
	super._ready()
	for setting: String in Settings.get_names():
		_bind(setting)
	_read_settings()


func _opening() -> void:
	_read_settings()
	_show_data_card()


func _first_control() -> Control:
	return %MasterVolume


# Connects the control named after [param setting], so changing it changes the setting.
func _bind(setting: String) -> void:
	var control := get_node_or_null("%" + setting.to_pascal_case()) as Control
	var value: Variant = Settings.get(setting)
	if value is float and control is Range:
		# Every step of a drag is heard at once. Settings saves once the steps stop.
		(control as Range).value_changed.connect(func(v: float) -> void: Settings.set(setting, v))
	elif value is bool and control is BaseButton:
		(control as BaseButton).toggled.connect(func(on: bool) -> void: Settings.set(setting, on))
	else:
		var kind := "an HSlider" if value is float else "a CheckButton"
		var message := "Settings.%s has no control in the settings screen: add %s with the unique name %s"
		push_error(message % [setting, kind, setting.to_pascal_case()])
		return
	_controls[setting] = control


func _read_settings() -> void:
	for setting: String in _controls:
		var control := _controls[setting]
		if control is Range:
			(control as Range).set_value_no_signal(Settings.get(setting))
		else:
			(control as BaseButton).set_pressed_no_signal(Settings.get(setting))


# Reset campaign is off, with a tooltip saying why, while there is nothing to reset.
func _show_data_card() -> void:
	%ShareGameplayDataRow.visible = Online.can_go_online()
	%ResetRow.visible = offers_campaign_reset
	%DataCard.visible = %ShareGameplayDataRow.visible or %ResetRow.visible
	var sharing: bool = %ShareGameplayDataRow.visible
	(%DataHeading as Label).text = DATA_HEADINGS[sharing][%ResetRow.visible]
	(%DataHeadingIcon as TextureRect).texture = DATA_ICON if sharing else PROGRESS_ICON
	_set_resettable(Campaign.has_progress())


func _set_resettable(resettable: bool) -> void:
	%ResetCampaignButton.disabled = not resettable
	%ResetCampaignButton.focus_mode = Control.FOCUS_ALL if resettable else Control.FOCUS_NONE
	(%Tooltip as Tooltip).muted = resettable


# Turns off once done, so the screen doesn't jump and the player sees it was done.
func _on_reset_campaign_button_confirmed() -> void:
	Campaign.reset()
	_set_resettable(false)
	FocusRing.grab(%BackButton as Control)
	campaign_reset.emit()


func _on_sfx_volume_drag_ended(_value_changed: bool) -> void:
	Feedback.click_sound()
