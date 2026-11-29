extends Area2D

@export_group("Pickup Sprite Region")
@export var use_grid_region: bool = false
@export var pickup_index: int = 0
@export var columns: int = 3
@export var rows: int = 2

@export_group("Bobbing & Grey Ring")
@export var bob_amplitude: float = 5.0
@export var bob_speed: float = 4.0
@export var circle_radius: float = 8.0
@export var circle_fill_color: Color = Color(0.55, 0.55, 0.55, 0.25)
@export var circle_outline_color: Color = Color(0.75, 0.75, 0.75, 0.85)
@export var circle_outline_width: float = 1.2

@export_group("Pickup Behavior")
@export var one_time_use: bool = true
@export var respawn_time: float = 5.0

@onready var sprite: Sprite2D = $Sprite2D

var _visual: Node2D = null
var _can_collect: bool = true
var _base_visual_y: float = 0.0
var _time_elapsed: float = 0.0

func _ready() -> void:
	_visual = Node2D.new()
	_visual.name = "BobbingVisual"
	add_child(_visual)

	if sprite != null:
		_base_visual_y = sprite.position.y
		sprite.get_parent().remove_child(sprite)
		_visual.add_child(sprite)
		sprite.position = Vector2.ZERO
		if use_grid_region:
			_apply_pickup_region()

	_visual.draw.connect(_draw_visual_circle)
	body_entered.connect(_on_body_entered)
	_visual.queue_redraw()

func _process(delta: float) -> void:
	if not _can_collect or not visible:
		return
	_time_elapsed += delta
	if _visual != null:
		_visual.position.y = _base_visual_y + sin(_time_elapsed * bob_speed) * bob_amplitude

func _draw_visual_circle() -> void:
	if not _can_collect or _visual == null:
		return
	_visual.draw_circle(Vector2.ZERO, circle_radius, circle_fill_color)
	_visual.draw_arc(Vector2.ZERO, circle_radius, 0.0, TAU, 28, circle_outline_color, circle_outline_width, true)

func _apply_pickup_region() -> void:
	if sprite == null or sprite.texture == null:
		return
	var tex_size: Vector2 = sprite.texture.get_size()
	var cell_w: float = tex_size.x / float(max(columns, 1))
	var cell_h: float = tex_size.y / float(max(rows, 1))
	var idx: int = clampi(pickup_index, 0, max(columns * rows - 1, 0))
	var col: int = idx % max(columns, 1)
	var row: int = idx / max(columns, 1)

	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	sprite.region_rect = Rect2(col * cell_w, row * cell_h, cell_w, cell_h)

func _on_body_entered(body: Node2D) -> void:
	if not _can_collect:
		return
	if body.is_in_group("player") and body.has_method("refill_ammo"):
		body.refill_ammo()
		if one_time_use:
			queue_free()
		else:
			_can_collect = false
			visible = false
			if _visual != null:
				_visual.queue_redraw()
			set_deferred("monitoring", false)
			await get_tree().create_timer(respawn_time).timeout
			_can_collect = true
			visible = true
			if _visual != null:
				_visual.queue_redraw()
			set_deferred("monitoring", true)
