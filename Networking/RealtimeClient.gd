extends Node
class_name RealtimeClient

signal connected
signal disconnected
signal channel_joined(topic: String)
signal change_event(topic: String, payload: Dictionary)

var _ws: WebSocketPeer = WebSocketPeer.new()
var _connected: bool = false
var _heartbeat_timer: Timer
var _ref_counter: int = 1
var _apikey: String = ""
var _url: String = ""

func connect_supabase(config: SupabaseConfig) -> void:
	_apikey = config.supabase_anon_key
	var base: String = config.supabase_url.rstrip("/")
	# Convert HTTP(S) to WS(S) scheme for realtime websocket
	if base.begins_with("https://"):
		base = base.replace("https://", "wss://")
	elif base.begins_with("http://"):
		base = base.replace("http://", "ws://")
	_url = "%s/realtime/v1/websocket?apikey=%s&vsn=1.0.0" % [base, _apikey]
	var err: int = _ws.connect_to_url(_url)
	if err != OK:
		push_error("WebSocket connect failed: %s" % err)
		return
	set_process(true)

func _process(_delta: float) -> void:
	if _ws.get_ready_state() in [WebSocketPeer.STATE_CONNECTING, WebSocketPeer.STATE_OPEN]:
		_ws.poll()
		if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			if not _connected:
				_on_ws_open()
			_drain_messages()
	elif _connected and _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_on_ws_closed(true)

func _on_ws_open() -> void:
	_connected = true
	emit_signal("connected")
	_ensure_heartbeat()

func _on_ws_closed(_was_clean_close: bool) -> void:
	_connected = false
	emit_signal("disconnected")
	if is_instance_valid(_heartbeat_timer):
		_heartbeat_timer.queue_free()
	set_process(false)

func _ensure_heartbeat() -> void:
	if not is_instance_valid(_heartbeat_timer):
		_heartbeat_timer = Timer.new()
		_heartbeat_timer.wait_time = 25.0
		_heartbeat_timer.autostart = true
		_heartbeat_timer.timeout.connect(_send_heartbeat)
		add_child(_heartbeat_timer)

func _send_heartbeat() -> void:
	if not _connected:
		return
	var msg: Dictionary = {
		"topic": "phoenix",
		"event": "heartbeat",
		"payload": {},
		"ref": str(_ref())
	}
	_ws.send_text(JSON.stringify(msg))

func subscribe_table(schema: String, table: String, events: Array = ["INSERT", "UPDATE", "DELETE"]) -> void:
	if not _connected:
		return
	var topic: String = "realtime:public:%s" % table if schema == "public" else "realtime:%s:%s" % [schema, table]
	var join: Dictionary = {
		"topic": topic,
		"event": "phx_join",
		"payload": {},
		"ref": str(_ref())
	}
	_ws.send_text(JSON.stringify(join))
	var payload: Dictionary = {
		"events": events,
		"schema": schema,
		"table": table
	}
	var sub: Dictionary = {
		"topic": topic,
		"event": "postgres_changes",
		"payload": payload,
		"ref": str(_ref())
	}
	_ws.send_text(JSON.stringify(sub))

func _drain_messages() -> void:
	while _ws.get_available_packet_count() > 0:
		var txt: String = _ws.get_packet().get_string_from_utf8()
		var msg: Variant = JSON.parse_string(txt)
		if typeof(msg) == TYPE_DICTIONARY:
			var topic: String = msg.get("topic", "")
			var event: String = msg.get("event", "")
			if event == "phx_reply" and msg.get("status", "") == "ok" and topic != "phoenix":
				emit_signal("channel_joined", topic)
			elif event == "postgres_changes":
				emit_signal("change_event", topic, msg.get("payload", {}))

func _ref() -> int:
	_ref_counter += 1
	return _ref_counter
