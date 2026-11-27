extends BaseButton

@export var pause_menu: CanvasLayer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if pause_menu == null:
		pause_menu = _find_parent_canvas_layer()
	pressed.connect(_on_pressed)

func _on_pressed() -> void:
	get_tree().paused = false
	if pause_menu != null:
		pause_menu.visible = false

func _find_parent_canvas_layer() -> CanvasLayer:
	var current: Node = get_parent()
	while current != null:
		if current is CanvasLayer:
			return current
		current = current.get_parent()
	return null
