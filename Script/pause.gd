extends CanvasLayer

@export var dim_color: Color = Color(0.0, 0.0, 0.0, 0.55)
@export var fade_duration: float = 0.15

@onready var dimmer: ColorRect = get_node_or_null("ColorRect")

var _fade_tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if dimmer != null:
		dimmer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dimmer.color = Color(dim_color.r, dim_color.g, dim_color.b, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()

func toggle_pause() -> void:
	var should_pause: bool = not get_tree().paused
	get_tree().paused = should_pause

	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	if should_pause:
		visible = true
		if dimmer != null:
			dimmer.color = Color(dim_color.r, dim_color.g, dim_color.b, 0.0)
			_fade_tween = create_tween()
			_fade_tween.tween_property(dimmer, "color", dim_color, fade_duration)
	else:
		visible = false
		if dimmer != null:
			dimmer.color = Color(dim_color.r, dim_color.g, dim_color.b, 0.0)
