class_name CtKeys
extends RefCounted

const ACTIONS := [
	["undo", "Undo"], ["redo", "Redo"], ["size_down", "Perkecil kuas"], ["size_up", "Perbesar kuas"],
	["tool_brush", "Alat: Kuas"], ["tool_eraser", "Alat: Penghapus"], ["tool_select", "Alat: Seleksi"],
	["tool_transform", "Alat: Transform"], ["tool_bucket", "Alat: Bucket / Isi warna"],
	["toggle_layers", "Buka/tutup panel Lapisan"], ["save", "Simpan karya"], ["fit", "Pas ke layar"],
	["zoom_in", "Zoom masuk"], ["zoom_out", "Zoom keluar"], ["tool_smudge", "Alat: Smudge"], ["tool_hand", "Alat: Geser kanvas"],
	["tool_shape", "Alat: Bentuk"], ["tool_text", "Alat: Teks"], ["op_down", "Opasitas -"], ["op_up", "Opasitas +"],
	["new_layer", "Lapisan baru"], ["flip_h", "Balik kanvas (horizontal)"], ["brush_panel", "Buka panel kuas"]]

static var capture: Callable


static func label_of(code: int, ctrl := false, shift := false, alt := false) -> String:
	var s := ""
	if ctrl:
		s += "Ctrl+"
	if alt:
		s += "Alt+"
	if shift:
		s += "Shift+"
	return s + OS.get_keycode_string(code as Key)


static func label(e: InputEventKey) -> String:
	return label_of(e.keycode, e.ctrl_pressed or e.meta_pressed, e.shift_pressed, e.alt_pressed)


static func is_modifier(e: InputEventKey) -> bool:
	return e.keycode in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META]


static func defaults() -> Dictionary:
	return {
		"undo": label_of(KEY_Z, true), "redo": label_of(KEY_Z, true, true),
		"size_down": label_of(KEY_BRACKETLEFT), "size_up": label_of(KEY_BRACKETRIGHT),
		"tool_brush": label_of(KEY_B), "tool_eraser": label_of(KEY_E), "tool_select": label_of(KEY_M),
		"tool_transform": label_of(KEY_V), "tool_bucket": label_of(KEY_G),
		"toggle_layers": label_of(KEY_L), "save": label_of(KEY_S, true), "fit": label_of(KEY_0, true),
		"zoom_in": label_of(KEY_EQUAL), "zoom_out": label_of(KEY_MINUS), "tool_smudge": label_of(KEY_W), "tool_hand": label_of(KEY_H),
		"tool_shape": label_of(KEY_U), "tool_text": label_of(KEY_T), "op_down": label_of(KEY_BRACKETLEFT, false, true),
		"op_up": label_of(KEY_BRACKETRIGHT, false, true), "new_layer": label_of(KEY_N, true, true),
		"flip_h": label_of(KEY_F), "brush_panel": label_of(KEY_P)}


static func map() -> Dictionary:
	var m := defaults()
	var user = CtSettings.g("keymap")
	if user is Dictionary:
		for k in user:
			m[k] = String(user[k])
	return m


static func action_for(e: InputEventKey) -> String:
	var s := label(e)
	var m := map()
	for a in m:
		if String(m[a]) == s:
			return a
	if s == label_of(KEY_Y, true):
		return "redo"
	return ""


static func set_key(action: String, s: String) -> void:
	var km: Dictionary = (CtSettings.g("keymap") as Dictionary).duplicate()
	var m := map()
	if s != "":
		for a in m:
			if a != action and String(m[a]) == s:
				km[a] = ""
	km[action] = s
	CtSettings.set_v("keymap", km)


static func reset() -> void:
	CtSettings.set_v("keymap", {})
