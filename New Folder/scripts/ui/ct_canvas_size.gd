class_name CtCanvasSize
extends RefCounted

const MAX_SIDE := 4096
const ANCHORS := ["Tengah", "Kiri atas", "Kanan bawah"]
const DEFAULTS := [Vector2i(1024, 1024), Vector2i(2048, 2048), Vector2i(1080, 1920), Vector2i(1920, 1080), Vector2i(2480, 3508)]


static func default_index() -> int:
	return clampi(int(CtSettings.g("def_canvas")), 0, DEFAULTS.size() - 1)


static func open(host: Node, cv: DrawCanvas, toast: Callable) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size.x = 260
	var st := {"a": 0}
	var wi := _field(v, "Lebar (px)", cv.doc_size.x)
	var hi := _field(v, "Tinggi (px)", cv.doc_size.y)
	v.add_child(CtDialog.label("Posisi gambar lama", 12, CtUi.DIM, false, false))
	v.add_child(CtUi.segmented(ANCHORS, 0, func(i: int): st["a"] = i))
	var note := CtDialog.label("Lebih kecil = dipotong, lebih besar = area transparan baru. Riwayat undo akan dikosongkan.", 12, CtUi.DIM, false, false)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	CtDialog.custom(host, "Ukuran kanvas", v, "Terapkan", func():
		var w := clampi(int(wi.text), 16, MAX_SIDE)
		var h := clampi(int(hi.text), 16, MAX_SIDE)
		var d := Vector2i(w, h) - cv.doc_size
		var off := Vector2i.ZERO
		match int(st["a"]):
			0:
				off = d / 2
			2:
				off = d
		if Vector2i(w, h) == cv.doc_size:
			return
		cv.resize_canvas(Vector2i(w, h), off)
		toast.call("Kanvas jadi %d × %d px" % [w, h]))


static func _field(parent: VBoxContainer, label: String, val: int) -> LineEdit:
	parent.add_child(CtDialog.label(label, 12, CtUi.DIM, false, false))
	var le := LineEdit.new()
	le.text = str(val)
	le.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	le.custom_minimum_size = Vector2(240, 38)
	le.add_theme_stylebox_override("normal", CtTheme.box(CtTheme.fg(0.1), 10))
	le.add_theme_stylebox_override("focus", CtTheme.box(CtTheme.fg(0.14), 10, CtTheme.ACCENT, 1))
	parent.add_child(le)
	return le
