extends Control
class_name MobileControlsUI

@export var is_enabled_on_desktop: bool = false
@export var auto_interact_visibility: bool = true

@onready var movement_buttons: Control = %MovementButtons
@onready var button_up: Button = %ButtonUp
@onready var button_left: Button = %ButtonLeft
@onready var button_right: Button = %ButtonRight
@onready var button_down: Button = %ButtonDown
@onready var attack_btn: Button = %AttackBtn
@onready var dash_btn: Button = %DashBtn
@onready var interact_btn: Button = %InteractBtn
@onready var ability_btn: Button = %AbilityBtn
@onready var pause_btn: Button = %PauseBtn

# Button action mapping for reference
var _button_actions: Dictionary = {}  # button_reference -> action_name
@onready var player_manager: Node = get_node_or_null("/root/PlayerManager")
@onready var pause_menu: Node = get_node_or_null("/root/PauseMenu")
@onready var dialog_system: Node = get_node_or_null("/root/DialogSystem")

func _ready() -> void:
	# Hide on desktop unless explicitly allowed
	var is_touch := DisplayServer.is_touchscreen_available()
	visible = is_touch or is_enabled_on_desktop
	# Ensure we still update visibility while the game is paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	# React instantly to pause menu events if available
	if is_instance_valid(pause_menu):
		if pause_menu.has_signal("shown"):
			pause_menu.shown.connect(func(): visible = false)
		if pause_menu.has_signal("hidden"):
			pause_menu.hidden.connect(func(): visible = (DisplayServer.is_touchscreen_available() or is_enabled_on_desktop) and not bool(dialog_system.get("is_active")) )

	# Set up button-to-action mapping
	_setup_button_mapping()
	
	# Disable default button behavior to handle multi-touch manually
	_disable_button_input()
	
	# Hook dash cooldown
	if is_instance_valid(dash_btn):
		dash_btn.pressed.connect(_on_dash_pressed)

var _interact_override_enabled: bool = false
var _interact_visible_override: bool = false
var _action_state := {
	"left": false,
	"right": false,
	"up": false,
	"down": false,
	"attack": false,
	"dash": false,
	"interact": false,
	"ability": false,
	"pause": false,
}

# Dash cooldown tracking (UI-only; authoritative gating is in dash state)
var _dash_cooldown_end_time: float = 0.0
var _dash_cooldown_seconds_default: float = 4.0

func _emit_action(action: String, pressed: bool, strength: float = 1.0) -> void:
	if _action_state.has(action) and _action_state[action] == pressed:
		return
	_action_state[action] = pressed
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	ev.strength = strength if pressed else 0.0
	Input.parse_input_event(ev)
	
	#


func _process(_delta: float) -> void:
	# Base visibility: show on touch devices (or when enabled on desktop),
	# but hide when pause menu or dialog is active.
	var base_visible: bool = (DisplayServer.is_touchscreen_available() or is_enabled_on_desktop)
	if is_instance_valid(pause_menu):
		var pm_paused: bool = bool(pause_menu.get("is_paused"))
		base_visible = base_visible and (not pm_paused)
	if is_instance_valid(dialog_system):
		var dlg_active: bool = bool(dialog_system.get("is_active"))
		base_visible = base_visible and (not dlg_active)
		# Also hide immediately when dialog shows/hides
		if dialog_system.has_signal("finished"):
			dialog_system.finished.connect(func(): visible = (DisplayServer.is_touchscreen_available() or is_enabled_on_desktop) and not bool(pause_menu.get("is_paused")) )
	visible = base_visible
	if not visible:
		return

	# Update dash cooldown UI if active
	_update_dash_cooldown_ui()
	var should_show := true
	if _interact_override_enabled:
		should_show = _interact_visible_override
	elif auto_interact_visibility:
		# Auto-show the Interact button only when something is listening for interactions.
		if is_instance_valid(player_manager):
			var connections: Array = player_manager.get_signal_connection_list("interact_pressed")
			should_show = connections.size() > 0
	if is_instance_valid(interact_btn):
		interact_btn.visible = should_show

