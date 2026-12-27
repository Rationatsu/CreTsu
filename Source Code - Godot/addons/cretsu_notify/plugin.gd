@tool
extends EditorPlugin

var _exp: CretsuNotifyExport


func _enter_tree() -> void:
	_exp = CretsuNotifyExport.new()
	add_export_plugin(_exp)


func _exit_tree() -> void:
	remove_export_plugin(_exp)
	_exp = null
