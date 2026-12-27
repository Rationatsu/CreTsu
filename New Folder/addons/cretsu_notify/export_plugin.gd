@tool
class_name CretsuNotifyExport
extends EditorExportPlugin

const PKG_PATH := "art/rationatsu/cretsu/notify"
const FILES := ["NotifHelper.java", "NotifReceiver.java"]


func _get_name() -> String:
	return "CretsuNotifyExport"


func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid


func _export_begin(features: PackedStringArray, is_debug: bool, path: String, flags: int) -> void:
	if not features.has("android"):
		return
	var root := "res://android/build"
	if not DirAccess.dir_exists_absolute(root):
		push_warning("[CretsuNotify] android/build belum ada. Jalankan Project > Install Android Build Template, lalu export lagi.")
		return
	var jbase := root + "/src/main/java" if DirAccess.dir_exists_absolute(root + "/src/main") else root + "/src"
	var jdir := jbase + "/" + PKG_PATH
	DirAccess.make_dir_recursive_absolute(jdir)
	for f in FILES:
		var data := FileAccess.get_file_as_bytes("res://addons/cretsu_notify/java/" + f)
		var o := FileAccess.open(jdir + "/" + f, FileAccess.WRITE)
		if o != null:
			o.store_buffer(data)
			o.close()
	DirAccess.make_dir_recursive_absolute(root + "/res/raw")
	var snd := FileAccess.get_file_as_bytes("res://assets/sfx/cretsu_notify.mp3")
	var so := FileAccess.open(root + "/res/raw/cretsu_notify.mp3", FileAccess.WRITE)
	if so != null:
		so.store_buffer(snd)
		so.close()


func _get_android_manifest_application_element_contents(platform: EditorExportPlatform, debug: bool) -> String:
	return '<receiver android:name="art.rationatsu.cretsu.notify.NotifReceiver" android:exported="false"/>'
