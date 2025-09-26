class_name Level extends Node2D

@export var music: AudioStream

func _ready() -> void:
	self.y_sort_enabled = true
	PlayerManager.set_as_parent(self)
	LevelManager.level_load_started.connect(_free_level)
	AudioManager.play_music(music)
	# Hide dungeon slime group if step 2 completed
	if QuestManager:
		var _q := QuestManager.find_quest_by_title("Recover Lost Flute")
		var idx := QuestManager.get_quest_index_by_title("Recover Lost Flute")
		if idx != -1:
			var cq = QuestManager.current_quests[idx]
			if cq.completed_steps.has("defeat 4 slimes guarding the path"):
				for node in get_tree().current_scene.get_children():
					if node is Enemy:
						node.queue_free()

func _free_level() -> void:
	PlayerManager.unparent_player(self)
	queue_free()
