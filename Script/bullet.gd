class_name Bullet
extends Area2D

@export var damage: int = 1
@export var speed: float = 700.0
@export var bounce_enabled: bool = true
@export var bounce_speed: float = 450.0
@export var max_bounces: int = 1
@export var lifetime: float = 15.0

@onready var sprite: Sprite2D = $Sprite2D

var direction: Vector2 = Vector2.RIGHT:
	set(value):
		direction = value.normalized() if value != Vector2.ZERO else Vector2.RIGHT
		_update_visual_orientation()

var is_enemy_bullet: bool = false
var bounce_count: int = 0
var has_bounced: bool = false
var shooter: Node2D = null
var _last_hit_body: Node2D = null

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_visual_orientation()
	# process_always = false so the lifetime doesn't tick while the game is paused
	get_tree().create_timer(lifetime, false).timeout.connect(queue_free)

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

func _update_visual_orientation() -> void:
	if sprite == null:
		sprite = get_node_or_null("Sprite2D")
	if sprite == null:
		return

	if absf(direction.y) < 0.05:
		rotation = 0.0
		sprite.flip_h = direction.x < 0.0
		sprite.flip_v = false
	else:
		rotation = direction.angle()
		sprite.flip_h = false
		sprite.flip_v = direction.x < 0.0

func _on_body_entered(body: Node2D) -> void:
	if body == null:
		return

	# Never self-damage on initial shot
	if body == shooter and not has_bounced:
		return

	# Prevent immediate double-hits on the exact same body right after bouncing
	if body == _last_hit_body and has_bounced:
		return

	if body.is_in_group("enemy"):
		if not is_enemy_bullet:
			if body.has_method("take_damage"):
				body.take_damage(damage)
			else:
				body.queue_free()
		_last_hit_body = body
		_try_bounce(body)
	elif body is CharacterBody2D:
		# Only hurt the player if this is an enemy shot or a bounced ricochet
		if is_enemy_bullet or has_bounced:
			if body.has_method("take_damage"):
				body.take_damage(damage)
		queue_free()
	else:
		_last_hit_body = body
		_try_bounce(body)

func _try_bounce(body: Node2D) -> void:
	if not bounce_enabled or bounce_count >= max_bounces:
		queue_free()
		return

	bounce_count += 1
	has_bounced = true
	is_enemy_bullet = true
	speed = bounce_speed

	var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(
		global_position - direction * 24.0,
		global_position + direction * 24.0
	)
	query.collision_mask = collision_mask
	# exclude expects RIDs, not nodes
	var excluded: Array[RID] = [get_rid()]
	if is_instance_valid(shooter) and shooter is CollisionObject2D:
		excluded.append((shooter as CollisionObject2D).get_rid())
	query.exclude = excluded

	var hit: Dictionary = space_state.intersect_ray(query)
	var next_dir: Vector2 = direction

	if hit.has("normal") and (hit["normal"] as Vector2) != Vector2.ZERO:
		next_dir = direction.bounce((hit["normal"] as Vector2).normalized()).normalized()
	elif is_instance_valid(body):
		var fallback_normal: Vector2 = (global_position - body.global_position).normalized()
		if fallback_normal != Vector2.ZERO:
			next_dir = direction.bounce(fallback_normal).normalized()
		else:
			next_dir = -direction
	else:
		next_dir = -direction

	direction = next_dir
	global_position += direction * 16.0
