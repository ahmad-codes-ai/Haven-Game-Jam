extends Control

@export var step_percent: float = 10.0
@export var vertical_drag: bool = false

@onready var fullscreen_button: BaseButton = $FullscreenButton
@onready var volume_bar: Control = $VolumeBar
@onready var volume_fill: Control = $VolumeBar/Fill
@onready var percent_label: Label = $VolumeBar/PercentLabel

var _master_bus_idx: int
var _dragging_volume: bool = false
var _current_percent: float = 100.0

func _ready() -> void:
	_master_bus_idx = AudioServer.get_bus_index("Master")

	var current_mode := DisplayServer.window_get_mode()
	var is_fullscreen := (
		current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)
	if fullscreen_button is CheckButton or fullscreen_button is CheckBox:
		fullscreen_button.button_pressed = is_fullscreen
	elif fullscreen_button != null:
		fullscreen_button.text = "Fullscreen: ON" if is_fullscreen else "Fullscreen: OFF"

	var is_muted := AudioServer.is_bus_mute(_master_bus_idx)
	var current_db := AudioServer.get_bus_volume_db(_master_bus_idx)
	var pct := 0.0 if is_muted else clampf(db_to_linear(current_db) * 100.0, 0.0, 100.0)
	_set_volume_percent(pct)

	if fullscreen_button != null:
		fullscreen_button.pressed.connect(_on_fullscreen_pressed)
	if volume_bar != null:
		volume_bar.gui_input.connect(_on_volume_bar_gui_input)

func _on_fullscreen_pressed() -> void:
	var current_mode := DisplayServer.window_get_mode()
	var is_fullscreen := (
		current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or current_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)

	if is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if not (fullscreen_button is CheckButton or fullscreen_button is CheckBox) and fullscreen_button != null:
			fullscreen_button.text = "Fullscreen: OFF"
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		if not (fullscreen_button is CheckButton or fullscreen_button is CheckBox) and fullscreen_button != null:
			fullscreen_button.text = "Fullscreen: ON"

func _on_volume_bar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging_volume = event.pressed
		if _dragging_volume:
			_update_from_local_pos(event.position)
	elif event is InputEventMouseMotion and _dragging_volume:
		_update_from_local_pos(event.position)

func _update_from_local_pos(local_pos: Vector2) -> void:
	if volume_bar == null or volume_bar.size.x <= 0.0 or volume_bar.size.y <= 0.0:
		return

	var ratio: float
	if vertical_drag:
		ratio = 1.0 - clampf(local_pos.y / volume_bar.size.y, 0.0, 1.0)
	else:
		ratio = clampf(local_pos.x / volume_bar.size.x, 0.0, 1.0)

	var raw_pct := ratio * 100.0
	var snapped_pct := clampf(snappedf(raw_pct, step_percent), 0.0, 100.0)
	_set_volume_percent(snapped_pct)

func _set_volume_percent(pct: float) -> void:
	_current_percent = pct
	var ratio := pct / 100.0

	if volume_fill != null and volume_bar != null:
		if vertical_drag:
			var fill_h := volume_bar.size.y * ratio
			volume_fill.position = Vector2(0.0, volume_bar.size.y - fill_h)
			volume_fill.size = Vector2(volume_bar.size.x, fill_h)
		else:
			volume_fill.position = Vector2.ZERO
			volume_fill.size = Vector2(volume_bar.size.x * ratio, volume_bar.size.y)

	if percent_label != null:
		percent_label.text = "%d%%" % int(round(pct))

	if pct <= 0.001:
		AudioServer.set_bus_mute(_master_bus_idx, true)
	else:
		AudioServer.set_bus_mute(_master_bus_idx, false)
		AudioServer.set_bus_volume_db(_master_bus_idx, linear_to_db(ratio))
