extends Node
class_name ApiClient

signal response_received(endpoint: String, status: int, data: Variant)

@onready var _http: HTTPRequest = HTTPRequest.new()
var _headers: PackedStringArray = []
var _base_url: String = ""

func _ready() -> void:
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

func configure(config: SupabaseConfig) -> void:
	_base_url = config.supabase_url.rstrip("/")
	_headers = [
		"apikey: %s" % config.supabase_anon_key,
		"Authorization: Bearer %s" % config.supabase_anon_key,
		"Content-Type: application/json"
	]

func get_rest(endpoint: String, query: String = "") -> void:
	var url := "%s/rest/v1/%s" % [_base_url, endpoint]
	if query != "":
		url += "?%s" % query
	_http.request(url, _headers, HTTPClient.METHOD_GET)

func _on_request_completed(_result: int, response_code: int, _headers_out: PackedStringArray, body: PackedByteArray) -> void:
	var data: Variant = null
	if body.size() > 0:
		var text := body.get_string_from_utf8()
		data = JSON.parse_string(text)
	emit_signal("response_received", "", response_code, data)
