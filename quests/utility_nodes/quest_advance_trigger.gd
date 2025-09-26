@tool
@icon("res://quests/utility_nodes/icons/quest_advance.png")
class_name QuestAdvanceTrigger extends QuestNode

signal advanced

@export_category("Advance Settings")
@export var signal_name: String = ""
@export var required_count: int = 1
var _count: int = 0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if has_node("Sprite2D"):
		$Sprite2D.queue_free()
	if signal_name != "":
		if get_parent().has_signal(signal_name):
			get_parent().connect(signal_name, advance_quest)
	pass

func advance_quest(_arg1: Variant = null, _arg2: Variant = null, _arg3: Variant = null) -> void:
	if linked_quest == null:
		return
	_count += 1
	if _count < required_count:
		return
	await get_tree().process_frame
	advanced.emit()
	var _title: String = linked_quest.title 
	var _step: String = get_step()
	if _step == "N/A":
		_step = ""
	QuestManager.update_quest(_title,_step, quest_complete)
	pass
