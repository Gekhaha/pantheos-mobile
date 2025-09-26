@tool
@icon("res://quests/utility_nodes/icons/quest_advance.png")
class_name QuestKillCounter extends QuestNode

@export var required_count: int = 4
var _count: int = 0
var _completed: bool = false

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_connect_enemies(get_tree().current_scene)

func _connect_enemies(n: Node) -> void:
	if n == null:
		return
	for c in n.get_children():
		if c is Enemy:
			c.enemy_destroyed.connect(_on_enemy_destroyed)
		_connect_enemies(c)

func _on_enemy_destroyed(_hb: HurtBox) -> void:
	if _completed:
		return
	_count += 1
	if _count >= required_count:
		_completed = true
		advance_quest()

func advance_quest() -> void:
	if linked_quest == null:
		return
	await get_tree().process_frame
	var _title: String = linked_quest.title
	var _step: String = get_step()
	if _step == "N/A":
		_step = ""
	QuestManager.update_quest(_title, _step, quest_complete)

