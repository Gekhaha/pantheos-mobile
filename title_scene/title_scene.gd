extends Node2D

const START_LEVEL: String = "res://Levels/Area01/01.tscn"

@export var music: AudioStream
@export var button_focus_audio: AudioStream
@export var button_press_audio: AudioStream

@onready var button_new: Button = $CanvasLayer/Control/ButtonNew
@onready var button_continue: Button = $CanvasLayer/Control/ButtonContinue
@onready var audio_stream_player: AudioStreamPlayer = $AudioStreamPlayer
@onready var button_login: Button = $CanvasLayer/Control/ButtonLogin

var _login_http: HTTPRequest
var _login_session_id: String = ""


func _ready() -> void:
	get_tree().paused = true
	PlayerManager.player.visible = false
	
	PlayerHud.visible = false
	PauseMenu.process_mode = Node.PROCESS_MODE_DISABLED
	
	if SaveManager.get_save_file() == null:
		button_continue.disabled = true
		button_continue.visible = false
	
	setup_title_screen()
	
	LevelManager.level_load_started.connect(exit_title_screen)
	
	pass
	
func setup_title_screen() -> void:
	AudioManager.play_music(music)
	button_new.pressed.connect(start_game)
	button_continue.pressed.connect(load_game)
	button_login.pressed.connect(_on_login_pressed)
	button_new.grab_focus()
	
	button_new.focus_entered.connect(play_audio.bind(button_focus_audio))
	button_continue.focus_entered.connect(play_audio.bind(button_focus_audio))
	button_login.focus_entered.connect(play_audio.bind(button_focus_audio))
	pass
	
func start_game() -> void:
	play_audio(button_press_audio)
	LevelManager.load_new_level(START_LEVEL, "", Vector2.ZERO)
	pass
	
func load_game() -> void:
	play_audio(button_press_audio)
	SaveManager.load_game()
	pass	

func _on_login_pressed() -> void:
	play_audio(button_press_audio)
	# 1) create a login session row via REST RPC or table insert
	#    For simplicity here we generate a UUID client-side and poll a public view
	_login_session_id = str(Time.get_unix_time_from_system()) + "-" + str(randi())
	# Open website with session id in query
	var url: String = "https://gekhaha.github.io/login/login.html" + _login_session_id
	OS.shell_open(url)
	# Start polling API for confirmation
	if _login_http == null:
		_login_http = HTTPRequest.new()
		add_child(_login_http)
		_login_http.request_completed.connect(_on_login_poll_completed)
	_poll_login_status()

func _poll_login_status() -> void:
	if _login_session_id == "":
		return
	var cfg := get_node_or_null("/root/NetBootstrap")
	if cfg == null:
		return
	var base_url: String = cfg.config.supabase_url.rstrip("/")
	var headers: PackedStringArray = [
		"apikey: %s" % cfg.config.supabase_anon_key,
		"Authorization: Bearer %s" % cfg.config.supabase_anon_key,
		"Content-Type: application/json"
	]
	# Assumes a public view or table `login_sessions` with columns: sid (text), confirmed (bool)
	var url := "%s/rest/v1/login_sessions?sid=eq.%s&select=confirmed" % [base_url, _login_session_id]
	_login_http.request(url, headers, HTTPClient.METHOD_GET)

func _on_login_poll_completed(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if code != 200:
		# retry after a short delay
		call_deferred("_retry_poll")
		return
	var txt := body.get_string_from_utf8()
	var data: Variant = JSON.parse_string(txt)
	var confirmed := false
	if typeof(data) == TYPE_ARRAY and data.size() > 0:
		var row: Dictionary = data[0]
		confirmed = bool(row.get("confirmed", false))
	if confirmed:
		start_game()
	else:
		call_deferred("_retry_poll")

func _retry_poll() -> void:
	var t: SceneTreeTimer = get_tree().create_timer(1.5)
	t.timeout.connect(_poll_login_status)

func exit_title_screen() -> void:
	PlayerManager.player.visible = true
	PlayerHud.visible = true
	PauseMenu.process_mode = Node.PROCESS_MODE_ALWAYS
	self.queue_free()
	pass

func play_audio(_a: AudioStream) -> void:
	audio_stream_player.stream = _a
	audio_stream_player.play()
