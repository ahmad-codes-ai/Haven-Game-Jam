extends CharacterBody2D

@export_group("Health & Movement")
@export var max_health: int = 3
@export var invincibility_time: float = 1.0
@export var spike_flash_color: Color = Color(0.45, 0.45, 0.45, 1.0)
@export var speed: float = 300.0
@export var jump_velocity: float = -400.0
@export var jump_cut_multiplier: float = 0.5
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
@export var apex_gravity_scale: float = 0.55
@export var apex_velocity_threshold: float = 90.0
@export var air_accel_multiplier: float = 0.85
@export var air_decel_multiplier: float = 0.75
@export var air_turn_multiplier: float = 1.15
@export_file("*.tscn") var death_menu_path: String

@export_group("Spawn Indicator")
@export var spawn_indicator_duration: float = 3.0
@export var spawn_glow_color: Color = Color(1.0, 0.84, 0.15, 1.0)
@export var spawn_arrow_bob_height: float = 6.0
@export var spawn_arrow_bob_speed: float = 8.0

@export_group("Weapon & Magazine")
@export var bullet_scene: PackedScene
@export var max_bullets: int = 10
@export var ammo_pickup_threshold: int = 10
@export var reload_time: float = 1.2
@export var auto_reload: bool = true
@export var shoot_delay: float = 0.2
@export var muzzle_forward_offset: float = 12.0

@export_group("Pause Menu")
@export var pause_menu_scene: PackedScene

@onready var sprite: AnimatedSprite2D = $Sprite2D
@onready var muzzle: Marker2D = $GunMuzzle
@onready var ammo_label: Label = $HUD/AmmoLabel
@onready var score_label: Label = $HUD/ScoreLabel
@onready var health_label: Label = $HUD/HealthLabel
@onready var shoot_sound: AudioStreamPlayer = get_node_or_null("ShootSound")
@onready var spawn_arrow: Node2D = get_node_or_null("SpawnArrow")

var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var health: int
var current_bullets: int
var shots_fired_since_pickup: int = 0
var needs_ammo_pickup: bool = false
var is_reloading: bool = false
var is_firing_delay: bool = false
var is_dead: bool = false
var is_playing_action: bool = false
var invincible_timer: float = 0.0
var spawn_indicator_timer: float = 0.0
var spawn_arrow_base_y: float = 0.0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var facing_direction: int = 1
var muzzle_offset_x: float
var base_muzzle_y: float
var pause_menu_instance: Node = null
var reload_token: int = 0

func _ready() -> void:
	add_to_group("player")
	health = max_health
	current_bullets = max_bullets
	shots_fired_since_pickup = 0
	needs_ammo_pickup = false
	muzzle_offset_x = absf(muzzle.position.x)
	base_muzzle_y = muzzle.position.y
	update_health_ui()
	update_ammo_ui()

	if spawn_arrow != null:
		spawn_arrow_base_y = spawn_arrow.position.y
		spawn_arrow.visible = false

	start_spawn_indicator()

	if pause_menu_scene != null:
		pause_menu_instance = pause_menu_scene.instantiate()
		get_tree().current_scene.call_deferred("add_child", pause_menu_instance)

	ScoreManager.score_changed.connect(_on_score_changed)
	_on_score_changed(ScoreManager.score)

	if sprite.sprite_frames != null:
		for anim_name in ["shoot", "damage", "death"]:
			if sprite.sprite_frames.has_animation(anim_name):
				sprite.sprite_frames.set_animation_loop(anim_name, false)

	sprite.animation_finished.connect(_on_animation_finished)
	sprite.play("idle")

func start_spawn_indicator(duration: float = -1.0) -> void:
	var length: float = spawn_indicator_duration if duration < 0.0 else duration
	spawn_indicator_timer = length
	if spawn_arrow != null and length > 0.0:
		spawn_arrow.visible = true

