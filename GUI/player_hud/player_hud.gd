extends CanvasLayer

@export var button_focus_audio: AudioStream = preload("res://title_scene/audio/menu_focus.wav")
@export var button_select_audio: AudioStream = preload("res://title_scene/audio/menu_select.wav")

var hearts: Array[HeartGUI] = []

@onready var game_over: Control = $Control/GameOver
@onready var continue_button: Button = $Control/GameOver/VBoxContainer/ContinueButton
@onready var title_button: Button = $Control/GameOver/VBoxContainer/TitleButton
@onready var animation_player: AnimationPlayer = $Control/GameOver/AnimationPlayer
@onready var audio: AudioStreamPlayer = $AudioStreamPlayer

@onready var abilities: Control = $Control/Abilities
@onready var ability_items: HBoxContainer = $Control/Abilities/HBoxContainer
@onready var arrow_count_label: Label = %ArrowCountLabel
@onready var bomb_count_label: Label = %BombCountLabel

@onready var boss_ui: Control = $Control/BossUI
@onready var boss_hp_bar: TextureProgressBar = $Control/BossUI/TextureProgressBar
@onready var boss_label: Label = $Control/BossUI/Label

@onready var notification_ui: NotificationUI = $Control/Notification


func _ready():
	for child in $Control/HFlowContainer.get_children():
		if child is HeartGUI:
			hearts.append(child)
			child.visible = false
	
	hide_game_over_screen()
	continue_button.focus_entered.connect(play_audio.bind(button_focus_audio))
	continue_button.pressed.connect(load_game)
	title_button.focus_entered.connect(play_audio.bind(button_focus_audio))
	title_button.pressed.connect(title_screen)
	LevelManager.level_load_started.connect(hide_game_over_screen)
	
	hide_boss_health()
	# Clean up any animation keys that are beyond clip length to avoid warnings
	_cleanup_animation_keys(animation_player)
	
	update_ability_ui(0)
	# Enable click/tap select on ability icons
	abilities.visible = true
	abilities.mouse_filter = Control.MOUSE_FILTER_STOP
	for i in ability_items.get_child_count():
		var n := ability_items.get_child(i)
		n.mouse_filter = Control.MOUSE_FILTER_STOP
		n.gui_input.connect(_on_ability_icon_input.bind(i))
	# Try to position abilities UI near the MobileControls Ability button (bottom-right)
	_attach_abilities_to_ability_button()
	PauseMenu.shown.connect(_on_show_pause)
	PauseMenu.hidden.connect(_on_hide_pause)
	pass

func _cleanup_animation_keys(ap: AnimationPlayer) -> void:
	if ap == null:
		return
	for anim_name in ap.get_animation_list():
		var a: Animation = ap.get_animation(anim_name)
		if a == null:
			continue
		var length := a.length
		for t in a.get_track_count():
			for i in range(a.track_get_key_count(t)):
				var kt := a.track_get_key_time(t, i)
				if kt > length:
					a.track_set_key_time(t, i, length)
	
func update_hp(_hp: int, _max_hp: int) -> void:
	update_max_hp(_max_hp)
	for i in _max_hp:
		update_heart(i, _hp)
		pass
	pass

func update_heart(_index: int, _hp: int) -> void:
	var _value: int = clampi(_hp - _index * 2, 0, 2)
	hearts[_index].value = _value
	pass
	
func update_max_hp(_max_hp: int) -> void:
	var _heart_count: int = roundi(_max_hp * 0.5)
	for i in hearts.size():
		if i < _heart_count:
			hearts[i].visible = true
		else: 
			hearts[i].visible = false
	pass
	
func show_game_over_screen() -> void:
	game_over.visible = true
	game_over.mouse_filter = Control.MOUSE_FILTER_STOP
	
	var can_continue: bool = SaveManager.get_save_file() != null
	continue_button.visible = can_continue
	
	animation_player.play("show_game_over")
	await animation_player.animation_finished
	
	if can_continue == true:
		continue_button.grab_focus()
	else:
		title_button.grab_focus()
	
