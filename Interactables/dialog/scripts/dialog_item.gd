@tool
@icon("res://GUI/dialog_system/icons/chat_bubble.svg")
class_name DialogItem extends Node

@export var npc_info: NPCResource

var editor_selection #: EditorSelection
var example_dialog: DialogSystemNode

func _ready() -> void:
	if Engine.is_editor_hint():
		#editor_selection = EditorInterface.get_selection()
		editor_selection = Engine.get_singleton("EditorInterface").get_selection()
		editor_selection.selection_changed.connect(_on_selection_changed)
		return
	check_npc_data()

func check_npc_data() -> void:
	if npc_info != null:
		return
	var p: Node = self
	while p:
		if p is NPC and p.npc_resource:
			npc_info = p.npc_resource
			break
		p = p.get_parent()

func _on_selection_changed() -> void:
	if editor_selection == null:
		return
	var sel = editor_selection.get_selected_nodes()

	if example_dialog != null and is_instance_valid(example_dialog):
		example_dialog.queue_free()
		example_dialog = null

	if sel.is_empty() or self != sel[0]:
		return

	var packed := load("res://GUI/dialog_system/dialog_system.tscn")
	if packed == null:
		return
	example_dialog = packed.instantiate()
	if example_dialog == null:
		return
	add_child(example_dialog)
	if example_dialog.has_method("set"):
		example_dialog.set("offset", get_parent_global_position() + Vector2(32, -200))
	check_npc_data()
	_set_editor_display()

func get_parent_global_position() -> Vector2:
	var p = self
	var _checking: bool = true
	while _checking == true:
		p = p.get_parent()
		if p:
			if p is Node2D:
				return p.global_position
		else:
			_checking = false
	return Vector2.ZERO

func _set_editor_display() -> void:
	pass
