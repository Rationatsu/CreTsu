class_name CtRenderer
extends RefCounted

static var _auto_cache := -1


static func wanted_method(i: int) -> String:
	match i:
		1:
			return "gl_compatibility"
		2:
			return "mobile"
	return ""


static func current_method() -> String:
	return RenderingServer.get_current_rendering_method()


static func label_for_current() -> String:
	var m := current_method()
	return "Vulkan" if (m == "mobile" or m == "forward_plus") else "OpenGL"


static func is_low_end() -> bool:
	if _auto_cache >= 0:
		return _auto_cache == 1
	var low := false
	var ram := float(OS.get_memory_info().get("physical", -1))
	if ram > 0.0 and ram <= 4.6 * 1073741824.0:
		low = true
	if OS.get_processor_count() <= 4:
		low = true
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	for k in ["powervr", "mali-g31", "mali-g51", "mali-g52", "mali-t", "adreno (tm) 5", "adreno (tm) 610", "adreno (tm) 612", "llvmpipe", "swiftshader", "intel(r) hd", "intel(r) uhd", "intel hd", "intel uhd"]:
		if gpu.contains(k):
			low = true
	_auto_cache = 1 if low else 0
	return low


static func stuffler_on() -> bool:
	match int(CtSettings.g("stuffler")):
		1:
			return true
		2:
			return false
	return is_low_end()


static func apply_choice(host: Node, i: int) -> void:
	var want := wanted_method(i)
	if want == "" or want == current_method():
		return
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web"):
		CtDialog.confirm(host, "Renderer tersimpan", "Di perangkat ini renderer ditentukan oleh build aplikasi (sekarang: %s). Pilihan disimpan dan dipakai bila build menyertakan renderer tersebut." % label_for_current(), "OK", func(): pass)
		return
	CtDialog.confirm(host, "Mulai ulang aplikasi?", "Ganti renderer ke %s butuh mulai ulang. Karya akan disimpan lebih dulu." % ("Vulkan" if want == "mobile" else "OpenGL"), "Mulai ulang", func(): _restart(host, want))


static func _restart(host: Node, want: String) -> void:
	var args := PackedStringArray()
	var skip := false
	for a in OS.get_cmdline_args():
		if skip:
			skip = false
			continue
		if a == "--rendering-method" or a == "--rendering-driver":
			skip = true
			continue
		args.append(a)
	args.append_array(PackedStringArray(["--rendering-method", want, "--rendering-driver", "vulkan" if want == "mobile" else "opengl3"]))
	CtSettings.save_all()
	OS.set_restart_on_exit(true, args)
	host.get_tree().root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	host.get_tree().quit()