func _update_spawn_visuals(delta: float) -> void:
	if spawn_indicator_timer > 0.0:
		spawn_indicator_timer = maxf(spawn_indicator_timer - delta, 0.0)
		if spawn_arrow != null:
			spawn_arrow.visible = true
			var elapsed: float = spawn_indicator_duration - spawn_indicator_timer
			spawn_arrow.position.y = spawn_arrow_base_y - absf(sin(elapsed * spawn_arrow_bob_speed)) * spawn_arrow_bob_height
		if spawn_indicator_timer <= 0.0 and spawn_arrow != null:
			spawn_arrow.visible = false
			spawn_arrow.position.y = spawn_arrow_base_y

	# Damage / invincibility flash takes priority while active
	if invincible_timer > 0.0:
		invincible_timer -= delta
		var is_dim: bool = fmod(invincible_timer, 0.2) > 0.1
		var base_col: Color = spike_flash_color if is_dim else Color.WHITE
		base_col.a = 0.6 if is_dim else 1.0
		sprite.modulate = base_col
		if invincible_timer <= 0.0:
			sprite.modulate = spawn_glow_color if spawn_indicator_timer > 0.0 else Color.WHITE
	elif spawn_indicator_timer > 0.0:
		# Gentle gold pulse
		var pulse: float = 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.012)
		sprite.modulate = Color.WHITE.lerp(spawn_glow_color, pulse)
	else:
		sprite.modulate = Color.WHITE

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return

	# Dead: let the body fall to the ground instead of freezing in mid-air
	if is_dead:
		spawn_indicator_timer = 0.0
		if spawn_arrow != null:
			spawn_arrow.visible = false
		if not is_on_floor():
			velocity.y += gravity * delta
		velocity.x = 0.0
		move_and_slide()
		return

	_update_spawn_visuals(delta)

	var was_on_floor: bool = is_on_floor()

	# Coyote time: track how long since leaving ground
	if was_on_floor:
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(coyote_timer - delta, 0.0)

	# Jump buffer: remember jump press slightly before touching ground / coyote window
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - delta, 0.0)

	# Execute buffered jump if grounded or within coyote window
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		velocity.y = jump_velocity
		coyote_timer = 0.0
		jump_buffer_timer = 0.0

	# Variable jump height: cut upward velocity early when releasing jump
	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier

	# Gravity with apex hang time near the top of the jump arc
	if not is_on_floor():
		var current_gravity: float = gravity
		if absf(velocity.y) <= apex_velocity_threshold:
			current_gravity *= apex_gravity_scale
		velocity.y += current_gravity * delta

	var direction: float = Input.get_axis("left", "right")

	# Responsive ground & air movement
	if direction != 0.0:
		var target_vx: float = direction * speed
		if is_on_floor():
			velocity.x = target_vx
		else:
			var is_reversing: bool = signf(velocity.x) != 0.0 and signf(velocity.x) != signf(direction)
			var mult: float = air_turn_multiplier if is_reversing else air_accel_multiplier
			velocity.x = move_toward(velocity.x, target_vx, speed * mult * delta * 12.0)

		# While a shot is being fired, keep facing the aim side so the
		# sprite doesn't flip back and forth between aim and run direction
		if not is_firing_delay:
			facing_direction = int(signf(direction))
			sprite.flip_h = (facing_direction < 0)
			muzzle.position.x = muzzle_offset_x * facing_direction
	else:
		if is_on_floor():
			velocity.x = move_toward(velocity.x, 0.0, speed)
		else:
			velocity.x = move_toward(velocity.x, 0.0, speed * air_decel_multiplier * delta * 10.0)

	if InputMap.has_action("reload") and Input.is_action_just_pressed("reload"):
		if not needs_ammo_pickup and not is_reloading and not is_firing_delay and current_bullets < max_bullets:
			start_reload()

	if Input.is_action_just_pressed("shoot"):
		shoot()

	move_and_slide()
	update_movement_animation(direction)

func _update_muzzle_for_aim(aim_dir: Vector2) -> void:
	var aim_side: float = signf(aim_dir.x)
	if aim_side != 0.0:
		facing_direction = int(aim_side)
		sprite.flip_h = (facing_direction < 0)
		muzzle.position.x = muzzle_offset_x * facing_direction
	muzzle.position.y = base_muzzle_y

func update_movement_animation(direction: float) -> void:
	if is_dead or is_playing_action:
		return

	if direction != 0.0:
		if sprite.animation != "run":
			sprite.play("run")
	else:
		if sprite.animation != "idle":
			sprite.play("idle")

func _on_animation_finished() -> void:
	if sprite.animation == "death":
		go_to_death_menu()
	elif sprite.animation in ["shoot", "damage"]:
		is_playing_action = false