# Public API to control interact button visibility from gameplay code
func set_interact_available(available: bool) -> void:
	_interact_override_enabled = true
	_interact_visible_override = available
	if is_instance_valid(interact_btn):
		interact_btn.visible = available

func clear_interact_override() -> void:
	_interact_override_enabled = false

func _setup_button_mapping() -> void:
	# Map each button to its action based on the button name (intended function)
	# The rotations are just visual - the buttons should work as their names suggest
	_button_actions[button_up] = "up"      # ButtonUp should move up
	_button_actions[button_left] = "left"  # ButtonLeft should move left
	_button_actions[button_right] = "right" # ButtonRight should move right
	_button_actions[button_down] = "down"  # ButtonDown should move down
	_button_actions[attack_btn] = "attack"
	_button_actions[dash_btn] = "dash"
	_button_actions[interact_btn] = "interact"
	_button_actions[ability_btn] = "ability"
	_button_actions[pause_btn] = "pause"
	
	# Connect buttons to their actions for direct button press handling
	_connect_button_actions()

func _connect_button_actions() -> void:
	# Connect each button to emit its corresponding action
	var button_actions = [
		[button_up, "up"],
		[button_left, "left"],
		[button_right, "right"],
		[button_down, "down"],
		[attack_btn, "attack"],
		[dash_btn, "dash"],
		[interact_btn, "interact"],
		[ability_btn, "ability"],
		[pause_btn, "pause"]
	]
	
	for button_action in button_actions:
		var btn = button_action[0]
		var action = button_action[1]
		if is_instance_valid(btn):
			# Connect button press and release to emit actions
			btn.button_down.connect(func(): _emit_action(action, true))
			btn.button_up.connect(func(): _emit_action(action, false))
			#

func _disable_button_input() -> void:
	# Don't disable button input - we want the buttons to work!
	# Just set mouse filter to allow input
	var buttons = [button_up, button_left, button_right, button_down, attack_btn, dash_btn, interact_btn, ability_btn, pause_btn]
	for btn in buttons:
		if is_instance_valid(btn):
			# Use MOUSE_FILTER_PASS to allow mouse input
			btn.mouse_filter = Control.MOUSE_FILTER_PASS

# Buttons now work directly through their signals - no need for complex input handling




func _press_action_once(action: String) -> void:
	_emit_action(action, true)
	await get_tree().process_frame
	_emit_action(action, false)


func _on_dash_pressed() -> void:
	# If we are still cooling down, swallow the press by immediately releasing the action
	var now: float = Time.get_ticks_msec() / 1000.0
	if now < _dash_cooldown_end_time:
		# ensure no press is emitted beyond the button_down already bound
		_emit_action("dash", false)
		return
	# Start UI cooldown timer; actual dash authority is handled by player state
	var cd: float = _dash_cooldown_seconds_default
	# Try to read from Player Dash node if available to match exported cooldown
	var player: Node = get_tree().get_first_node_in_group("player")
	if player and player.has_node("StateMachine/Dash"):
		var dash_node: Node = player.get_node("StateMachine/Dash")
		if dash_node and dash_node.has_variable("dash_cooldown_seconds"):
			cd = float(dash_node.dash_cooldown_seconds)
	_dash_cooldown_end_time = now + cd
	_update_dash_button_enabled(false)


func _update_dash_cooldown_ui() -> void:
	if not is_instance_valid(dash_btn):
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	if now >= _dash_cooldown_end_time:
		_update_dash_button_enabled(true)
		return
	# Show remaining seconds on the button text
	var remaining: float = max(0.0, _dash_cooldown_end_time - now)
	dash_btn.text = str("Dash ", ceili(remaining))
	dash_btn.disabled = true


func _update_dash_button_enabled(enabled: bool) -> void:
	if not is_instance_valid(dash_btn):
		return
	if enabled:
		dash_btn.disabled = false
		dash_btn.text = "Dash"
	else:
		dash_btn.disabled = true
