extends Node
class_name SupabaseConfig

# Update these with your Supabase project values
var supabase_url: String = "https://gjukoikbghevalyffybe.supabase.co"
var supabase_anon_key: String = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdqdWtvaWtiZ2hldmFseWZmeWJlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTg4NzE4MTcsImV4cCI6MjA3NDQ0NzgxN30.w9nPda2GiMUoXQOdDCWJSqf23A4CtJ5JaxrY3aPZ4RA"

# Optional: load from user://supabase.json if present
func _ready() -> void:
	var config_path: String = "user://supabase.json"
	var file: FileAccess = FileAccess.open(config_path, FileAccess.READ)
	if file:
		var text: String = file.get_as_text()
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) == TYPE_DICTIONARY:
			supabase_url = parsed.get("SUPABASE_URL", supabase_url)
			supabase_anon_key = parsed.get("SUPABASE_ANON_KEY", supabase_anon_key)
