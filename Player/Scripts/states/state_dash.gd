class_name State_Dash
extends State

@export var move_speed: float = 200.0
@export var effect_delay: float = 0.1
@export var dash_audio: AudioStream
@export var dash_cooldown_seconds: float = 4.0   # ✅ 4-second cooldown after every dash

@onready var idle: State = $"../Idle"

var direction: Vector2 = Vector2.ZERO
var next_state: State = null
var effect_timer: float = 0.0
var dash_cooldown_until: float = 0.0             # ✅ absolute time until next dash allowed
var connected_anim: bool = false
var dash_active: bool = false

func can_dash() -> bool:
	var now: float = Time.get_ticks_msec() / 1000.0
	return now >= dash_cooldown_until

func _ready() -> void:
	pass

func Enter() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0

	# ✅ Hard 4-second cooldown check
	if now < dash_cooldown_until:
		# Still cooling down → do nothing, stay in idle
		next_state = idle
		dash_active = false
		direction = Vector2.ZERO
		player.velocity = Vector2.ZERO
		return

	# Start new cooldown window
	dash_cooldown_until = now + dash_cooldown_seconds

	# Start dash
	dash_active = true
	player.invulnerable = true
	player.UpdateAnimation("dash")

	if not player.animation_player.is_connected("animation_finished", _on_animation_finished):
		player.animation_player.animation_finished.connect(_on_animation_finished)
		connected_anim = true

	direction = player.direction
	if direction == Vector2.ZERO:
		direction = player.cardinal_direction

	# Normalize and lock-in direction at dash start to avoid later facing changes affecting motion
	direction = direction.normalized()

	if dash_audio:
		player.audio.stream = dash_audio
		player.audio.play()

	effect_timer = 0.0

func Exit() -> void:
	player.invulnerable = false
	dash_active = false
	# Ensure no residual motion remains after dash
	player.velocity = Vector2.ZERO
	direction = Vector2.ZERO

	if connected_anim:
		player.animation_player.animation_finished.disconnect(_on_animation_finished)
		connected_anim = false

	next_state = null
	# No extra cooldown logic needed—4-second cooldown is already set in Enter()

func Process(_delta: float) -> State:
	# Movement only happens if cooldown passed and dash actually started
	if dash_active:
		player.velocity = direction * move_speed
	else:
		player.velocity = Vector2.ZERO
	effect_timer -= _delta
	if effect_timer < 0.0:
		effect_timer = effect_delay
		spawn_effect()
	return next_state

func Physics(_delta: float) -> State:
	return null

func HandleInput(_event: InputEvent) -> State:
	return null

func _on_animation_finished(_anim_name: String) -> void:
	next_state = idle

func spawn_effect() -> void:
	var effect: Node2D = Node2D.new()
	player.get_parent().add_child(effect)
	effect.global_position = player.global_position - Vector2(0, 0.1)
	effect.modulate = Color(1.5, 0.2, 1.25, 0.75)

	var sprite_copy: Sprite2D = player.sprite.duplicate()
	effect.add_child(sprite_copy)

	var tween: Tween = create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(effect, "modulate", Color(1, 1, 1, 0.2), 0.2)
	tween.chain().tween_callback(effect.queue_free)