func hide_game_over_screen() -> void:
	game_over.visible = false
	game_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_over.modulate = Color(1,1,1,0)
	
func load_game() -> void:
	play_audio(button_select_audio)
	await fade_to_black()
	SaveManager.load_game()
	
func title_screen() -> void:
	play_audio(button_select_audio)
	await fade_to_black()
	LevelManager.load_new_level("res://title_scene/title_scene.tscn", "", Vector2.ZERO)
	
func fade_to_black() -> bool:
	animation_player.play("fade_to_black")
	await animation_player.animation_finished
	PlayerManager.player.revive_player()
	return true
	
func play_audio(_a: AudioStream) -> void:
	audio.stream = _a
	audio.play()

func show_boss_health(boss_name: String) -> void:
	boss_ui.visible = true
	boss_label.text = boss_name
	update_boss_health(1, 1)
	pass

func hide_boss_health() -> void:
	boss_ui.visible = false
	pass

func update_boss_health(hp: int, max_hp: int) -> void:
	boss_hp_bar.value = clampf(float(hp) / float(max_hp) * 100, 0, 100)
	pass

func queue_notificaiton(_title: String, _message: String) -> void:
	notification_ui.add_notification_to_queue(_title, _message)
	pass

func update_ability_items(items: Array[String]) -> void:
	var ability_item_nodes: Array[Node] = ability_items.get_children()
	for i in ability_item_nodes.size():
		if items[i] == "":
			ability_item_nodes[i].visible = false
		else:
			ability_item_nodes[i].visible = true
	pass

func update_ability_ui(ability_index: int) -> void:
	var _items: Array[Node] = ability_items.get_children()
	for a in _items:
		a.self_modulate = Color(1,1,1,0)
		a.modulate = Color(0.6,0.6,0.6,0.8)
	
	_items[ability_index].self_modulate = Color(1,1,1,1)
	_items[ability_index].modulate = Color(1,1,1,1)
	play_audio(button_focus_audio)
	pass

func _on_ability_icon_input(event: InputEvent, index: int) -> void:
	# Tap/click an ability icon to select it
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		if PlayerManager.player and is_instance_valid(PlayerManager.player) and PlayerManager.player.player_abilities:
			PlayerManager.player.player_abilities.set_selected_ability(index)
		return

func _attach_abilities_to_ability_button() -> void:
	# Best-effort follow of the MobileControls AbilityBtn position
	var ability_btn: Node = get_node_or_null("/root/PlayerHud/Control/MobileControls/Buttons/AbilityBtn")
	if ability_btn == null:
		ability_btn = get_node_or_null("/root/PlayerHud/MobileControls/Buttons/AbilityBtn")
	if ability_btn == null:
		ability_btn = _find_node_recursive(get_tree().root, "AbilityBtn")
	if ability_btn and ability_btn is Control:
		var btn_rect := (ability_btn as Control).get_global_rect()
		# Place the abilities bar just above the button
		abilities.global_position = btn_rect.position + Vector2(-8.0, -48.0)
		abilities.top_level = true
		return
	# Fallback: dock to bottom-right corner
	abilities.top_level = false
	abilities.anchor_left = 1.0
	abilities.anchor_top = 1.0
	abilities.anchor_right = 1.0
	abilities.anchor_bottom = 1.0
	abilities.offset_left = -220.0
	abilities.offset_top = -110.0
	abilities.offset_right = -20.0
	abilities.offset_bottom = -70.0

func _find_node_recursive(n: Node, target_name: String) -> Node:
	if n.name == target_name:
		return n
	for c in n.get_children():
		var found := _find_node_recursive(c, target_name)
		if found != null:
			return found
	return null

func update_arrow_count(count: int) -> void:
	arrow_count_label.text = str(count)
	pass
	
func update_bomb_count(count: int) -> void:
	bomb_count_label.text = str(count)
	pass

func _on_show_pause() -> void:
	abilities.visible = false
	pass
	
func _on_hide_pause() -> void:
	abilities.visible = true
	pass