func take_damage(amount: int = 1) -> void:
	if invincible_timer > 0.0 or is_dead:
		return

	health = maxi(health - amount, 0)
	invincible_timer = invincibility_time
	update_health_ui()

	if health <= 0:
		is_dead = true
		is_playing_action = true
		is_reloading = false
		reload_token += 1 # cancel any reload in progress
		velocity.x = 0.0
		sprite.modulate = Color.WHITE
		if sprite.sprite_frames != null and sprite.sprite_frames.has_animation("death"):
			sprite.play("death")
		else:
			go_to_death_menu()
	else:
		is_playing_action = true
		sprite.play("damage")

func flash_grey(duration: float = 0.25) -> void:
	if is_dead:
		return
	invincible_timer = maxf(invincible_timer, duration)

func refill_ammo() -> void:
	reload_token += 1 # cancel any reload in progress so it can't finish late
	shots_fired_since_pickup = 0
	needs_ammo_pickup = false
	is_reloading = false
	current_bullets = max_bullets
	update_ammo_ui()

func go_to_death_menu() -> void:
	if death_menu_path.is_empty():
		push_warning("Player has no death_menu_path assigned! Reloading current scene instead.")
		ScoreManager.reset_score()
		get_tree().call_deferred("reload_current_scene")
		return
	get_tree().call_deferred("change_scene_to_file", death_menu_path)

func shoot() -> void:
	if get_tree().paused or bullet_scene == null or is_reloading or is_firing_delay or is_dead:
		return

	if needs_ammo_pickup:
		update_ammo_ui()
		return

	if current_bullets <= 0:
		if shots_fired_since_pickup >= ammo_pickup_threshold:
			needs_ammo_pickup = true
			update_ammo_ui()
		elif auto_reload:
			start_reload()
		return

	is_firing_delay = true

	var mouse_pos: Vector2 = get_global_mouse_position()
	var aim_vec: Vector2 = mouse_pos - muzzle.global_position
	var aim_direction: Vector2 = aim_vec.normalized() if aim_vec.length_squared() > 0.0001 else Vector2(float(facing_direction), 0.0)
	_update_muzzle_for_aim(aim_direction)

	is_playing_action = true
	sprite.frame = 0
	sprite.play("shoot")

	# Kept on purpose: the delay syncs the bullet with the shoot animation.
	# process_always = false so it pauses with the game.
	if shoot_delay > 0.0:
		await get_tree().create_timer(shoot_delay, false).timeout

	if is_dead:
		is_firing_delay = false
		return

	current_bullets -= 1
	shots_fired_since_pickup += 1
	update_ammo_ui()

	if shoot_sound != null:
		shoot_sound.play()

	mouse_pos = get_global_mouse_position()
	aim_vec = mouse_pos - muzzle.global_position
	if aim_vec.length_squared() > 0.0001:
		aim_direction = aim_vec.normalized()
	_update_muzzle_for_aim(aim_direction)

	var bullet := bullet_scene.instantiate() as Bullet
	get_tree().current_scene.add_child(bullet)
	bullet.global_position = muzzle.global_position + aim_direction * muzzle_forward_offset
	bullet.direction = aim_direction
	bullet.shooter = self

	is_firing_delay = false

	if current_bullets <= 0:
		if shots_fired_since_pickup >= ammo_pickup_threshold:
			needs_ammo_pickup = true
			update_ammo_ui()
		elif auto_reload:
			start_reload()

func start_reload() -> void:
	if is_reloading or needs_ammo_pickup or is_dead:
		return
	is_reloading = true
	update_ammo_ui()
	var token: int = reload_token
	await get_tree().create_timer(reload_time, false).timeout
	# Reload was cancelled (ammo pickup or death happened meanwhile)
	if token != reload_token or is_dead:
		return
	if needs_ammo_pickup:
		is_reloading = false
		update_ammo_ui()
		return
	current_bullets = max_bullets
	is_reloading = false
	update_ammo_ui()

func update_health_ui() -> void:
	if health_label != null:
		health_label.text = "Health: %d" % health

func update_ammo_ui() -> void:
	if ammo_label == null:
		return
	if needs_ammo_pickup:
		ammo_label.text = "Ammo: 0 / %d (Pick up ammo!)" % max_bullets
	elif is_reloading:
		ammo_label.text = "Reloading..."
	else:
		ammo_label.text = "Ammo: %d / %d" % [current_bullets, max_bullets]

func _on_score_changed(new_score: int) -> void:
	if score_label != null:
		score_label.text = "Score: %d" % new_score
