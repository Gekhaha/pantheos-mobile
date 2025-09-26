extends Node
class_name NetBootstrap

var config: SupabaseConfig
var api: ApiClient
var rt: RealtimeClient

func _ready() -> void:
	# Initialize Supabase config
	config = SupabaseConfig.new()

	# REST client
	api = ApiClient.new()
	add_child(api)
	api.configure(config)

	# Realtime client
	rt = RealtimeClient.new()
	add_child(rt)
	rt.connect_supabase(config)

	# Optional sample hooks (commented)
	# api.response_received.connect(func(_ep: String, status: int, data: Variant):
	# 	print("REST:", status, data))
	# rt.connected.connect(func(): print("Realtime connected"))
	# rt.channel_joined.connect(func(topic: String): print("Joined:", topic))
	# rt.change_event.connect(func(topic: String, payload: Dictionary): print("Change:", topic, payload))
