class_name DrawCanvas
extends Control

signal layers_changed
signal view_changed
signal history_changed
signal notice(text: String)
signal painted
signal stroke_ended
signal anim_changed
signal play_stepped(step: int)

var doc_size := Vector2i(1024, 1024)
const MAX_UNDO := 10
const UNDO_BUDGET_MB := 600.0


func _max_redo() -> int:
	return _cap_steps(clampi(int(CtSettings.g("redo_limit")), 5, 100))


func _max_undo() -> int:
	return _cap_steps(clampi(int(CtSettings.g("undo_limit")), 5, 100))


func _cap_steps(lim: int) -> int:
	return lim


func _history_budget() -> int:
	var mb: int = [360 if OS.has_feature("mobile") else 600, 128, 40][CtPerf.tier()]
	return mb * 1048576


static func _entry_bytes(e: Dictionary) -> int:
	if e.has("z"):
		return (e["z"] as PackedByteArray).size()
	if e.has("img"):
		return (e["img"] as Image).get_width() * (e["img"] as Image).get_height() * 4
	return 0


func _trim_history(list: Array[Dictionary]) -> void:
	var total := 0
	for e in list:
		total += _entry_bytes(e)
	var budget := _history_budget()
	while total > budget and list.size() > 3:
		total -= _entry_bytes(list[0])
		list.pop_front()


func _entry_img(e: Dictionary) -> Image:
	if not e.has("img"):
		var m: Array = e["zm"]
		var data: PackedByteArray = (e["z"] as PackedByteArray).decompress(m[4], FileAccess.COMPRESSION_FASTLZ)
		e["img"] = Image.create_from_data(m[0], m[1], m[2], m[3], data)
		e.erase("z")
	return e["img"]


var _zip_task := -1
var _zip_e: Dictionary = {}
var _zip_out: Array = []


func _compress_history() -> void:
	if _zip_task >= 0:
		if not WorkerThreadPool.is_task_completed(_zip_task):
			return
		WorkerThreadPool.wait_for_task_completion(_zip_task)
		_zip_task = -1
		var top: bool = (not _undo.is_empty() and is_same(_undo.back(), _zip_e)) or (not _redo.is_empty() and is_same(_redo.back(), _zip_e))
		if not top and _zip_e.has("img"):
			_zip_e["z"] = _zip_out[0]
			_zip_e.erase("img")
		_zip_e = {}
		_zip_out = []
		return
	if _drawing:
		return
	for list: Array[Dictionary] in [_undo, _redo]:
		for i in range(list.size() - 2, -1, -1):
			var e := list[i]
			if e.has("img") and e["t"] == "px":
				var im: Image = e["img"]
				var data := im.get_data()
				e["zm"] = [im.get_width(), im.get_height(), im.has_mipmaps(), im.get_format(), data.size()]
				_zip_e = e
				var out: Array = []
				_zip_out = out
				_zip_task = WorkerThreadPool.add_task(func(): out.append(data.compress(FileAccess.COMPRESSION_FASTLZ)))
				return


func trim_memory() -> void:
	_redo.clear()
	while _undo.size() > 5:
		_undo.pop_front()
	_gs_cache.clear()
	history_changed.emit()


func max_layers() -> int:
	if CtPerf.tier() < 2:
		return 100000
	return clampi(int(160.0 * 1048576.0 / maxf(1.0, doc_size.x * doc_size.y * 8.0)), 4, 60)


func layer_room(extra := 1) -> bool:
	var n := 0
	for l in flat_layers():
		if not l.is_group:
			n += 1
	if n + extra <= max_layers():
		return true
	notice.emit("RAM kecil: batas layer untuk ukuran kanvas ini sudah penuh.")
	return false


enum Tool { BRUSH, ERASER, HAND, SELECT, TRANSFORM, BUCKET, SMUDGE, BLUR, GRADIENT, SHAPE, TEXT, LIQUIFY, PEN }

var root: CtLayer
var current: CtLayer
var picked: Array[CtLayer] = []
signal color_picked(c: Color)
var eyedrop := false
var _pin_on := false
var _pin_pos := Vector2.ZERO
var _pin_col := Color.BLACK
var _pin_img: Image
var _lp_arm := false
var _lp_t := 0.0
var _lp_pos := Vector2.ZERO
var tool: Tool = Tool.BRUSH:
	set(v):
		if tool == Tool.TRANSFORM and v != Tool.TRANSFORM and xf != null and xf.active:
			xf.commit()
		tool = v
		tool_changed.emit()
		queue_redraw()
var sel: CtSelection
var xf: CtTransform
var shp := CtShapes.new()
var pen := CtPen.new()
var _clip_src: Image
signal tool_changed
var color := Color.BLACK
var brush_size := 16.0
var brush_hardness := 0.7
var brush_opacity := 1.0
var brush_jarak := 1.0
var brush_op_start := 1.0
var brush_op_end := 1.0
var _stroke_dist := 0.0
var _qs_pts := PackedVector2Array()
var _qs_idle := 0.0
var _qs_ms := 0
var _lp_ms := 0
var _qs_done := false
var _qs_snapped := false
var sym_mode := 0
var sym_n := 6
var guide_mode := 0
var guide_vp: Array = []
var _gdrag := -1
var zoom := 0.5
var offset := Vector2.ZERO
var view_rot := 0.0
var _g_dirty := false
var _snap_tw: Tween
var _g_ang := 0.0
var edit_mask := false
var bg_color := Color.WHITE
var bg_visible := true

var anim := false
var fps := 12
var onion_n := 2
var onion_op := 0.4
var playback := 0
var anim_bg := false
var anim_fg := false
var audio: Array = []
var tracks: Array = []
var playing := false
var play_idx := -1
var _play_seq: Array[int] = []
var _play_t := 0.0
var _play_step := -1

var _vp: SubViewport
var _vk := 1.0
var _bucket_jobs: Array = []
var _vk_zoom := -1.0
var _ov: Sprite2D
var _fill_ov: Sprite2D
var _ov_mode := false
var _stroke_ms := 0
var pf_in := 0
var pf_draw := 0
var pf_walk := 0
var _vk_t := 0
var _vk_wait := false
var _vk_upd := 0
const RG_TILE := 256
var _upl_ms := 0.0
var _pen := false
var _pen_ms := 0
var _pen_inv := false
var _pen_inv_ms := 0
var _tool_swapped := false
var _pf_s := -1.0
var _stroke_n := 0
var _pr_defer := false
var _gpu_erase := false
var _erase_mat: ShaderMaterial
var _gpu_bb := Rect2i()
var _gpu_bb_set := false
var _vk_off := Vector2.INF
var _vk_rot := 0.0
var _vk_sz := Vector2.ZERO
var _rg := Rect2i(0, 0, 1, 1)
var _force_full := 0
var _has_vec := false
var _bg_rect: ColorRect
var _shader: Shader
var _shader_clip: Shader
var _drawing := false
var _panning := false
var _user_view := false
var _redraw_frames := 0
var _last := Vector2.ZERO
var _sm := Vector2.ZERO
var _stab := CtStabilizer.new()
var _pf := 1.0
var brush: Dictionary = {}
var _ang := 0.0
var _jr_s := 0.0
var _dir := Vector2.RIGHT
var _in_tail := false
var _ol_pts: Array = []
var _ol_discs := {}
var _tail_t := 0.0
var _jr_o := 0.0
var _stamp_cache := {}
var _mouse := Vector2(-100, -100)
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _checker: ImageTexture
var _stamp_img: Image
var _stamp_key := ""
var _touches := {}
var _gesture := false
var _g_center := Vector2.ZERO
var _g_dist := 0.0
var _tap_t0 := 0
var _tap_moved := false
var _max_touches := 0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_checker = _make_checker()
	sel = CtSelection.new(self)
	xf = CtTransform.new(self)
	_shader = load("res://assets/shaders/blend.gdshader")
	_shader_clip = load("res://assets/shaders/clip.gdshader")
	_vp = SubViewport.new()
	_vp.size = doc_size
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_rg = Rect2i(Vector2i.ZERO, doc_size)
	add_child(_vp)
	_bg_rect = ColorRect.new()
	_bg_rect.size = Vector2(doc_size)
	resized.connect(_on_resized)


func _process(_d: float) -> void:
	_compress_history()
	if CtPerf.tier() > 0:
		_release_gpu_idle()
	if _g_dirty:
		_gesture_apply()
	if _size_prev > 0.0:
		_size_prev = maxf(0.0, _size_prev - _d)
		queue_redraw()
	if _drawing and tool == Tool.BRUSH and not _qs_done and _qs_pts.size() >= 8 and bool(CtSettings.g("qshape")):
		if _d < 0.1 and Time.get_ticks_msec() - _qs_ms >= 500:
			_qs_try()
	if _lp_arm:
		if _d < 0.1 and Time.get_ticks_msec() - _lp_ms >= 450:
			_lp_arm = false
			if not _gesture:
				if _drawing:
					_cancel_stroke()
				_pin_begin(_lp_pos)
	if _ov != null and _ov.visible:
		_ov_sync()
	if _fill_ov != null:
		_fill_ov_sync()
	if _cache_wait > 0:
		_cache_wait -= 1
		if _cache_wait == 0 and _cache_layer != null:
			_cache_swap()
	if not _bucket_jobs.is_empty():
		for e in _bucket_jobs.duplicate():
			if WorkerThreadPool.is_task_completed(e["tid"]) and not e.has("fin"):
				e["fin"] = true
				CtBucket.finish(self, e)
	if _vk_zoom != zoom or _vk_off != offset or _vk_rot != view_rot or _vk_sz != size:
		_vk_zoom = zoom
		_vk_off = offset
		_vk_rot = view_rot
		_vk_sz = size
		_vk_t = Time.get_ticks_msec()
		_vk_wait = true
	if _vk_wait:
		var tn := Time.get_ticks_msec()
		if tn - _vk_t >= 160 or ((_gesture or tn - _vk_upd >= 50) and _rg_exposed()):
			_vk_wait = false
			_vk_upd = tn
			_update_vk()
	if _gpu and _gpu_dirty:
		_gpu_dirty = false
		_gpu_submit()
	if _flush_pending:
		var now := Time.get_ticks_msec()
		if not _drawing or now - _last_flush_ms >= _flush_interval():
			_last_flush_ms = now
			_do_flush()
	if playing:
		_tick_play(_d)
	if _redraw_frames > 0:
		_redraw_frames -= 1
		queue_redraw()


func _fill_ov_sync() -> void:
	if _fill_ov == null or not is_instance_valid(_fill_ov):
		return
	_fill_ov.position = offset
	_fill_ov.rotation = view_rot
	_fill_ov.scale = Vector2(zoom, zoom) * float(_fill_ov.get_meta("k", 1.0))


func _ov_sync() -> void:
	if _ov == null:
		return
	_ov.position = offset
	_ov.rotation = view_rot
	_ov.scale = Vector2(zoom, zoom)


func _flush_interval() -> int:
	var base := CtPerf.flush_ms()
	var px := doc_size.x * doc_size.y
	var iv := base
	if px > 8000000:
		iv = base * 3
	elif px > 4000000:
		iv = base * 2
	elif px > 2000000:
		iv = int(base * 1.5)
	return clampi(maxi(iv, int(_upl_ms * 3.0)), iv, 250)


func _on_resized() -> void:
	if not _user_view and size.x > 0 and root != null:
		fit_view()


func _make_checker() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.95, 0.95, 0.95))
	img.fill_rect(Rect2i(0, 0, 8, 8), Color(0.8, 0.8, 0.8))
	img.fill_rect(Rect2i(8, 8, 8, 8), Color(0.8, 0.8, 0.8))
	return ImageTexture.create_from_image(img)


func new_document(size := Vector2i(1024, 1024), animated := false) -> void:
	stop_play()
	_reset_edit_tools()
	doc_size = size
	_vp.size = size
	_rg = Rect2i(Vector2i.ZERO, size)
	_vk = 1.0
	_vp.canvas_transform = Transform2D.IDENTITY
	_bg_rect.size = Vector2(size)
	anim = animated
	fps = 12
	onion_n = 2
	onion_op = 0.4
	playback = 0
	anim_bg = false
	anim_fg = false
	audio = []
	tracks = []
	_undo.clear()
	_redo.clear()
	picked.clear()
	root = CtLayer.new("root", true, doc_size, Color.TRANSPARENT)
	var l1 := CtLayer.new("Frame 1" if animated else "Lapisan 1", false, doc_size, Color(0, 0, 0, 0))
	l1.parent = root
	root.children.append(l1)
	current = l1
	edit_mask = false
	bg_color = Color.WHITE
	bg_visible = true
	_user_view = false
	if size.x > 0:
		fit_view()
	_after_struct()


func flat_layers() -> Array[CtLayer]:
	var out: Array[CtLayer] = []
	_collect(root, out)
	return out


func _collect(g: CtLayer, out: Array[CtLayer]) -> void:
	for c in g.children:
		if c.is_group:
			_collect(c, out)
		else:
			out.append(c)


func panel_rows() -> Array:
	var out := []
	_rows(root, 0, out)
	return out


func _rows(g: CtLayer, depth: int, out: Array) -> void:
	for i in range(g.children.size() - 1, -1, -1):
		var c := g.children[i]
		out.append({"layer": c, "depth": depth})
		if c.is_group and c.expanded:
			_rows(c, depth + 1, out)


func eff_visible(l: CtLayer) -> bool:
	var p := l
	while p != null and p != root:
		if not p.visible:
			return false
		p = p.parent
	return true


func eff_opacity(l: CtLayer) -> float:
	var o := 1.0
	var p := l
	while p != null and p != root:
		o *= p.opacity
		p = p.parent
	return o


const LAYER_CACHE := true
var _cache_layer: CtLayer
var _cache_nodes: Array = []
var _cache_out: Array = []
var _cache_hidden: Array = []
var _cache_bg_hidden := false
var _cache_wait := 0
var _cache_tok := 0
var _cache_mat: CanvasItemMaterial


func _cache_drop() -> void:
	if _cache_layer == null and _cache_nodes.is_empty():
		return
	for n in _cache_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_cache_nodes.clear()
	_cache_out.clear()
	for sp in _cache_hidden:
		if is_instance_valid(sp):
			sp.visible = true
	_cache_hidden.clear()
	if _cache_bg_hidden and _bg_rect != null:
		_bg_rect.visible = bg_visible
	_cache_bg_hidden = false
	_cache_layer = null
	_cache_wait = 0
	_cache_tok += 1
	_request_render()


func _cache_ensure() -> void:
	if not LAYER_CACHE or current == null or current.is_vector or _has_vec or root == null or anim or playing:
		_cache_drop()
		return
	if _cache_layer == current and not _cache_nodes.is_empty():
		return
	_cache_drop()
	var fl := flat_layers()
	var k := fl.find(current)
	if k < 0:
		return
	var below: Array = []
	for i in k:
		var x: CtLayer = fl[i]
		if x.sprite != null and x.sprite.visible:
			below.append(x)
	var above: Array = []
	var above_ok := true
	for i in range(k + 1, fl.size()):
		var x: CtLayer = fl[i]
		if x.sprite == null or not x.sprite.visible:
			continue
		above.append(x)
		if x.blend != 0 or x.clipped:
			above_ok = false
	var do_below := below.size() + (1 if _bg_rect.visible else 0) >= 3
	var do_above := above_ok and above.size() >= 3
	if not do_below and not do_above:
		return
	if _cache_mat == null:
		_cache_mat = CanvasItemMaterial.new()
		_cache_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_cache_layer = current
	if do_below:
		_cache_add(below, true)
	if do_above:
		_cache_add(above, false)
	_cache_wait = 0
	_cache_tok += 1
	_cache_arm(_cache_tok)


func _cache_arm(tok: int) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	if tok != _cache_tok or _cache_layer == null or _cache_nodes.is_empty():
		return
	_cache_swap()


func _cache_add(layers: Array, is_below: bool) -> void:
	var vp := SubViewport.new()
	vp.size = doc_size
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	if is_below and _bg_rect.visible:
		var bg := ColorRect.new()
		bg.color = _bg_rect.color
		bg.size = Vector2(doc_size)
		vp.add_child(bg)
		_cache_bg_hidden = true
	for l in layers:
		var sp := Sprite2D.new()
		sp.centered = false
		sp.texture = l.sprite.texture
		sp.material = l.sprite.material
		sp.modulate = l.sprite.modulate
		vp.add_child(sp)
		_cache_hidden.append(l.sprite)
	var out := Sprite2D.new()
	out.centered = false
	out.texture = vp.get_texture()
	out.material = _cache_mat
	out.visible = false
	_vp.add_child(out)
	if is_below:
		_vp.move_child(out, 0)
	_cache_nodes.append(vp)
	_cache_nodes.append(out)
	_cache_out.append(out)


func _cache_swap() -> void:
	for sp in _cache_hidden:
		if is_instance_valid(sp):
			sp.visible = false
	if _cache_bg_hidden:
		_bg_rect.visible = false
	for o in _cache_out:
		if is_instance_valid(o):
			o.visible = true
	_request_render()


func _rebuild_scene() -> void:
	_cache_drop()
	for c in _vp.get_children():
		_vp.remove_child(c)
	_vp.add_child(_bg_rect)
	for l in flat_layers():
		if l.sprite == null:
			l.sprite = Sprite2D.new()
			l.sprite.centered = false
		l.sprite.texture = l.texture
		if l.is_vector:
			_vec_rebuild(l)
			_vp.add_child(l.vnode)
		else:
			_vp.add_child(l.sprite)
	_has_vec = flat_layers().any(func(x: CtLayer): return x.is_vector)
	_update_vk()
	_refresh_scene()


func _refresh_scene() -> void:
	_cache_drop()
	_bg_rect.color = bg_color
	_bg_rect.visible = bg_visible
	var base: CtLayer = null
	var factors := _frame_factors()
	for l in flat_layers():
		var clip_base: CtLayer = null
		if l.clipped:
			clip_base = base
		else:
			base = l
		var s := l.sprite
		var ff := 1.0
		if anim:
			ff = factors.get(_frame_of(l), 0.0)
		if l.is_vector and l.vnode != null:
			l.vnode.visible = eff_visible(l) and ff > 0.0
			l.vnode.modulate = Color(1, 1, 1, eff_opacity(l) * ff)
			continue
		s.visible = eff_visible(l) and ff > 0.0
		if clip_base != null and not eff_visible(clip_base):
			s.visible = false
		var op := eff_opacity(l) * ff
		if l.blend != 0 or clip_base != null or l.mask != null:
			var want_sh := _shader_clip if l.blend == 0 else _shader
			if l.material == null:
				l.material = ShaderMaterial.new()
			if l.material.shader != want_sh:
				l.material.shader = want_sh
			var m := l.material
			m.set_shader_parameter("mode", l.blend)
			m.set_shader_parameter("opacity", op)
			m.set_shader_parameter("use_clip", clip_base != null)
			if clip_base != null:
				m.set_shader_parameter("clip_tex", clip_base.texture)
			m.set_shader_parameter("use_clip_mask", clip_base != null and clip_base.mask != null)
			if clip_base != null and clip_base.mask != null:
				m.set_shader_parameter("clip_mask_tex", clip_base.mask_texture)
			m.set_shader_parameter("use_mask", l.mask != null)
			if l.mask != null:
				m.set_shader_parameter("mask_tex", l.mask_texture)
			s.material = m
			s.modulate = Color.WHITE
		else:
			s.material = null
			s.modulate = Color(1, 1, 1, op)
	_request_render()


func _request_render() -> void:
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_redraw_frames = 3


func _after_struct() -> void:
	picked = picked.filter(func(l: CtLayer): return _alive(l))
	_rebuild_scene()
	layers_changed.emit()
	history_changed.emit()


func _alive(l: CtLayer) -> bool:
	var p := l
	while p != null:
		if p == root:
			return true
		p = p.parent
	return false


func fit_view() -> void:
	view_rot = 0.0
	zoom = minf(size.x / doc_size.x, size.y / doc_size.y) * 0.92
	offset = (size - Vector2(doc_size) * zoom) * 0.5
	view_changed.emit()
	queue_redraw()


func zoom_at(screen_pos: Vector2, factor: float) -> void:
	_user_view = true
	var before := to_doc(screen_pos)
	zoom = clampf(zoom * factor, 0.1, 16.0)
	offset = screen_pos - (before * zoom).rotated(view_rot)
	view_changed.emit()
	queue_redraw()


func to_doc(screen_pos: Vector2) -> Vector2:
	return (screen_pos - offset).rotated(-view_rot) / zoom


func to_screen(doc_pos: Vector2) -> Vector2:
	return offset + (doc_pos * zoom).rotated(view_rot)


func reset_rotation() -> void:
	var c := size * 0.5
	offset = c + (offset - c).rotated(-view_rot)
	view_rot = 0.0
	view_changed.emit()
	queue_redraw()


func _draw() -> void:
	var t0 := Time.get_ticks_usec()
	_draw_impl()
	pf_draw += Time.get_ticks_usec() - t0


func _draw_impl() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CtTheme.CANVAS_BG)
	if root == null:
		return
	var r := Rect2(Vector2.ZERO, Vector2(doc_size) * zoom)
	var rv := Rect2(Vector2(_rg.position) * zoom, Vector2(_rg.size) * zoom)
	draw_set_transform(offset, view_rot, Vector2.ONE)
	if CtSettings.g("checker"):
		draw_texture_rect(_checker, r, true)
	draw_texture_rect(_vp.get_texture(), rv, false)
	draw_rect(r, Color(1, 1, 1, 0.25), false, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	sel.layout(offset, zoom, view_rot)
	if xf.active:
		xf.draw(self)
	if tool == Tool.SELECT:
		sel.draw_preview(self)
	if shp.active:
		shp.draw_preview(self)
	pen.cv = self
	pen.sync_visible(tool == Tool.PEN, self)
	if not pen.pts.is_empty():
		pen.draw_preview(self)
	if guide_mode > 0:
		_draw_guides()
	if sym_mode > 0:
		_draw_sym()
	if _pin_on:
		CtPin.draw(self, _pin_pos, _pin_col)
	elif (tool == Tool.BRUSH or tool == Tool.ERASER or tool == Tool.SMUDGE or tool == Tool.BLUR or tool == Tool.LIQUIFY) and not _gesture and _touches.is_empty():
		var rad := maxf(2.0, brush_size * zoom * 0.5)
		draw_arc(_mouse, rad, 0.0, TAU, 48, Color(0.1, 0.1, 0.1, 0.9), 2.0)
		draw_arc(_mouse, rad, 0.0, TAU, 48, Color(1, 1, 1, 0.9), 1.0)
	if _size_prev > 0.0:
		_draw_size_preview()


var _size_prev := 0.0


func show_size_preview() -> void:
	_size_prev = 1.0
	queue_redraw()


func _draw_size_preview() -> void:
	var c := size * 0.5
	var a := clampf(_size_prev / 0.35, 0.0, 1.0)
	var rad := clampf(brush_size * zoom * 0.5, 1.0, minf(size.x, size.y) * 0.48)
	var col := Color(1, 1, 1, 1) if tool == Tool.ERASER else color
	draw_circle(c, rad, Color(col.r, col.g, col.b, 0.85 * a))
	draw_arc(c, rad, 0.0, TAU, 64, Color(0.1, 0.1, 0.1, 0.9 * a), 2.0, true)
	draw_arc(c, rad, 0.0, TAU, 64, Color(1, 1, 1, 0.9 * a), 1.0, true)
	var f := ThemeDB.fallback_font
	var txt := "%s px" % (str(snappedf(brush_size, 0.1)) if brush_size < 10.0 else str(int(roundf(brush_size))))
	var ty := c.y + rad + 26.0
	draw_string(f, Vector2(c.x - 60.0 + 1.0, ty + 1.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, Color(0, 0, 0, 0.8 * a))
	draw_string(f, Vector2(c.x - 60.0, ty), txt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 20, Color(1, 1, 1, a))


func _gui_input(event: InputEvent) -> void:
	var t0 := Time.get_ticks_usec()
	_gui_input_impl(event)
	pf_in += Time.get_ticks_usec() - t0


func _gui_input_impl(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_at(mb.position, 1.1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_at(mb.position, 1.0 / 1.1)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if eyedrop and not _gesture:
					_pin_begin(mb.position)
					return
				if guide_mode >= 2 and not _gesture:
					_gdrag = _guide_hit(mb.position)
					if _gdrag >= 0:
						return
				if not _gesture:
					_begin_stroke(mb.position)
					_qs_pts = PackedVector2Array([mb.position])
					_qs_idle = 0.0
					_qs_ms = Time.get_ticks_msec()
					_qs_done = false
					_qs_snapped = false
					if tool == Tool.BRUSH and _drawing:
						_lp_arm = true
						_lp_t = 0.0
						_lp_ms = Time.get_ticks_msec()
						_lp_pos = mb.position
			else:
				_lp_arm = false
				_qs_pts = PackedVector2Array()
				if _gdrag >= 0:
					_gdrag = -1
					return
				if _pin_on:
					_pin_finish()
					return
				_end_stroke()
				_drawing = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_mouse = mm.position
		if _gdrag >= 0:
			guide_vp[_gdrag] = to_doc(mm.position)
			queue_redraw()
			return
		if _qs_snapped:
			return
		if _pin_on:
			_pin_pos = mm.position
			_pin_update()
			queue_redraw()
			return
		if _lp_arm and mm.position.distance_to(_lp_pos) > 16.0:
			_lp_arm = false
		_pen_feed(mm)
		_pf = _quant_pressure(mm.pressure)
		if _gesture:
			pass
		elif _panning or (_drawing and tool == Tool.HAND):
			offset += mm.relative
			_user_view = true
			view_changed.emit()
		elif _drawing:
			if tool == Tool.SELECT:
				sel.drag(to_doc(mm.position))
			elif tool == Tool.TRANSFORM and _vec_mode == "":
				xf.drag(mm.position)
			else:
				_stroke_to(mm.position)
				if _drawing and (_qs_pts.is_empty() or mm.position.distance_to(_qs_pts[_qs_pts.size() - 1]) > 4.0):
					_qs_pts.append(mm.position)
					_qs_idle = 0.0
					_qs_ms = Time.get_ticks_msec()
		queue_redraw()
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		zoom_at(mg.position, mg.factor)
	elif event is InputEventScreenTouch:
		_on_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_on_drag(event as InputEventScreenDrag)


func _qs_try() -> void:
	_qs_done = true
	var pts := _qs_pts
	var n := pts.size()
	var mn := pts[0]
	var mx := pts[0]
	var plen := 0.0
	for i in n:
		mn = mn.min(pts[i])
		mx = mx.max(pts[i])
		if i > 0:
			plen += pts[i].distance_to(pts[i - 1])
	var a := pts[0]
	var b := pts[n - 1]
	var chord := a.distance_to(b)
	var out := PackedVector2Array()
	if chord > plen * 0.3:
		if chord < 30.0:
			return
		var dev := 0.0
		for p in pts:
			dev = maxf(dev, absf((b - a).normalized().cross(p - a)))
		if dev > chord * 0.06:
			return
		out = PackedVector2Array([a, a.lerp(b, 0.25), a.lerp(b, 0.5), a.lerp(b, 0.75), b])
	else:
		var cen := (mn + mx) * 0.5
		var rx := (mx.x - mn.x) * 0.5
		var ry := (mx.y - mn.y) * 0.5
		if rx < 12.0 or ry < 12.0:
			return
		var err := 0.0
		for p in pts:
			err += absf(Vector2((p.x - cen.x) / rx, (p.y - cen.y) / ry).length() - 1.0)
		if err / n > 0.15:
			return
		if absf(rx - ry) / maxf(rx, ry) < 0.15:
			rx = (rx + ry) * 0.5
			ry = rx
		var a0 := atan2((a.y - cen.y) / ry, (a.x - cen.x) / rx)
		for i in 73:
			var t := a0 + TAU * float(i) / 72.0
			out.append(cen + Vector2(cos(t) * rx, sin(t) * ry))
	_cancel_stroke()
	_begin_stroke(out[0])
	for i in range(1, out.size()):
		_stroke_to(out[i])
	_qs_snapped = true
	queue_redraw()


func set_guide_mode(m: int) -> void:
	guide_mode = m
	var w := float(doc_size.x)
	var h := float(doc_size.y)
	match m:
		2:
			guide_vp = [Vector2(w * 0.5, h * 0.4)]
		3:
			guide_vp = [Vector2(w * 0.05, h * 0.4), Vector2(w * 0.95, h * 0.4)]
		4:
			guide_vp = [Vector2(w * 0.05, h * 0.4), Vector2(w * 0.95, h * 0.4), Vector2(w * 0.5, h * 1.5)]
		_:
			guide_vp = []
	queue_redraw()


func _draw_sym() -> void:
	var col := Color(CtTheme.ACCENT, 0.7)
	var w := float(doc_size.x)
	var h := float(doc_size.y)
	if sym_mode == 1 or sym_mode == 3:
		draw_line(_d2s(Vector2(w * 0.5, 0)), _d2s(Vector2(w * 0.5, h)), col, 2.0)
	if sym_mode == 2 or sym_mode == 3:
		draw_line(_d2s(Vector2(0, h * 0.5)), _d2s(Vector2(w, h * 0.5)), col, 2.0)
	if sym_mode == 4:
		var c := Vector2(w, h) * 0.5
		var rad := Vector2(w, h).length()
		for k in sym_n:
			var d := Vector2.RIGHT.rotated(TAU * float(k) / float(sym_n))
			draw_line(_d2s(c), _d2s(c + d * rad), col, 1.5)


func resize_canvas(new_size: Vector2i, off: Vector2i) -> void:
	if root == null or new_size.x < 16 or new_size.y < 16:
		return
	stop_play()
	_reset_edit_tools()
	_cache_drop()
	for l in flat_layers():
		if l.image == null:
			continue
		var im := Image.create(new_size.x, new_size.y, false, Image.FORMAT_RGBA8)
		im.fill(Color(0, 0, 0, 0))
		var src := l.image
		if src.get_format() != Image.FORMAT_RGBA8:
			src = src.duplicate() as Image
			src.convert(Image.FORMAT_RGBA8)
		im.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), off)
		l.image = im
		l.texture = ImageTexture.create_from_image(im)
		if l.mask != null:
			var mk := Image.create(new_size.x, new_size.y, false, Image.FORMAT_RGBA8)
			mk.fill(Color.WHITE)
			mk.blit_rect(l.mask, Rect2i(Vector2i.ZERO, l.mask.get_size()), off)
			l.mask = mk
			l.mask_texture = ImageTexture.create_from_image(mk)
		if l.is_vector:
			for s in l.strokes:
				var a: PackedVector2Array = (s as Dictionary)["pts"]
				for i in a.size():
					a[i] += Vector2(off)
				(s as Dictionary)["pts"] = a
	doc_size = new_size
	_vp.size = new_size
	_rg = Rect2i(Vector2i.ZERO, new_size)
	_vk = 1.0
	_vp.canvas_transform = Transform2D.IDENTITY
	_bg_rect.size = Vector2(new_size)
	_undo.clear()
	_redo.clear()
	_gs_cache.clear()
	_user_view = false
	fit_view()
	if guide_mode >= 2:
		set_guide_mode(guide_mode)
	_after_struct()
	painted.emit()
	queue_redraw()


func _d2s(p: Vector2) -> Vector2:
	return offset + (p * zoom).rotated(view_rot)


func _guide_hit(sp: Vector2) -> int:
	for i in guide_vp.size():
		if _d2s(guide_vp[i]).distance_to(sp) < 36.0:
			return i
	return -1


func _draw_guides() -> void:
	var col := Color(CtTheme.ACCENT, 0.45)
	var w := float(doc_size.x)
	var h := float(doc_size.y)
	var diag := Vector2(w, h).length()
	if guide_mode == 1:
		var s := 64.0
		var c := Vector2(w, h) * 0.5
		for ang in [30.0, 150.0, 90.0]:
			var d := Vector2.RIGHT.rotated(deg_to_rad(ang))
			var nrm := d.orthogonal()
			for k in range(-int(diag / s), int(diag / s) + 1):
				var p := c + nrm * (k * s)
				draw_line(_d2s(p - d * diag), _d2s(p + d * diag), col, 1.0)
		return
	for vp in guide_vp:
		var v: Vector2 = vp
		for k in 36:
			var d := Vector2.RIGHT.rotated(TAU * k / 36.0)
			draw_line(_d2s(v), _d2s(v + d * diag * 2.0), col, 1.0)
	if guide_vp.size() >= 1:
		var y: float = (guide_vp[0] as Vector2).y
		draw_line(_d2s(Vector2(-diag, y)), _d2s(Vector2(diag * 2.0, y)), Color(CtTheme.ACCENT, 0.8), 2.0)
	for vp in guide_vp:
		var sp := _d2s(vp)
		draw_circle(sp, 14.0, Color(CtTheme.ACCENT, 0.9))
		draw_circle(sp, 6.0, Color.WHITE)


func _pin_begin(pos: Vector2) -> void:
	eyedrop = false
	_lp_arm = false
	_pin_img = _vp.get_texture().get_image()
	_pin_on = true
	_pin_pos = pos
	_pin_col = Color.BLACK
	_pin_update()
	queue_redraw()


func _pin_update() -> void:
	if _pin_img == null:
		return
	var p := Vector2i(to_doc(_pin_pos))
	if Rect2i(Vector2i.ZERO, doc_size).has_point(p):
		var q := Vector2i((Vector2(p - _rg.position) * _vk).floor())
		if Rect2i(Vector2i.ZERO, _pin_img.get_size()).has_point(q):
			_pin_col = _pin_img.get_pixelv(q)


func _pin_finish() -> void:
	_pin_on = false
	_pin_img = null
	color_picked.emit(_pin_col)
	queue_redraw()


func _on_touch(st: InputEventScreenTouch) -> void:
	if st.pressed:
		_kill_snap()
		if _g_dirty:
			_gesture_apply()
		_touches[st.index] = st.position
		if _touches.size() == 1:
			_tap_t0 = Time.get_ticks_msec()
			_tap_moved = false
			_max_touches = 1
		else:
			if _drawing and not _gesture and _stroke_ms > 0 and (Time.get_ticks_msec() - _stroke_ms > 250 or _pen_palm()) and (tool == Tool.BRUSH or tool == Tool.ERASER or tool == Tool.SMUDGE or tool == Tool.BLUR or tool == Tool.LIQUIFY):
				_touches.erase(st.index)
				return
			_max_touches = maxi(_max_touches, _touches.size())
			_lp_arm = false
			if _pin_on:
				_pin_on = false
				_pin_img = null
				queue_redraw()
			if not _gesture:
				_cancel_stroke()
			_gesture = true
			_g_center = _touch_center()
			_g_dist = _touch_dist()
			_g_ang = _touch_ang()
	else:
		if _g_dirty:
			_gesture_apply()
		_touches.erase(st.index)
		if _touches.is_empty():
			_request_render()
			if _gesture and not _tap_moved and Time.get_ticks_msec() - _tap_t0 < 320:
				if _max_touches == 2 and CtSettings.g("tap2_undo"):
					undo()
				elif _max_touches >= 3 and CtSettings.g("tap3_redo"):
					redo()
			_gesture = false
			_vk_t = Time.get_ticks_msec()
			_vk_wait = true
			_max_touches = 0
			if absf(view_rot) < deg_to_rad(4.0) and view_rot != 0.0:
				_snap_rotation()
		elif _touches.size() >= 2:
			_g_center = _touch_center()
			_g_dist = _touch_dist()
			_g_ang = _touch_ang()


func _on_drag(sd: InputEventScreenDrag) -> void:
	_touches[sd.index] = sd.position
	if _touches.size() < 2 or not _gesture:
		return
	_g_dirty = true


func _gesture_apply() -> void:
	_g_dirty = false
	if _touches.size() < 2 or not _gesture:
		return
	var c := _touch_center()
	var d := _touch_dist()
	if c.distance_to(_g_center) > 6.0 or absf(d - _g_dist) > 8.0:
		_tap_moved = true
	offset += c - _g_center
	if _g_dist > 1.0 and d > 1.0 and CtSettings.g("pinch_zoom"):
		zoom_at(c, d / _g_dist)
	if CtSettings.g("rotate_view") and _touches.size() == 2:
		var a := _touch_ang()
		var da := wrapf(a - _g_ang, -PI, PI)
		if absf(da) > 0.0:
			view_rot = wrapf(view_rot + da, -PI, PI)
			offset = c + (offset - c).rotated(da)
			_tap_moved = _tap_moved or absf(da) > 0.05
		_g_ang = a
	_user_view = true
	_g_center = c
	_g_dist = d
	view_changed.emit()
	queue_redraw()


func _snap_rotation() -> void:
	var start := view_rot
	var off := offset
	var c := size * 0.5
	_kill_snap()
	_snap_tw = create_tween()
	_snap_tw.tween_method(func(t: float):
		var a := -start * t
		view_rot = start + a
		offset = c + (off - c).rotated(a)
		view_changed.emit()
		queue_redraw(), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _kill_snap() -> void:
	if _snap_tw != null and _snap_tw.is_valid():
		_snap_tw.kill()


func _touch_ang() -> float:
	var keys := _touches.keys()
	if keys.size() < 2:
		return 0.0
	return ((_touches[keys[1]] as Vector2) - (_touches[keys[0]] as Vector2)).angle()


func _touch_center() -> Vector2:
	var s := Vector2.ZERO
	for k in _touches:
		s += _touches[k]
	return s / maxf(1.0, _touches.size())


func _touch_dist() -> float:
	var keys := _touches.keys()
	if keys.size() < 2:
		return 0.0
	return (_touches[keys[0]] as Vector2).distance_to(_touches[keys[1]])


func _can_paint() -> bool:
	var l := current
	if playing:
		return false
	if l == null or l.is_group:
		notice.emit("Grup tidak bisa digambar. Pilih sebuah lapisan.")
		return false
	if l.locked:
		notice.emit("Lapisan terkunci.")
		return false
	if l.is_reference:
		notice.emit("Lapisan referensi tidak bisa digambar.")
		return false
	if not eff_visible(l):
		notice.emit("Lapisan tersembunyi.")
		return false
	if edit_mask and l.mask == null:
		notice.emit("Lapisan ini belum punya mask.")
		return false
	return true


func _begin_stroke(p: Vector2) -> void:
	if tool == Tool.HAND:
		_drawing = true
		return
	if not _bucket_jobs.is_empty() and not CtBucket.skip_anim(self):
		return
	if _pen_inv and _pen_live() and tool == Tool.BRUSH and (bool(CtSettings.g("pen_eraser")) or CtPad.eraser_on()) and Time.get_ticks_msec() - _pen_inv_ms < 1500:
		_tool_swapped = true
		tool = Tool.ERASER
	if root != null and current != null and not edit_mask and (tool == Tool.BRUSH or tool == Tool.ERASER or tool == Tool.SMUDGE or tool == Tool.BLUR or tool == Tool.LIQUIFY):
		_cache_ensure()
	else:
		_cache_drop()
	if current != null and current.is_vector and root != null:
		if tool == Tool.BRUSH or tool == Tool.ERASER or tool == Tool.TRANSFORM:
			_vec_begin(p)
			return
		if tool == Tool.BUCKET or tool == Tool.SMUDGE or tool == Tool.BLUR or tool == Tool.LIQUIFY or tool == Tool.GRADIENT or tool == Tool.SHAPE or tool == Tool.PEN:
			notice.emit("Layer vector hanya mendukung kuas, penghapus, dan pindah (Transform).")
			return
	if tool == Tool.GRADIENT or tool == Tool.SHAPE:
		if root == null or not _can_paint() or edit_mask:
			return
		shp.cv = self
		_drawing = true
		shp.press(to_doc(p), "grad" if tool == Tool.GRADIENT else "shape")
		return
	if tool == Tool.PEN:
		if root == null or not _can_paint() or edit_mask:
			return
		pen.cv = self
		_drawing = true
		pen.press(to_doc(p))
		return
	if tool == Tool.TEXT:
		if root != null and not playing:
			CtShapes.text_prompt(self, p, to_doc(p))
		return
	if tool == Tool.SELECT:
		_drawing = true
		Input.use_accumulated_input = false
		sel.press(to_doc(p))
		return
	if tool == Tool.TRANSFORM:
		_drawing = true
		xf.press(p)
		return
	if tool == Tool.BUCKET:
		CtBucket.fill_at(self, Vector2i(to_doc(p)))
		return
	if tool == Tool.SMUDGE or tool == Tool.BLUR or tool == Tool.LIQUIFY:
		if root == null or not _can_paint() or edit_mask:
			return
		_push(_make_px_entry(current, false, current.image))
		_clip_src = _entry_img(_undo.back())
		sel.ensure_inv()
		_drawing = true
		_stroke_ms = Time.get_ticks_msec()
		_last = to_doc(p)
		if tool == Tool.LIQUIFY:
			CtLiquify.begin(self, _last)
		else:
			CtRetouch.begin(self, _last, tool == Tool.SMUDGE)
		_retouch_clip(_last)
		_flush()
		return
	if root == null or not _can_paint():
		return
	var m := edit_mask and current.mask != null
	var img := current.mask if m else current.image
	_push(_make_px_entry(current, m, img))
	_clip_src = _entry_img(_undo.back())
	sel.ensure_inv()
	_drawing = true
	_stroke_ms = Time.get_ticks_msec()
	_last = to_doc(p)
	_carry = 0.0
	_sm = _last
	_stab.begin(_last)
	_pf_s = -1.0
	Input.use_accumulated_input = false
	if _gpu_ok():
		_gpu_begin()
	_stroke_n = 0
	_stroke_dist = 0.0
	_ol_pts.clear()
	_ol_done = 0
	_pr_defer = _pen_live() and _pressure_on()
	if not _pr_defer:
		_stamp(_last)
		_stroke_n = 1
	_flush()


func _cancel_stroke() -> void:
	_cancel_stroke_impl()
	_pen_end()


func _pen_end() -> void:
	Input.use_accumulated_input = true
	if _tool_swapped:
		_tool_swapped = false
		tool = Tool.BRUSH


func _exit_tree() -> void:
	Input.use_accumulated_input = true


func _cancel_stroke_impl() -> void:
	if _gpu:
		_gpu_abort()
	if _vec_mode != "":
		_vec_cancel()
		return
	if tool == Tool.GRADIENT or tool == Tool.SHAPE:
		shp.cancel()
		_drawing = false
		return
	if tool == Tool.PEN:
		pen.drop_dragging()
		_drawing = false
		return
	if tool == Tool.SELECT or tool == Tool.TRANSFORM:
		sel.cancel_drag()
		xf.release()
		_drawing = false
		return
	if not _drawing or _undo.is_empty() or _undo.back()["t"] != "px":
		_drawing = false
		return
	_drawing = false
	var e: Dictionary = _undo.pop_back()
	var l: CtLayer = e["layer"]
	_px_target(e).copy_from(_entry_img(e))
	if e["mask"]:
		l.mask_texture.update(l.mask)
	else:
		l.texture.update(l.image)
	_request_render()
	history_changed.emit()


func _retouch_clip(p: Vector2) -> void:
	if sel.active and _clip_src != null:
		var m := int(ceil(eff_size() * 0.5)) + 3
		sel.clip(current.image, _clip_src, Rect2i(Vector2i(p) - Vector2i(m, m), Vector2i(m * 2, m * 2)))


func _stroke_to(p: Vector2) -> void:
	if _vec_mode != "":
		_vec_move(p)
		return
	if tool == Tool.GRADIENT or tool == Tool.SHAPE:
		shp.drag(to_doc(p))
		return
	if tool == Tool.PEN:
		pen.drag(to_doc(p))
		return
	if tool == Tool.SMUDGE or tool == Tool.BLUR or tool == Tool.LIQUIFY:
		var q := to_doc(p)
		if tool == Tool.LIQUIFY:
			CtLiquify.stroke(self, _last, q)
		else:
			CtRetouch.stroke(self, _last, q)
		_retouch_clip(q)
		_last = q
		_flush()
		return
	var sm := float(CtSettings.g("smoothing"))
	var stab_on := bool(CtSettings.g("stab_on"))
	var mode := int(CtSettings.g("stab_mode")) if stab_on else 0
	if stab_on and not brush.is_empty():
		var bs := float(brush["smooth"])
		if bs > sm:
			sm = bs
		if mode == 0 and bs > 0.0:
			mode = 1
	_stab.configure(mode, sm, bool(CtSettings.g("stab_curve")), zoom)
	for q in _stab.push(to_doc(p)):
		_walk_to(q)
	_flush()


func _end_stroke() -> void:
	_fade_tail()
	_outline_finish()
	_end_stroke_impl()
	_pen_end()


func _end_stroke_impl() -> void:
	if not _drawing:
		return
	if _vec_mode != "":
		_vec_end()
		return
	if tool == Tool.SELECT:
		sel.release(to_doc(_mouse))
		_drawing = false
		return
	if tool == Tool.TRANSFORM:
		xf.release()
		_drawing = false
		return
	if tool == Tool.HAND:
		_drawing = false
		return
	if tool == Tool.GRADIENT or tool == Tool.SHAPE:
		_drawing = false
		shp.release()
		return
	if tool == Tool.PEN:
		_drawing = false
		pen.release()
		return
	if tool == Tool.SMUDGE or tool == Tool.BLUR or tool == Tool.LIQUIFY:
		_drawing = false
		stroke_ended.emit()
		return
	for q in _stab.finish():
		_walk_to(q)
	if _pr_defer and _stroke_n == 0:
		_stamp(_last)
	_pr_defer = false
	if _gpu:
		_drawing = false
		_gpu_commit()
		return
	_flush()
	_drawing = false
	stroke_ended.emit()


func _fx() -> bool:
	return not brush.is_empty() and brush.has("fx")


func _fade_f(kind: String) -> float:
	if not _fx():
		return 1.0
	var f := 1.0
	var st := float(brush.get("st_" + kind, 1.0))
	if st < 0.999:
		var ln := maxf(4.0, float(brush.get("st_dur", 1.0)) * brush_size * 6.0)
		f *= lerpf(st, 1.0, clampf(_stroke_dist / ln, 0.0, 1.0))
	if _in_tail:
		f *= lerpf(1.0, float(brush.get("en_" + kind, 1.0)), _tail_t)
	return f


func _fade_tail() -> void:
	if not _fx() or tool != Tool.BRUSH or not _drawing or not bool(brush.get("force_fade", false)):
		return
	if float(brush.get("en_thick", 1.0)) >= 0.999 and float(brush.get("en_op", 1.0)) >= 0.999:
		return
	var ln := float(brush.get("en_dur", 1.0)) * brush_size * 6.0
	if bool(brush.get("cff", false)):
		ln = float(brush.get("cff_end", 0.4)) * brush_size * 15.0
	ln = clampf(ln, 6.0, 600.0)
	var steps := clampi(int(ln / maxf(2.0, brush_size * 0.2)), 3, 60)
	_in_tail = true
	var origin := _last
	for i in steps:
		_tail_t = float(i + 1) / float(steps)
		_walk_to(origin + _dir * ln * _tail_t)
	_in_tail = false
	_tail_t = 0.0
	_flush()


func _is_outline() -> bool:
	return tool == Tool.BRUSH and not brush.is_empty() and bool(brush.get("outline", false)) and not edit_mask


func _ol_disc(d: int) -> Image:
	if not _ol_discs.has(d):
		if _ol_discs.size() > 60:
			_ol_discs.clear()
		_ol_discs[d] = CtBrushes._ink_stamp([], d, 1.0, 0.98)
	return _ol_discs[d]


var _ol_done := 0


func _outline_update() -> void:
	var total := _ol_pts.size()
	if total <= _ol_done:
		return
	if current == null or _clip_src == null or _clip_src.get_size() != current.image.get_size():
		_ol_done = total
		return
	var l := current
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	var rmax := 1.0
	for i in range(_ol_done, total):
		var e: Array = _ol_pts[i]
		mn = mn.min(e[0])
		mx = mx.max(e[0])
		rmax = maxf(rmax, float(e[1]))
	_ol_done = total
	var pad := Vector2(rmax + 3.0, rmax + 3.0)
	var rc := Rect2i(Vector2i((mn - pad).floor()), Vector2i((mx - mn + pad * 2.0).ceil())).intersection(Rect2i(Vector2i.ZERO, l.image.get_size()))
	if not rc.has_area():
		return
	var ia := Image.create(rc.size.x, rc.size.y, false, Image.FORMAT_RGBA8)
	var ib := Image.create(rc.size.x, rc.size.y, false, Image.FORMAT_RGBA8)
	var wr := float(brush.get("outline_w", 0.15))
	var rcf := Rect2(rc)
	for k in range(total - 1, -1, -1):
		var e: Array = _ol_pts[k]
		var r: float = e[1]
		var c: Vector2 = e[0]
		if c.x + r + 1.0 < rcf.position.x or c.y + r + 1.0 < rcf.position.y or c.x - r - 1.0 > rcf.end.x or c.y - r - 1.0 > rcf.end.y:
			continue
		var d := maxi(2, int(round(r * 2.0)))
		var tr := maxf(1.5, d * wr)
		var cc := c - Vector2(rc.position)
		var da := _ol_disc(d)
		ia.blend_rect(da, Rect2i(Vector2i.ZERO, da.get_size()), Vector2i((cc - Vector2(d, d) * 0.5).round()))
		var di := int(d - 2.0 * tr)
		if di >= 2:
			var db := _ol_disc(di)
			ib.blend_rect(db, Rect2i(Vector2i.ZERO, db.get_size()), Vector2i((cc - Vector2(di, di) * 0.5).round()))
	var ad := ia.get_data()
	var bd := ib.get_data()
	var cr := int(color.r * 255.0 + 0.5)
	var cg := int(color.g * 255.0 + 0.5)
	var cb := int(color.b * 255.0 + 0.5)
	var op := clampf(brush_opacity * float(brush.get("paint_op", 1.0)), 0.0, 1.0)
	var od := PackedByteArray()
	od.resize(ad.size())
	for i in ad.size() / 4:
		var o := i * 4
		od[o] = cr
		od[o + 1] = cg
		od[o + 2] = cb
		od[o + 3] = int(ad[o + 3] * (255 - bd[o + 3]) / 255.0 * op)
	l.image.blit_rect(_clip_src, rc, rc.position)
	l.image.blend_rect(Image.create_from_data(rc.size.x, rc.size.y, false, Image.FORMAT_RGBA8, od), Rect2i(Vector2i.ZERO, rc.size), rc.position)
	if sel.active and not edit_mask:
		sel.clip(l.image, _clip_src, rc)


func _outline_finish() -> void:
	if _ol_pts.is_empty():
		return
	_outline_update()
	_ol_pts.clear()
	_ol_done = 0
	_flush()


func _stamp_plain() -> bool:
	if brush.is_empty():
		return true
	if _is_outline():
		return false
	if brush.has("fx") and (float(brush.get("j_pos", 0.0)) > 0.0 or float(brush.get("j_angle", 0.0)) > 0.0 or absf(float(brush.get("aspect", 0.0))) > 0.0 or absf(float(brush.get("init_angle", 0.0))) > 0.0):
		return false
	return float(brush.get("scatter", 0.0)) <= 0.0 and float(brush.get("j_size", 0.0)) <= 0.0 and float(brush.get("j_op", 0.0)) <= 0.0


var _gs_cache := {}


func _gpu_stamp_tex(se: float, round_only := false) -> Texture2D:
	var d := maxi(1, int(ceil(se)))
	var tier := 8
	while tier < d and tier < 512:
		tier *= 2
	var shaped := not round_only and not brush.is_empty() and not (brush["shape"] as Array).is_empty()
	var key := ""
	var fi := 0
	var frames: Array = []
	if shaped:
		frames = brush["shape"]
		var n := frames.size()
		if n > 1:
			fi = int(round(wrapf(_ang, 0.0, TAU) / TAU * n)) % n
		key = "S|%s|%d|%d" % [brush["id"], fi, tier]
	else:
		key = "R|%d|%.2f" % [tier, _hard()]
	if _gs_cache.has(key):
		return _gs_cache[key]
	if _gs_cache.size() > 200:
		_gs_cache.clear()
	var od := PackedByteArray()
	if shaped:
		var src: Image = (frames[fi] as Image).duplicate()
		src.convert(Image.FORMAT_RGBA8)
		src.resize(tier, tier, Image.INTERPOLATE_LANCZOS if src.get_width() > tier else Image.INTERPOLATE_BILINEAR)
		od = src.get_data()
		for i in range(0, od.size(), 4):
			od[i] = 255
			od[i + 1] = 255
			od[i + 2] = 255
	else:
		od.resize(tier * tier * 4)
		od.fill(255)
		var half := tier / 2
		var r := tier * 0.5
		var fh := minf(_hard(), 1.0 - 1.2 / maxf(r, 1.2))
		var inv := 1.0 / maxf(1.0 - fh, 0.0001)
		var ir := 1.0 / r
		for y in half:
			var dy := y + 0.5 - r
			for x in half:
				var dx := x + 0.5 - r
				var t := sqrt(dx * dx + dy * dy) * ir
				var a := 0.0
				if t <= fh:
					a = 1.0
				elif t < 1.0:
					a = (1.0 - t) * inv
				var ab := int(a * 255.0 + 0.5)
				var x2 := tier - 1 - x
				var y2 := tier - 1 - y
				od[(y * tier + x) * 4 + 3] = ab
				od[(y * tier + x2) * 4 + 3] = ab
				od[(y2 * tier + x) * 4 + 3] = ab
				od[(y2 * tier + x2) * 4 + 3] = ab
	var tex := ImageTexture.create_from_image(Image.create_from_data(tier, tier, false, Image.FORMAT_RGBA8, od))
	_gs_cache[key] = tex
	return tex


var _carry := 0.0


func _walk_to(to: Vector2) -> void:
	var t0 := Time.get_ticks_usec()
	var se := eff_size()
	var spacing := maxf(1.0, se * _sp_ratio(se))
	var dist := _last.distance_to(to)
	var cap_sp := minf(dist / (28.0 if _ov_mode else 48.0), se * 0.4)
	if cap_sp > spacing:
		spacing = cap_sp
	if _fx():
		spacing *= 1.0 + float(brush.get("j_spacing", 0.0)) * randf()
	if dist < 0.0001:
		return
	var dirv := (to - _last) / dist
	var first := spacing - _carry
	if first > dist:
		return
	var n := 1 + int((dist - first) / spacing)
	_carry = dist - first - float(n - 1) * spacing
	_dir = dirv
	_stroke_n += n
	_stroke_dist += float(n) * spacing
	if not brush.is_empty() and brush["follow"] and dist > 1.0:
		_ang = (to - _last).angle()
	var erasing := tool == Tool.ERASER
	if _gpu and not edit_mask and ((tool == Tool.BRUSH and _stamp_plain()) or erasing):
		var dd := float(maxi(1, int(ceil(se))))
		var hv := Vector2(dd, dd) * 0.5
		var pts := PackedVector2Array()
		pts.resize(n)
		for i in n:
			pts[i] = _last + dirv * (first + float(i) * spacing) - hv
		var mod := Color(1, 1, 1, brush_opacity) if erasing else Color(color.r, color.g, color.b, _op())
		_gpu_node.batches.append([_gpu_stamp_tex(se, erasing), pts, mod, dd])
		var bf := Rect2(_last, Vector2.ZERO).expand(to).grow(dd * 0.5 + 2.0)
		var sr := Rect2i(Vector2i(bf.position.floor()), Vector2i(bf.size.ceil()))
		_gpu_bb = sr if not _gpu_bb_set else _gpu_bb.merge(sr)
		_gpu_bb_set = true
		if _sym_active():
			for k in _sym_count():
				var pts2 := PackedVector2Array()
				pts2.resize(n)
				for i in n:
					pts2[i] = _sym_pt(_last + dirv * (first + float(i) * spacing), k) - hv
				_gpu_node.batches.append([_gpu_stamp_tex(se, erasing), pts2, mod, dd])
				var bf2 := Rect2(_sym_pt(_last, k), Vector2.ZERO).expand(_sym_pt(to, k)).grow(dd * 0.5 + 2.0)
				_gpu_bb = _gpu_bb.merge(Rect2i(Vector2i(bf2.position.floor()), Vector2i(bf2.size.ceil())))
		_last = to
		pf_walk += Time.get_ticks_usec() - t0
		return
	var origin := _last
	for i in n:
		_stamp(origin + dirv * (first + float(i) * spacing))
	_last = to
	pf_walk += Time.get_ticks_usec() - t0


func _quant_pressure(p: float) -> float:
	if not _pressure_on():
		return 1.0
	if p <= 0.0:
		return _pf_s if (_drawing and _pf_s >= 0.0) else 1.0
	var x := pow(clampf(p, 0.0, 1.0), clampf(float(CtSettings.g("pen_curve")), 0.3, 3.0))
	if _pf_s < 0.0 or not _drawing:
		_pf_s = x
	else:
		_pf_s = lerpf(_pf_s, x, 0.6)
	return _pf_s


func _pen_live() -> bool:
	return _pen and Time.get_ticks_msec() - _pen_ms < 8000


func _pen_palm() -> bool:
	return _pen_live() and bool(CtSettings.g("pen_palm"))


func _pressure_on() -> bool:
	return bool(CtSettings.g("pressure")) or CtPad.manual_pressure() or ((bool(CtSettings.g("pen_auto")) or CtPad.pen_detected()) and _pen_live())


func _pen_feed(mm: InputEventMouseMotion) -> void:
	var now := Time.get_ticks_msec()
	_pen_inv = mm.pen_inverted
	if mm.pen_inverted:
		_pen_inv_ms = now
	if mm.pen_inverted or mm.tilt != Vector2.ZERO:
		_pen = true
		_pen_ms = now
		CtPad.note_pen(mm)
	elif not OS.has_feature("mobile") and mm.pressure > 0.0 and mm.pressure < 1.0:
		_pen = true
		_pen_ms = now
		CtPad.note_pen(mm)


func eff_size() -> float:
	var s := _eff_size_raw()
	if _gpu or not _drawing or s < 8.0:
		return s
	return exp(roundf(log(s) / 0.02) * 0.02)


func _eff_size_raw() -> float:
	if not brush.is_empty():
		var js := float(brush.get("j_size", 0.0))
		var pf := pow(_pf, float(brush.get("pc_size", 1.0)))
		return maxf(1.0, brush_size * lerpf(1.0 - clampf(float(brush["p_size"]), 0.0, 1.0) * 0.8, 1.0, pf) * (1.0 - js * _jr_s) * _fade_f("thick"))
	return maxf(1.0, brush_size * lerpf(0.2, 1.0, _pf))


func _hard() -> float:
	if not brush.is_empty() and float(brush["hardness"]) >= 0.0:
		var hb := float(brush["hardness"])
		if brush.has("fx"):
			hb *= 1.0 - clampf(float(brush.get("blur_deg", 0.0)), 0.0, 1.0) * 0.9
		return hb
	return brush_hardness


func _ramp() -> float:
	if brush_op_start >= 0.999 and brush_op_end >= 0.999:
		return 1.0
	return lerpf(brush_op_start, brush_op_end, clampf(_stroke_dist / maxf(60.0, brush_size * 10.0), 0.0, 1.0))


func _op() -> float:
	if brush.is_empty():
		return brush_opacity * _ramp()
	var a := _ramp() * brush_opacity * float(brush.get("flow", 1.0)) * (1.0 - float(brush.get("j_op", 0.0)) * _jr_o) * lerpf(1.0 - clampf(float(brush["p_opacity"]), 0.0, 1.0) * 0.7, 1.0, pow(_pf, float(brush.get("pc_op", 1.0)))) * float(brush.get("pat_op", 1.0)) * _fade_f("op")
	var se := eff_size()
	var k := clampf(maxf(1.0, se * _sp_ratio(se)) / se, 0.01, 1.0)
	return 1.0 - pow(1.0 - clampf(a, 0.0, 1.0), k)


func _shape_stamp() -> Image:
	var frames: Array = brush["shape"]
	var n := frames.size()
	var fi := 0
	if n > 1:
		fi = int(round(wrapf(_ang, 0.0, TAU) / TAU * n)) % n
	var d := maxi(2, int(ceil(eff_size())))
	var op := _op()
	var rot := 0.0
	var asp := 0.0
	if brush.has("fx"):
		rot = deg_to_rad(float(brush.get("init_angle", 0.0)))
		asp = float(brush.get("aspect", 0.0))
		var ja := float(brush.get("j_angle", 0.0))
		if ja > 0.0:
			rot += snappedf(randf() * ja * TAU, PI / 12.0)
		if n == 1 and bool(brush.get("follow", false)):
			rot += snappedf(_ang, PI / 24.0)
	var use_x := (absf(rot) > 0.01 or absf(asp) > 0.01) and d <= 256
	var key := "S|%s|%d|%d|%.3f|%s|%.2f|%.2f" % [brush["id"], fi, d, op, color.to_html(), rot if use_x else 0.0, asp if use_x else 0.0]
	if _stamp_cache.has(key):
		_stamp_img = _stamp_cache[key]
		return _stamp_img
	if _stamp_cache.size() > 160:
		_stamp_cache.clear()
	var src: Image = (frames[fi] as Image).duplicate()
	if use_x:
		src = CtBrushes.xform(src, d, rot, asp)
	else:
		src.resize(d, d, Image.INTERPOLATE_LANCZOS if src.get_width() > d else Image.INTERPOLATE_BILINEAR)
	var sd := src.get_data()
	var od := PackedByteArray()
	od.resize(d * d * 4)
	var cr := int(color.r * 255.0 + 0.5)
	var cg := int(color.g * 255.0 + 0.5)
	var cb := int(color.b * 255.0 + 0.5)
	for i in d * d:
		var o := i * 4
		od[o] = cr
		od[o + 1] = cg
		od[o + 2] = cb
		od[o + 3] = int(sd[o + 3] * op)
	_stamp_img = Image.create_from_data(d, d, false, Image.FORMAT_RGBA8, od)
	_stamp_cache[key] = _stamp_img
	return _stamp_img


var _grain_key := ""
var _grain_img: Image


const GRAIN_GPU_CODE := """shader_type canvas_item;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform float tile_px = 512.0;
uniform float depth = 1.0;
uniform float bright = 0.0;
uniform float contrast = 1.0;
uniform bool inv = false;
varying vec2 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	float v = texture(grain, wpos / tile_px).r;
	if (inv) v = 1.0 - v;
	v = clamp((v - 0.5) * contrast + 0.5 + bright, 0.0, 1.0);
	COLOR.a *= mix(1.0, v, depth);
}
"""
var _grain_mats := {}


func _grain_gpu_material() -> ShaderMaterial:
	if brush.is_empty() or String(brush.get("grain", "")) == "":
		return null
	var key := "%s|%s|%s|%s|%s|%s|%s" % [brush["id"], brush["grain"], brush.get("grain_scale", 1.0), brush.get("grain_depth", 1.0), brush.get("grain_bright", 0.0), brush.get("grain_contrast", 0.0), brush.get("grain_inv", false)]
	if _grain_mats.has(key):
		return _grain_mats[key]
	var tex := load("res://assets/brushes/grains/%s.png" % brush["grain"]) as Texture2D
	if tex == null:
		return null
	if _grain_mats.size() > 24:
		_grain_mats.clear()
	var sh := Shader.new()
	sh.code = GRAIN_GPU_CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("grain", tex)
	m.set_shader_parameter("tile_px", float(clampi(int(512.0 * float(brush.get("grain_scale", 1.0))), 16, 2048)))
	m.set_shader_parameter("depth", float(brush.get("grain_depth", 1.0)))
	m.set_shader_parameter("bright", float(brush.get("grain_bright", 0.0)))
	m.set_shader_parameter("contrast", 1.0 + float(brush.get("grain_contrast", 0.0)) * 2.0)
	m.set_shader_parameter("inv", bool(brush.get("grain_inv", false)))
	_grain_mats[key] = m
	return m


func _grain_mask() -> Image:
	if brush.is_empty() or String(brush.get("grain", "")) == "":
		return null
	if int(doc_size.x) * int(doc_size.y) > 16000000:
		return null
	var scale := float(brush.get("grain_scale", 1.0))
	var key := "%s|%d|%d|%.2f" % [brush["id"], doc_size.x, doc_size.y, scale]
	if key == _grain_key:
		return _grain_img
	_grain_key = key
	_grain_img = null
	var tex := load("res://assets/brushes/grains/%s.png" % brush["grain"]) as Texture2D
	if tex == null:
		return null
	var g := tex.get_image()
	g.convert(Image.FORMAT_L8)
	g.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	g.convert(Image.FORMAT_RGBA8)
	var d := g.get_data()
	var depth := float(brush.get("grain_depth", 1.0))
	var br := float(brush.get("grain_bright", 0.0))
	var ct := 1.0 + float(brush.get("grain_contrast", 0.0)) * 2.0
	var inv := bool(brush.get("grain_inv", false))
	for i in range(0, d.size(), 4):
		var v := d[i] / 255.0
		if inv:
			v = 1.0 - v
		v = clampf((v - 0.5) * ct + 0.5 + br, 0.0, 1.0)
		d[i] = 255
		d[i + 1] = 255
		d[i + 2] = 255
		d[i + 3] = int(lerpf(1.0, v, depth) * 255.0)
	var tile := Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, d)
	var tp := clampi(int(512.0 * scale), 16, 2048)
	if tp != 512:
		tile.resize(tp, tp, Image.INTERPOLATE_BILINEAR)
	var out := Image.create(doc_size.x, doc_size.y, false, Image.FORMAT_RGBA8)
	for ty in range(0, doc_size.y, tp):
		for tx in range(0, doc_size.x, tp):
			out.blit_rect(tile, Rect2i(0, 0, tp, tp), Vector2i(tx, ty))
	_grain_img = out
	return out


func _apply_grain(s: Image, pos: Vector2i, gm: Image) -> Image:
	var sr := Rect2i(pos, s.get_size()).intersection(Rect2i(Vector2i.ZERO, gm.get_size()))
	var out := Image.create(s.get_width(), s.get_height(), false, Image.FORMAT_RGBA8)
	if not sr.has_area():
		return out
	var m := Image.create(s.get_width(), s.get_height(), false, Image.FORMAT_RGBA8)
	m.blit_rect(gm, sr, sr.position - pos)
	out.blend_rect_mask(s, m, Rect2i(Vector2i.ZERO, s.get_size()), Vector2i.ZERO)
	return out


func _blit_locked(img: Image, s: Image, pos: Vector2i) -> void:
	var rc := Rect2i(pos, s.get_size()).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if not rc.has_area():
		return
	var orig := img.get_region(rc)
	var tmp := orig.duplicate() as Image
	tmp.blend_rect(s, Rect2i(rc.position - pos, rc.size), Vector2i.ZERO)
	img.blit_rect_mask(tmp, orig, Rect2i(Vector2i.ZERO, rc.size), rc.position)


func _get_stamp() -> Image:
	if not brush.is_empty() and not (brush["shape"] as Array).is_empty():
		return _shape_stamp()
	var d := maxi(1, int(ceil(eff_size())))
	var hd := _hard()
	var opv := _op()
	if _stamp_img != null and _stamp_key == _sk_key and d == _sk_d and hd == _sk_h and opv == _sk_o and color == _sk_c:
		return _stamp_img
	var key := "R|%d|%.2f|%.2f|%s" % [d, _hard(), _op(), color.to_html()]
	if key == _stamp_key:
		return _stamp_img
	_stamp_key = key
	_sk_key = key
	_sk_d = d
	_sk_h = hd
	_sk_o = opv
	_sk_c = color
	if _stamp_cache.has(key):
		_stamp_img = _stamp_cache[key]
		return _stamp_img
	if _stamp_cache.size() > 160:
		_stamp_cache.clear()
	var od := PackedByteArray()
	od.resize(d * d * 4)
	var r := d * 0.5
	var cr := int(color.r * 255.0 + 0.5)
	var cg := int(color.g * 255.0 + 0.5)
	var cb := int(color.b * 255.0 + 0.5)
	var op := _op()
	var fh := minf(hd, 1.0 - 1.2 / maxf(r, 1.2))
	var inv := 1.0 / maxf(1.0 - fh, 0.0001)
	var ir := 1.0 / r
	for y in d:
		var dy := (y + 0.5 - r)
		var o := y * d * 4
		for x in d:
			var dx := (x + 0.5 - r)
			var t := sqrt(dx * dx + dy * dy) * ir
			var a := 0.0
			if t <= fh:
				a = op
			elif t < 1.0:
				a = (1.0 - t) * inv * op
			od[o] = cr
			od[o + 1] = cg
			od[o + 2] = cb
			od[o + 3] = int(clampf(a, 0.0, 1.0) * 255.0 + 0.5)
			o += 4
	_stamp_img = Image.create_from_data(d, d, false, Image.FORMAT_RGBA8, od)
	_stamp_cache[key] = _stamp_img
	return _stamp_img


func _falloff(t: float, r := 0.0) -> float:
	if t >= 1.0:
		return 0.0
	var h := _hard()
	if r > 0.0:
		h = minf(h, 1.0 - 1.2 / maxf(r, 1.2))
	if t <= h:
		return 1.0
	return clampf((1.0 - t) / (1.0 - h), 0.0, 1.0)


func _sp_ratio(se: float) -> float:
	var base := float(brush["spacing"]) if not brush.is_empty() else 0.12
	var boost := clampf(se / 80.0, 1.0, 2.0)
	return maxf(base * brush_jarak, minf(base * brush_jarak * boost, 0.16))


func _stamp(p: Vector2) -> void:
	var l := current
	if not brush.is_empty():
		_jr_s = snappedf(randf(), 0.2)
		_jr_o = snappedf(randf(), 0.25)
		var sc := float(brush.get("scatter", 0.0))
		if sc > 0.0:
			p += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * sc * eff_size() * 0.5
		var jp := float(brush.get("j_pos", 0.0))
		if jp > 0.0:
			var jv := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
			if bool(brush.get("j_pos_v", false)):
				jv.x = 0.0
			p += jv * jp * eff_size() * 0.5
	var r := eff_size() * 0.5
	if _is_outline():
		_ol_pts.append([p, r])
	else:
		_stamp_inner(l, p, r)
	if sel.active and not edit_mask and _clip_src != null:
		var m := int(ceil(r)) + 3
		sel.clip(l.image, _clip_src, Rect2i(Vector2i(p) - Vector2i(m, m), Vector2i(m * 2, m * 2)))
		if _sym_active():
			for k in _sym_count():
				sel.clip(l.image, _clip_src, Rect2i(Vector2i(_sym_pt(p, k)) - Vector2i(m, m), Vector2i(m * 2, m * 2)))


func _sym_active() -> bool:
	return sym_mode > 0 and (tool == Tool.BRUSH or tool == Tool.ERASER) and current != null and not current.is_vector


func _sym_count() -> int:
	match sym_mode:
		1, 2:
			return 1
		3:
			return 3
		4:
			return maxi(sym_n - 1, 0)
	return 0


func _sym_pt(p: Vector2, k: int) -> Vector2:
	var c := Vector2(doc_size) * 0.5
	match sym_mode:
		1:
			return Vector2(2.0 * c.x - p.x, p.y)
		2:
			return Vector2(p.x, 2.0 * c.y - p.y)
		3:
			if k == 0:
				return Vector2(2.0 * c.x - p.x, p.y)
			if k == 1:
				return Vector2(p.x, 2.0 * c.y - p.y)
			return Vector2(2.0 * c.x - p.x, 2.0 * c.y - p.y)
		4:
			return c + (p - c).rotated(TAU * float(k + 1) / float(sym_n))
	return p


func _stamp_inner(l: CtLayer, p: Vector2, r: float) -> void:
	_stamp_inner0(l, p, r)
	if _sym_active():
		for k in _sym_count():
			_stamp_inner0(l, _sym_pt(p, k), r)


func _stamp_inner0(l: CtLayer, p: Vector2, r: float) -> void:
	if edit_mask and l.mask != null:
		_paint_fast(l.mask, p, r, 1 if tool == Tool.BRUSH else 2)
	elif (tool == Tool.BRUSH or tool == Tool.ERASER) and _gpu:
		var erasing := tool == Tool.ERASER
		var se := r * 2.0
		var dd := float(maxi(1, int(ceil(se))))
		var gp := (p - Vector2(dd, dd) * 0.5).round()
		var mod := Color(1, 1, 1, brush_opacity) if erasing else Color(color.r, color.g, color.b, _op())
		_gpu_node.batches.append([_gpu_stamp_tex(se, erasing), PackedVector2Array([gp]), mod, dd])
		var sr := Rect2i(Vector2i(gp), Vector2i(int(dd), int(dd)))
		_gpu_bb = sr if not _gpu_bb_set else _gpu_bb.merge(sr)
		_gpu_bb_set = true
	elif tool == Tool.BRUSH:
		var shaped := not brush.is_empty() and not (brush["shape"] as Array).is_empty()
		if l.alpha_lock and not shaped:
			_paint_fast(l.image, p, r, 0)
		elif brush.is_empty() and r <= 2.5 and not l.alpha_lock:
			_blend_round(l.image, p, r)
		else:
			var s := _get_stamp()
			var pos := Vector2i((p - Vector2(r, r)).round())
			var gm := _grain_mask()
			if gm != null:
				s = _apply_grain(s, pos, gm)
			if l.alpha_lock:
				_blit_locked(l.image, s, pos)
			else:
				l.image.blend_rect(s, Rect2i(Vector2i.ZERO, s.get_size()), pos)
	elif not l.alpha_lock:
		_paint_fast(l.image, p, r, 3)


func _blend_round(img: Image, p: Vector2, r0: float) -> void:
	var r := maxf(r0, 0.8)
	var x0 := maxi(0, int(floor(p.x - r - 1.0)))
	var y0 := maxi(0, int(floor(p.y - r - 1.0)))
	var x1 := mini(doc_size.x - 1, int(ceil(p.x + r + 1.0)))
	var y1 := mini(doc_size.y - 1, int(ceil(p.y + r + 1.0)))
	var op := _op()
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var a := _falloff(Vector2(x + 0.5, y + 0.5).distance_to(p) / r, r) * op
			if a <= 0.0:
				continue
			var d := img.get_pixel(x, y)
			var oa := a + d.a * (1.0 - a)
			if oa <= 0.0:
				continue
			var k := a / oa
			img.set_pixel(x, y, Color(lerpf(d.r, color.r, k), lerpf(d.g, color.g, k), lerpf(d.b, color.b, k), oa))


var _astamp_cache := {}


func _astamp(r: float) -> Array:
	var d := maxi(1, int(ceil(r * 2.0)))
	var hd := _hard()
	var key := "%d|%.2f|%.2f" % [d, hd, brush_opacity]
	if _astamp_cache.has(key):
		return _astamp_cache[key]
	if _astamp_cache.size() > 96:
		_astamp_cache.clear()
	var rr := d * 0.5
	var fh := minf(hd, 1.0 - 1.2 / maxf(rr, 1.2))
	var inv := 1.0 / maxf(1.0 - fh, 0.0001)
	var ir := 1.0 / rr
	var ab := PackedByteArray()
	ab.resize(d * d)
	for y in d:
		var dy := y + 0.5 - rr
		for x in d:
			var dx := x + 0.5 - rr
			var t := sqrt(dx * dx + dy * dy) * ir
			var a := 0.0
			if t <= fh:
				a = brush_opacity
			elif t < 1.0:
				a = (1.0 - t) * inv * brush_opacity
			ab[y * d + x] = int(clampf(a, 0.0, 1.0) * 255.0 + 0.5)
	var out := [d, ab]
	_astamp_cache[key] = out
	return out


func _paint_fast(img: Image, p: Vector2, r: float, mode: int) -> void:
	var st := _astamp(r)
	var d: int = st[0]
	var ab: PackedByteArray = st[1]
	var pos := Vector2i((p - Vector2(d, d) * 0.5).round())
	var rc := Rect2i(pos, Vector2i(d, d)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if not rc.has_area():
		return
	var reg := img.get_region(rc)
	var data := reg.get_data()
	var w := rc.size.x
	var ox := rc.position.x - pos.x
	var oy := rc.position.y - pos.y
	var cr := int(color.r * 255.0 + 0.5)
	var cg := int(color.g * 255.0 + 0.5)
	var cb := int(color.b * 255.0 + 0.5)
	var tg := 255 if mode == 1 else 0
	if mode == 3:
		for y in rc.size.y:
			var si3 := (y + oy) * d + ox
			var di3 := y * w * 4 + 3
			for x in w:
				var al3 := ab[si3]
				if al3 > 0:
					data[di3] = (data[di3] * (255 - al3) + 127) / 255
				si3 += 1
				di3 += 4
		img.blit_rect(Image.create_from_data(w, rc.size.y, false, Image.FORMAT_RGBA8, data), Rect2i(Vector2i.ZERO, rc.size), rc.position)
		return
	for y in rc.size.y:
		var si := (y + oy) * d + ox
		var di := y * w * 4
		for x in w:
			var al := ab[si]
			if al > 0:
				var ia := 255 - al
				match mode:
					0:
						if data[di + 3] > 0:
							data[di] = (data[di] * ia + cr * al + 127) / 255
							data[di + 1] = (data[di + 1] * ia + cg * al + 127) / 255
							data[di + 2] = (data[di + 2] * ia + cb * al + 127) / 255
					3:
						data[di + 3] = (data[di + 3] * ia + 127) / 255
					_:
						data[di] = (data[di] * ia + tg * al + 127) / 255
						data[di + 1] = (data[di + 1] * ia + tg * al + 127) / 255
						data[di + 2] = (data[di + 2] * ia + tg * al + 127) / 255
						data[di + 3] = (data[di + 3] * ia + tg * al + 127) / 255
			si += 1
			di += 4
	img.blit_rect(Image.create_from_data(w, rc.size.y, false, Image.FORMAT_RGBA8, data), Rect2i(Vector2i.ZERO, rc.size), rc.position)


func _paint_manual(img: Image, p: Vector2, r: float, mode: int) -> void:
	var x0 := maxi(0, int(floor(p.x - r)))
	var y0 := maxi(0, int(floor(p.y - r)))
	var x1 := mini(doc_size.x - 1, int(ceil(p.x + r)))
	var y1 := mini(doc_size.y - 1, int(ceil(p.y + r)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var a := _falloff(Vector2(x + 0.5, y + 0.5).distance_to(p) / r, r) * brush_opacity
			if a <= 0.0:
				continue
			var c := img.get_pixel(x, y)
			match mode:
				0:
					if c.a > 0.0:
						c = c.lerp(Color(color.r, color.g, color.b, c.a), a)
				1:
					c = c.lerp(Color.WHITE, a)
				2:
					c = c.lerp(Color.BLACK, a)
				3:
					c.a *= (1.0 - a)
			img.set_pixel(x, y, c)


var _flush_pending := false
var _last_flush_ms := 0
var _flush_layer: CtLayer
var _flush_mask := false


func _flush() -> void:
	if _ol_done < _ol_pts.size():
		_outline_update()
	painted.emit()
	if _gpu:
		_gpu_dirty = true
		return
	_flush_layer = current
	_flush_mask = edit_mask and current.mask != null
	_flush_pending = true


func _do_flush() -> void:
	_flush_pending = false
	var l := _flush_layer
	if l == null or not is_instance_valid(self):
		return
	var t0 := Time.get_ticks_usec()
	if _flush_mask and l.mask != null and l.mask_texture != null:
		l.mask_texture.update(l.mask)
	elif l.image != null and l.texture != null:
		l.texture.update(l.image)
	_upl_ms = lerpf(_upl_ms, float(Time.get_ticks_usec() - t0) / 1000.0, 0.3)
	_request_render()


func _make_px_entry(l: CtLayer, is_mask: bool, img: Image) -> Dictionary:
	return {"t": "px", "layer": l, "mask": is_mask, "img": img.duplicate()}


func _push(e: Dictionary) -> void:
	_undo.append(e)
	while _undo.size() > _max_undo():
		_undo.pop_front()
	_trim_history(_undo)
	_redo.clear()
	history_changed.emit()


func _begin_change() -> void:
	_push(_snapshot())


func _snapshot() -> Dictionary:
	var state := []
	_ser(root, state)
	return {"t": "st", "state": state, "cur": current, "bg": bg_color, "bgv": bg_visible}


func _ser(g: CtLayer, out: Array) -> void:
	for c in g.children:
		out.append({"l": c, "parent": g, "name": c.name, "visible": c.visible, "opacity": c.opacity,
			"blend": c.blend, "alpha_lock": c.alpha_lock, "locked": c.locked, "clipped": c.clipped,
			"expanded": c.expanded, "is_reference": c.is_reference, "image": c.image,
			"texture": c.texture, "mask": c.mask, "mask_texture": c.mask_texture,
			"is_vector": c.is_vector, "strokes": _vec_copy(c.strokes)})
		if c.is_group:
			_ser(c, out)


func _restore(e: Dictionary) -> void:
	var state: Array = e["state"]
	root.children.clear()
	for s in state:
		(s["l"] as CtLayer).children.clear()
	for s in state:
		var l: CtLayer = s["l"]
		for k in ["name", "visible", "opacity", "blend", "alpha_lock", "locked", "clipped",
				"expanded", "is_reference", "image", "texture", "mask", "mask_texture", "is_vector", "strokes"]:
			l.set(k, s[k])
		l.parent = s["parent"]
		l.parent.children.append(l)
	current = e["cur"]
	bg_color = e["bg"]
	bg_visible = e["bgv"]
	edit_mask = edit_mask and current.mask != null
	_after_struct()


func _px_target(e: Dictionary) -> Image:
	var l: CtLayer = e["layer"]
	return l.mask if e["mask"] else l.image


func _step(from: Array[Dictionary], to: Array[Dictionary]) -> void:
	if from.is_empty() or _gpu_busy or not _bucket_jobs.is_empty():
		return
	_cache_drop()
	var e: Dictionary = from.pop_back()
	var lim := _max_redo() if to == _redo else _max_undo()
	while to.size() >= lim:
		to.pop_front()
	if e["t"] == "px":
		var l: CtLayer = e["layer"]
		to.append(_make_px_entry(l, e["mask"], _px_target(e)))
		_px_target(e).copy_from(_entry_img(e))
		if e["mask"]:
			l.mask_texture.update(l.mask)
		else:
			l.texture.update(l.image)
		_request_render()
	elif e["t"] == "vec":
		var vl: CtLayer = e["layer"]
		to.append({"t": "vec", "layer": vl, "strokes": _vec_copy(vl.strokes)})
		vl.strokes = e["strokes"]
		_vec_rebuild(vl)
		_request_render()
		_bake(vl)
	else:
		to.append(_snapshot())
		_restore(e)
	history_changed.emit()


func undo() -> void:
	if xf != null and xf.active:
		xf.cancel()
		return
	_step(_undo, _redo)


func redo() -> void:
	_step(_redo, _undo)


func mirror_half(dir: String) -> void:
	if not _can_paint():
		return
	var l: CtLayer = current
	var img: Image = l.image
	var w := img.get_width()
	var h := img.get_height()
	var hw := w / 2
	var hh := h / 2
	_push(_make_px_entry(l, false, img))
	var part: Image
	match dir:
		"kanan":
			part = img.get_region(Rect2i(0, 0, hw, h))
			part.flip_x()
			img.blit_rect(part, Rect2i(0, 0, hw, h), Vector2i(w - hw, 0))
		"kiri":
			part = img.get_region(Rect2i(w - hw, 0, hw, h))
			part.flip_x()
			img.blit_rect(part, Rect2i(0, 0, hw, h), Vector2i(0, 0))
		"bawah":
			part = img.get_region(Rect2i(0, 0, w, hh))
			part.flip_y()
			img.blit_rect(part, Rect2i(0, 0, w, hh), Vector2i(0, h - hh))
		"atas":
			part = img.get_region(Rect2i(0, h - hh, w, hh))
			part.flip_y()
			img.blit_rect(part, Rect2i(0, 0, w, hh), Vector2i(0, 0))
	l.texture.update(img)
	_request_render()
	painted.emit()
	history_changed.emit()
	queue_redraw()


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func select_layer(l: CtLayer) -> void:
	current = l
	edit_mask = false
	layers_changed.emit()


func select_mask(l: CtLayer) -> void:
	current = l
	edit_mask = l.mask != null
	layers_changed.emit()


func toggle_pick(l: CtLayer) -> void:
	if picked.has(l):
		picked.erase(l)
	else:
		picked.append(l)
	layers_changed.emit()


func pick_all() -> void:
	picked.clear()
	for r in panel_rows():
		picked.append(r["layer"])
	layers_changed.emit()


func clear_picks() -> void:
	picked.clear()
	layers_changed.emit()


func targets() -> Array[CtLayer]:
	if not picked.is_empty():
		var out: Array[CtLayer] = []
		out.assign(picked)
		return out
	return [current]


func toggle_expand(l: CtLayer) -> void:
	l.expanded = not l.expanded
	_rebuild_scene()
	layers_changed.emit()


func can_clip(l: CtLayer) -> bool:
	if l == null or l.is_group:
		return false
	var fl := flat_layers()
	return fl.find(l) > 0


func set_prop(l: CtLayer, prop: String, v: Variant) -> void:
	if prop == "clipped" and v and not can_clip(l):
		return
	_begin_change()
	l.set(prop, v)
	_refresh_scene()
	layers_changed.emit()


func set_bg_color(c: Color) -> void:
	_begin_change()
	bg_color = c
	_refresh_scene()
	layers_changed.emit()


func set_bg_visible(v: bool) -> void:
	_begin_change()
	bg_visible = v
	_refresh_scene()
	layers_changed.emit()


func begin_change() -> void:
	_begin_change()


func set_opacity_live(l: CtLayer, v: float) -> void:
	l.opacity = v
	_refresh_scene()


func _insert_above(ref: CtLayer, n: CtLayer) -> void:
	if ref.is_group and ref.expanded:
		n.parent = ref
		ref.children.append(n)
	else:
		_insert_sibling_above(ref, n)


func _insert_sibling_above(ref: CtLayer, n: CtLayer) -> void:
	var sib := ref.parent.children
	sib.insert(sib.find(ref) + 1, n)
	n.parent = ref.parent


func _order_index(l: CtLayer) -> int:
	var idx := 0
	for r in panel_rows_all():
		if r == l:
			return idx
		idx += 1
	return idx


func panel_rows_all() -> Array[CtLayer]:
	var out: Array[CtLayer] = []
	_all(root, out)
	return out


func _all(g: CtLayer, out: Array[CtLayer]) -> void:
	for c in g.children:
		out.append(c)
		if c.is_group:
			_all(c, out)


func add_layer() -> void:
	if not layer_room():
		return
	_begin_change()
	var n := CtLayer.new("Lapisan %d" % (flat_layers().size() + 1), false, doc_size, Color(0, 0, 0, 0))
	_insert_above(current, n)
	current = n
	edit_mask = false
	_after_struct()


func add_group() -> void:
	_begin_change()
	var g := CtLayer.new("Folder", true, doc_size, Color.TRANSPARENT)
	_insert_sibling_above(current, g)
	current = g
	_after_struct()


func group_targets() -> void:
	var ts := targets()
	ts.sort_custom(func(a: CtLayer, b: CtLayer): return _order_index(a) < _order_index(b))
	_begin_change()
	var top: CtLayer = ts.back()
	var g := CtLayer.new("Folder", true, doc_size, Color.TRANSPARENT)
	var sib := top.parent.children
	sib.insert(sib.find(top) + 1, g)
	g.parent = top.parent
	for l in ts:
		if l.is_group and _is_inside(g, l):
			continue
		l.parent.children.erase(l)
		l.parent = g
		g.children.append(l)
	current = g
	picked.clear()
	_after_struct()


func _is_inside(node: CtLayer, anc: CtLayer) -> bool:
	var p := node
	while p != null:
		if p == anc:
			return true
		p = p.parent
	return false


func ungroup(g: CtLayer) -> void:
	if not g.is_group:
		return
	_begin_change()
	var p := g.parent
	var i := p.children.find(g)
	p.children.remove_at(i)
	for k in g.children.size():
		var c := g.children[k]
		c.parent = p
		p.children.insert(i + k, c)
	current = g.children[0] if not g.children.is_empty() else p
	g.children.clear()
	_after_struct()


func enter_group_above(l: CtLayer) -> void:
	var sib := l.parent.children
	var i := sib.find(l)
	if i + 1 >= sib.size() or not sib[i + 1].is_group:
		notice.emit("Tidak ada grup tepat di atas lapisan ini.")
		return
	_begin_change()
	var g := sib[i + 1]
	sib.remove_at(i)
	g.children.append(l)
	l.parent = g
	g.expanded = true
	_after_struct()


func leave_group(l: CtLayer) -> void:
	var p := l.parent
	if p == root:
		notice.emit("Lapisan ini tidak ada di dalam grup.")
		return
	_begin_change()
	p.children.erase(l)
	var gp := p.parent
	gp.children.insert(gp.children.find(p) + 1, l)
	l.parent = gp
	_after_struct()


func move_layer_to(l: CtLayer, target: CtLayer, mode: String) -> void:
	if l == target or _is_inside(target, l):
		return
	_begin_change()
	l.parent.children.erase(l)
	if mode == "into" and target.is_group:
		target.children.append(l)
		l.parent = target
		target.expanded = true
	else:
		var sib := target.parent.children
		var i := sib.find(target)
		sib.insert(i + 1 if mode != "below" else i, l)
		l.parent = target.parent
	_after_struct()


func _clone(src: CtLayer) -> CtLayer:
	var c := CtLayer.new(src.name + " salinan", src.is_group, doc_size, Color(0, 0, 0, 0))
	c.copy_props(src)
	c.is_vector = src.is_vector
	c.strokes = _vec_copy(src.strokes)
	if not src.is_group:
		c.image.copy_from(src.image)
		c.texture.update(c.image)
	if src.mask != null:
		c.add_mask(doc_size)
		c.mask.copy_from(src.mask)
		c.mask_texture.update(c.mask)
	for ch in src.children:
		var cc := _clone(ch)
		cc.parent = c
		c.children.append(cc)
	return c


func duplicate_layer(only: CtLayer = null) -> void:
	var ts: Array[CtLayer] = []
	if only != null:
		ts.append(only)
	else:
		ts = targets()
	if not layer_room(ts.size()):
		return
	_begin_change()
	for l in ts:
		var c := _clone(l)
		_insert_sibling_above(l, c)
		current = c
	picked.clear()
	_after_struct()


func _composite_onto(dst: Image, l: CtLayer, opacity: float) -> void:
	var rect := Rect2i(Vector2i.ZERO, doc_size)
	if opacity < 0.999:
		var m := Image.create(doc_size.x, doc_size.y, false, Image.FORMAT_RGBA8)
		m.fill(Color(1, 1, 1, opacity))
		dst.blend_rect_mask(l.image, m, rect, Vector2i.ZERO)
	else:
		dst.blend_rect(l.image, rect, Vector2i.ZERO)


func merge_down(l: CtLayer = null) -> void:
	l = current if l == null else l
	if l.is_group or l.locked:
		notice.emit("Tidak bisa menggabung grup / lapisan terkunci.")
		return
	var sib := l.parent.children
	var i := sib.find(l)
	if i == 0 or sib[i - 1].is_group or sib[i - 1].locked:
		notice.emit("Tidak ada lapisan biasa di bawahnya untuk digabung.")
		return
	if sib[i - 1].is_vector:
		notice.emit("Lapisan di bawahnya vector. Jadikan raster dulu.")
		return
	_begin_change()
	var below := sib[i - 1]
	var img := below.image.duplicate() as Image
	_composite_onto(img, l, l.opacity)
	below.image = img
	below.texture = ImageTexture.create_from_image(img)
	sib.remove_at(i)
	current = below
	_after_struct()


func merge_picked() -> void:
	var ts: Array[CtLayer] = []
	for l in targets():
		if not l.is_group and not l.locked:
			ts.append(l)
	if ts.size() < 2:
		notice.emit("Tandai dua lapisan atau lebih (lapisan biasa, tidak terkunci).")
		return
	ts.sort_custom(func(a: CtLayer, b: CtLayer): return _order_index(a) < _order_index(b))
	if ts[0].is_vector:
		notice.emit("Lapisan terbawah adalah vector. Jadikan raster dulu.")
		return
	_begin_change()
	var base := ts[0]
	var img := base.image.duplicate() as Image
	for k in range(1, ts.size()):
		_composite_onto(img, ts[k], eff_opacity(ts[k]))
		ts[k].parent.children.erase(ts[k])
	base.image = img
	base.texture = ImageTexture.create_from_image(img)
	current = base
	picked.clear()
	_after_struct()


func flatten_group(g: CtLayer) -> void:
	if not g.is_group:
		return
	var inner: Array[CtLayer] = []
	_collect(g, inner)
	_begin_change()
	var n := CtLayer.new(g.name, false, doc_size, Color(0, 0, 0, 0))
	for l in inner:
		if eff_visible(l) and not l.is_reference:
			_composite_onto(n.image, l, eff_opacity(l) / maxf(eff_opacity(g), 0.0001) * g.opacity)
	n.texture.update(n.image)
	n.opacity = 1.0
	var sib := g.parent.children
	var i := sib.find(g)
	sib[i] = n
	n.parent = g.parent
	current = n
	_after_struct()


func delete_layer(only: CtLayer = null) -> void:
	var ts: Array[CtLayer] = []
	if only != null:
		ts.append(only)
	else:
		ts = targets()
	_begin_change()
	var neighbor: CtLayer = null
	for l in ts:
		var p := l.parent
		var i := p.children.find(l)
		p.children.remove_at(i)
		if not p.children.is_empty():
			neighbor = p.children[clampi(i - 1, 0, p.children.size() - 1)]
		elif p != root:
			neighbor = p
	if root.children.is_empty():
		var n := CtLayer.new("Lapisan 1", false, doc_size, Color(0, 0, 0, 0))
		n.parent = root
		root.children.append(n)
		neighbor = n
	if neighbor == null or not _alive(neighbor):
		neighbor = root.children.back()
	if not _alive(current):
		current = neighbor
	picked.clear()
	edit_mask = false
	_after_struct()


func move_layer(dir: int) -> void:
	var sib := current.parent.children
	var i := sib.find(current)
	var j := i + dir
	if j < 0 or j >= sib.size():
		return
	_begin_change()
	sib[i] = sib[j]
	sib[j] = current
	_after_struct()


func clear_layer(l: CtLayer = null) -> void:
	l = current if l == null else l
	if l.is_group or l.locked:
		return
	if l.is_vector:
		_push({"t": "vec", "layer": l, "strokes": _vec_copy(l.strokes)})
		l.strokes = []
		_vec_rebuild(l)
		_request_render()
		_bake(l)
		return
	var m := edit_mask and l.mask != null and l == current
	var img := l.mask if m else l.image
	_push(_make_px_entry(l, m, img))
	img.fill(Color.WHITE if m else Color(0, 0, 0, 0))
	if m:
		l.mask_texture.update(l.mask)
	else:
		l.texture.update(l.image)
	_request_render()


func fill_layer(l: CtLayer = null) -> void:
	l = current if l == null else l
	if l.is_group or l.locked:
		return
	if l.is_vector:
		notice.emit("Layer vector tidak bisa diisi. Jadikan raster dulu.")
		return
	var m := edit_mask and l.mask != null and l == current
	var img := l.mask if m else l.image
	_push(_make_px_entry(l, m, img))
	img.fill(Color.WHITE if m else color)
	if m:
		l.mask_texture.update(l.mask)
	else:
		l.texture.update(l.image)
	_request_render()


func add_mask(l: CtLayer = null) -> void:
	l = current if l == null else l
	if l.is_group or l.mask != null:
		return
	_begin_change()
	l.add_mask(doc_size)
	_after_struct()


func delete_mask(l: CtLayer = null) -> void:
	l = current if l == null else l
	if l.mask == null:
		return
	_begin_change()
	l.mask = null
	l.mask_texture = null
	edit_mask = false
	_after_struct()


func import_image(path: String) -> void:
	var img := CtIO.load_image(path)
	if img == null:
		notice.emit("Gagal membuka gambar.")
		return
	img.convert(Image.FORMAT_RGBA8)
	var s := minf(float(doc_size.x) / img.get_width(), float(doc_size.y) / img.get_height())
	if s < 1.0:
		img.resize(int(img.get_width() * s), int(img.get_height() * s), Image.INTERPOLATE_LANCZOS)
	_begin_change()
	var n := CtLayer.new(path.get_file().get_basename(), false, doc_size, Color(0, 0, 0, 0))
	n.image.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (doc_size - img.get_size()) / 2)
	n.texture.update(n.image)
	_insert_above(current, n)
	current = n
	_after_struct()


func add_image_layer(img: Image, pos: Vector2i, layer_name: String, opacity := 1.0, clipped := false) -> void:
	stop_play()
	_begin_change()
	var n := CtLayer.new(layer_name, false, doc_size, Color(0, 0, 0, 0))
	n.image.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), pos)
	n.texture.update(n.image)
	n.opacity = opacity
	_insert_above(current, n)
	n.clipped = clipped and can_clip(n)
	current = n
	_after_struct()


func render_image() -> Image:
	_cache_drop()
	for l in flat_layers():
		if l.is_reference:
			l.sprite.visible = false
			if l.vnode != null:
				l.vnode.visible = false
	_force_full += 1
	_apply_vk(1)
	_request_render()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp_image()
	_force_full -= 1
	_refresh_scene()
	_update_vk()
	img.convert(Image.FORMAT_RGBA8)
	return img


func export_png() -> String:
	_cache_drop()
	for l in flat_layers():
		if l.is_reference:
			l.sprite.visible = false
	_force_full += 1
	_update_vk()
	_request_render()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := _vp_image()
	_force_full -= 1
	_update_vk()
	_refresh_scene()
	img.convert(Image.FORMAT_RGBA8)
	var fname := "cretsu_%d.png" % int(Time.get_unix_time_from_system())
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), fname, "image/png")
		return CtI18n.t("Diunduh: ") + fname
	var path := CtPaths.auto_export_dir().path_join(fname)
	var err := img.save_png(path)
	if err != OK:
		return "Gagal menyimpan (error %d)" % err
	return CtI18n.t("Tersimpan: ") + path


func frames() -> Array[CtLayer]:
	return root.children


func _frame_of(l: CtLayer) -> CtLayer:
	var p := l
	while p != null and p.parent != root:
		p = p.parent
	return p


func frame_index() -> int:
	var f := _frame_of(current)
	return maxi(0, root.children.find(f))


func _frame_factors() -> Dictionary:
	var out := {}
	if not anim:
		return out
	var fr := root.children
	var cur := play_idx if play_idx >= 0 else frame_index()
	for i in fr.size():
		var d := absi(i - cur)
		var f := 0.0
		if i == cur or (anim_bg and i == 0) or (anim_fg and i == fr.size() - 1):
			f = 1.0
		elif play_idx < 0 and onion_n > 0 and d <= onion_n:
			f = onion_op * (1.0 - float(d - 1) / float(onion_n))
		out[fr[i]] = f
	return out


func set_anim(on: bool) -> void:
	stop_play()
	anim = on
	_refresh_scene()
	anim_changed.emit()


func anim_refresh() -> void:
	_refresh_scene()
	anim_changed.emit()


func select_frame(i: int) -> void:
	if i < 0 or i >= root.children.size():
		return
	var f := root.children[i]
	if _frame_of(current) != f:
		var leaves: Array[CtLayer] = []
		if f.is_group:
			_collect(f, leaves)
		else:
			leaves.append(f)
		if leaves.is_empty():
			return
		current = leaves.back()
		edit_mask = false
	_after_struct()
	anim_changed.emit()


func add_frame() -> void:
	_begin_change()
	var n := CtLayer.new("Frame %d" % (root.children.size() + 1), false, doc_size, Color(0, 0, 0, 0))
	n.parent = root
	root.children.insert(frame_index() + 1, n)
	current = n
	edit_mask = false
	_after_struct()
	anim_changed.emit()


func duplicate_frame() -> void:
	_begin_change()
	var src := root.children[frame_index()]
	var c := _clone(src)
	c.name = src.name
	c.parent = root
	root.children.insert(root.children.find(src) + 1, c)
	var leaves: Array[CtLayer] = []
	if c.is_group:
		_collect(c, leaves)
	else:
		leaves.append(c)
	current = leaves.back() if not leaves.is_empty() else c
	edit_mask = false
	_after_struct()
	anim_changed.emit()


func delete_frame() -> void:
	if root.children.size() <= 1:
		notice.emit("Frame terakhir tidak bisa dihapus.")
		return
	delete_layer(root.children[frame_index()])
	anim_changed.emit()


func move_frame(dir: int) -> void:
	var i := frame_index()
	var j := i + dir
	if j < 0 or j >= root.children.size():
		return
	_begin_change()
	var t := root.children[i]
	root.children[i] = root.children[j]
	root.children[j] = t
	_after_struct()
	anim_changed.emit()


func set_hold(n: int) -> void:
	root.children[frame_index()].hold = clampi(n, 0, 60)
	anim_changed.emit()


func hold_of_current() -> int:
	return root.children[frame_index()].hold


func play_sequence() -> Array[int]:
	var seq: Array[int] = []
	for i in root.children.size():
		for k in 1 + root.children[i].hold:
			seq.append(i)
	if playback == 1 and seq.size() > 2:
		for k in range(seq.size() - 2, 0, -1):
			seq.append(seq[k])
	return seq


func play() -> void:
	if playing or not anim:
		return
	_play_seq = play_sequence()
	if _play_seq.size() < 2:
		notice.emit("Tambah frame dulu untuk memutar animasi.")
		return
	playing = true
	_play_t = 0.0
	_play_step = -1
	_tick_play(0.0)
	anim_changed.emit()


func stop_play() -> void:
	if not playing and play_idx < 0:
		return
	playing = false
	play_idx = -1
	if root != null:
		_refresh_scene()
	anim_changed.emit()


func _tick_play(d: float) -> void:
	_play_t += d
	var step := int(_play_t * fps)
	if step == _play_step:
		return
	_play_step = step
	if step >= _play_seq.size():
		if playback == 2:
			stop_play()
			return
		_play_t = fmod(_play_t, float(_play_seq.size()) / fps)
		step = int(_play_t * fps) % _play_seq.size()
		_play_step = step
	play_idx = _play_seq[step]
	_refresh_scene()
	play_stepped.emit(step)


func frame_thumb(f: CtLayer, width := 96) -> Image:
	var h := maxi(1, int(round(float(width) * doc_size.y / doc_size.x)))
	var out := Image.create(width, h, false, Image.FORMAT_RGBA8)
	out.fill(bg_color if bg_visible else Color(0.9, 0.9, 0.9))
	var leaves: Array[CtLayer] = []
	if f.is_group:
		_collect(f, leaves)
	else:
		leaves.append(f)
	for l in leaves:
		if not eff_visible(l) or l.is_reference:
			continue
		var im := l.image.duplicate() as Image
		im.resize(width, h, Image.INTERPOLATE_BILINEAR)
		var op := eff_opacity(l)
		if op < 0.999:
			var m := Image.create(width, h, false, Image.FORMAT_RGBA8)
			m.fill(Color(1, 1, 1, op))
			out.blend_rect_mask(im, m, Rect2i(0, 0, width, h), Vector2i.ZERO)
		else:
			out.blend_rect(im, Rect2i(0, 0, width, h), Vector2i.ZERO)
	return out


func render_video_frames(seq: Array, sink: Callable) -> void:
	_cache_drop()
	stop_play()
	var done := {}
	_force_full += 1
	_update_vk()
	for idx in seq:
		if done.has(idx):
			continue
		done[idx] = true
		play_idx = idx
		_refresh_scene()
		for l in flat_layers():
			if l.is_reference:
				l.sprite.visible = false
		OS.low_processor_usage_mode = false
		await RenderingServer.frame_post_draw
		var img := _vp_image()
		img.convert(Image.FORMAT_RGBA8)
		await sink.call(idx, img)
	_force_full -= 1
	_update_vk()
	play_idx = -1
	_refresh_scene()


func export_frames(out_dir := "") -> String:
	_cache_drop()
	stop_play()
	var seq := play_sequence()
	for l in flat_layers():
		if l.is_reference:
			l.sprite.visible = false
	var base := "cretsu_anim_%d" % int(Time.get_unix_time_from_system())
	var dir := (out_dir if out_dir != "" else CtPaths.auto_export_dir()).path_join(base)
	if not OS.has_feature("web"):
		DirAccess.make_dir_recursive_absolute(dir)
	_force_full += 1
	_update_vk()
	var web_files: Array = []
	for n in seq.size():
		play_idx = seq[n]
		_refresh_scene()
		for l in flat_layers():
			if l.is_reference:
				l.sprite.visible = false
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := _vp_image()
		img.convert(Image.FORMAT_RGBA8)
		var fname := "%s_%03d.png" % [base, n + 1]
		if OS.has_feature("web"):
			JavaScriptBridge.download_buffer(img.save_png_to_buffer(), fname, "image/png")
		else:
			await CtBusy.run(self, func(): img.save_png(dir + "/" + fname))
	_force_full -= 1
	_update_vk()
	play_idx = -1
	_refresh_scene()
	if OS.has_feature("web"):
		return "%d frame diunduh" % seq.size()
	return "%d frame tersimpan: %s" % [seq.size(), dir]


func _ser_layer(l: CtLayer, lazy := false) -> Dictionary:
	var d := {"name": l.name, "group": l.is_group, "visible": l.visible, "opacity": l.opacity,
		"blend": l.blend, "alpha_lock": l.alpha_lock, "locked": l.locked, "clipped": l.clipped,
		"expanded": l.expanded, "is_reference": l.is_reference, "hold": l.hold, "children": []}
	if l.is_vector:
		d["vec"] = _strokes_to_data(l.strokes)
	if lazy:
		if not l.is_group:
			d["_img"] = snap_image(l.image)
		if l.mask != null:
			d["_mask"] = snap_image(l.mask)
	else:
		if not l.is_group:
			CtLayerPng.pack(l.image, d)
		if l.mask != null:
			d["mask"] = l.mask.save_png_to_buffer()
	for c in l.children:
		d["children"].append(_ser_layer(c, lazy))
	return d


static func snap_image(img: Image) -> Image:
	if img == null:
		return null
	return Image.create_from_data(img.get_width(), img.get_height(), img.has_mipmaps(), img.get_format(), img.get_data())


func serialize(lazy := false) -> Dictionary:
	var cur_path: Array = []
	var p := current
	while p != null and p != root:
		cur_path.push_front(p.parent.children.find(p))
		p = p.parent
	return {"v": 1, "size": [doc_size.x, doc_size.y], "bg": bg_color.to_html(true), "bgv": bg_visible,
		"anim": anim, "fps": fps, "onion_n": onion_n, "onion_op": onion_op, "playback": playback,
		"anim_bg": anim_bg, "anim_fg": anim_fg, "audio": _ser_audio(), "tracks": tracks.duplicate(true), "cur": cur_path, "root": _ser_layer(root, lazy)}


func _de_layer(d: Dictionary, parent: CtLayer) -> CtLayer:
	var l := CtLayer.new(d["name"], d["group"], doc_size, Color(0, 0, 0, 0))
	for k in ["visible", "opacity", "blend", "alpha_lock", "locked", "clipped", "expanded", "is_reference", "hold"]:
		if d.has(k):
			l.set(k, d[k])
	if d.has("vec"):
		l.is_vector = true
		l.strokes = _strokes_from_data(d["vec"])
	if not l.is_group and d.has("png"):
		var im := CtLayerPng.unpack(d, doc_size)
		if im != null:
			l.image = im
			l.texture = ImageTexture.create_from_image(im)
	if d.has("mask"):
		var m := Image.new()
		if m.load_png_from_buffer(d["mask"]) == OK:
			m.convert(Image.FORMAT_RGBA8)
			l.mask = m
			l.mask_texture = ImageTexture.create_from_image(m)
	l.parent = parent
	for c in d["children"]:
		l.children.append(_de_layer(c, l))
	return l


func add_audio(clip_name: String, ext: String, data: PackedByteArray) -> void:
	var i := frame_index()
	audio.append({"name": clip_name, "ext": ext, "data": data, "frame": i, "vol": 1.0, "at": root.children[i]})
	history_changed.emit()


func remove_audio(clip: Dictionary) -> void:
	audio.erase(clip)
	history_changed.emit()


func audio_frame(clip: Dictionary) -> int:
	var i := root.children.find(clip.get("at"))
	if i >= 0:
		clip["frame"] = i
	return clampi(int(clip["frame"]), 0, root.children.size() - 1)


func set_audio_frame(clip: Dictionary, i: int) -> void:
	clip["frame"] = clampi(i, 0, root.children.size() - 1)
	clip["at"] = root.children[clip["frame"]]
	clip.erase("t")
	history_changed.emit()


func _ser_audio() -> Array:
	var out: Array = []
	for clip in audio:
		out.append({"name": clip["name"], "ext": clip["ext"], "data": clip["data"], "frame": audio_frame(clip), "vol": clip["vol"]})
		if clip.has("t"):
			out.back()["t"] = clip["t"]
	return out


func _reset_edit_tools() -> void:
	if xf != null:
		xf.active = false
	if sel != null:
		sel.img = null
		sel.clear()


func free_caches() -> void:
	_undo.clear()
	_redo.clear()
	_gs_cache.clear()


func load_document(d: Dictionary) -> void:
	free_caches()
	_reset_edit_tools()
	stop_play()
	var sz: Array = d["size"]
	doc_size = Vector2i(sz[0], sz[1])
	_vp.size = doc_size
	_rg = Rect2i(Vector2i.ZERO, doc_size)
	_vk = 1.0
	_vp.canvas_transform = Transform2D.IDENTITY
	_bg_rect.size = Vector2(doc_size)
	bg_color = Color.html(d.get("bg", "ffffffff"))
	bg_visible = d.get("bgv", true)
	anim = d.get("anim", false)
	fps = d.get("fps", 12)
	onion_n = d.get("onion_n", 2)
	onion_op = d.get("onion_op", 0.4)
	playback = d.get("playback", 0)
	anim_bg = d.get("anim_bg", false)
	anim_fg = d.get("anim_fg", false)
	_undo.clear()
	_redo.clear()
	picked.clear()
	edit_mask = false
	root = _de_layer(d["root"], null)
	if root.children.is_empty():
		var n := CtLayer.new("Lapisan 1", false, doc_size, Color(0, 0, 0, 0))
		n.parent = root
		root.children.append(n)
	var node := root
	for i in d.get("cur", []):
		if i < node.children.size():
			node = node.children[i]
	current = node
	tracks = (d.get("tracks", []) as Array).duplicate(true)
	audio = []
	for a in d.get("audio", []):
		var clip: Dictionary = (a as Dictionary).duplicate()
		clip["at"] = root.children[clampi(int(clip["frame"]), 0, root.children.size() - 1)]
		audio.append(clip)
	if current.is_group:
		var leaves: Array[CtLayer] = []
		_collect(current, leaves)
		current = leaves.back() if not leaves.is_empty() else root.children[0]
	elif current == root:
		current = flat_layers().back()
	_user_view = false
	if size.x > 0:
		fit_view()
	_after_struct()
	history_changed.emit()
	anim_changed.emit()


func cover_image(width := 360) -> Image:
	var f := root.children[0]
	return frame_thumb(f, width) if anim else _flat_thumb(width)


func _flat_thumb(width: int) -> Image:
	return compose_thumb(thumb_job(width))


func thumb_job(width := 360) -> Dictionary:
	var items: Array = []
	for l in flat_layers():
		if eff_visible(l) and not l.is_reference:
			items.append([snap_image(l.image), eff_opacity(l)])
	return {"w": width, "h": maxi(1, int(round(float(width) * doc_size.y / doc_size.x))),
		"bg": bg_color if bg_visible else Color(0.9, 0.9, 0.9), "items": items}


static func compose_thumb(job: Dictionary) -> Image:
	var width: int = job["w"]
	var h: int = job["h"]
	var out := Image.create(width, h, false, Image.FORMAT_RGBA8)
	out.fill(job["bg"])
	for item: Array in job["items"]:
		var op: float = item[1]
		var src: Image = item[0]
		for y in range(0, h, 64):
			var bh := mini(64, h - y)
			var sy := y * src.get_height() / h
			var sh := maxi(1, (y + bh) * src.get_height() / h - sy)
			var im := src.get_region(Rect2i(0, sy, src.get_width(), sh))
			im.resize(width, bh, Image.INTERPOLATE_BILINEAR)
			if op < 0.999:
				var px := im.get_data()
				for i in range(3, px.size(), 4):
					px[i] = int(px[i] * op)
				im = Image.create_from_data(width, bh, false, Image.FORMAT_RGBA8, px)
			out.blend_rect(im, Rect2i(0, 0, width, bh), Vector2i(0, y))
	return out


func flip_canvas(horizontal: bool) -> void:
	if root == null:
		return
	_begin_change()
	for l in flat_layers():
		if l.is_group or l.image == null:
			continue
		var im := l.image.duplicate() as Image
		if horizontal:
			im.flip_x()
		else:
			im.flip_y()
		l.image = im
		l.texture = ImageTexture.create_from_image(im)
		if l.mask != null:
			var m := l.mask.duplicate() as Image
			if horizontal:
				m.flip_x()
			else:
				m.flip_y()
			l.mask = m
			l.mask_texture = ImageTexture.create_from_image(m)
	_after_struct()
	_rebuild_scene()
	painted.emit()


var _vec_mode := ""
var _vec_idx := -1
var _vec_prev := Vector2.ZERO
var _vec_layer: CtLayer


func add_vector_layer() -> void:
	_begin_change()
	var n := CtLayer.new("Vector %d" % (flat_layers().size() + 1), false, doc_size, Color(0, 0, 0, 0))
	n.is_vector = true
	_insert_above(current, n)
	current = n
	edit_mask = false
	_after_struct()


func rasterize_vector(l: CtLayer) -> void:
	if l == null or not l.is_vector:
		return
	_begin_change()
	l.is_vector = false
	l.strokes = []
	_after_struct()


func _vp_image() -> Image:
	var im := _vp.get_texture().get_image()
	if im.get_size() != doc_size:
		im.resize(doc_size.x, doc_size.y, Image.INTERPOLATE_BILINEAR)
	return im


func _vis_doc_rect() -> Rect2:
	if _gesture or view_rot != 0.0:
		var mid := to_doc(size * 0.5)
		var rad := size.length() * 0.5 / zoom
		return Rect2(mid - Vector2(rad, rad), Vector2(rad, rad) * 2.0)
	var p0 := to_doc(Vector2.ZERO)
	var r := Rect2(p0, Vector2.ZERO)
	for c in [Vector2(size.x, 0), size, Vector2(0, size.y)]:
		r = r.expand(to_doc(c))
	return r


func _lod_k() -> float:
	if _force_full > 0:
		return 1.0
	var pz := zoom * CtSettings.ui_factor()
	if _has_vec:
		var k := 1.0 if pz <= 1.0 else (2.0 if pz <= 2.0 else 4.0)
		if CtPerf.level() == 0 or CtPerf.tier() == 1:
			k = minf(k, 2.0)
		if CtPerf.tier() == 2:
			k = 1.0
		return k
	var low := CtPerf.tier() > 0
	if not low and doc_size.x * doc_size.y < 1500000:
		return 1.0
	if pz <= 0.25:
		return 0.25
	if pz <= 0.5:
		return 0.5
	if low and pz <= 0.75:
		return 0.75
	return 1.0


func _rg_exposed() -> bool:
	if _force_full > 0 or _rg.size == doc_size or size.x <= 1.0 or size.y <= 1.0:
		return false
	var vis := _vis_doc_rect().intersection(Rect2(Vector2.ZERO, Vector2(doc_size)))
	return vis.has_area() and not Rect2(_rg).encloses(vis)


func _update_vk() -> void:
	var full := Rect2i(Vector2i.ZERO, doc_size)
	var want := _lod_k()
	if _gesture:
		want = minf(want, _vk)
	var rg := full
	if _force_full == 0 and size.x > 1.0 and size.y > 1.0:
		var vis := _vis_doc_rect().intersection(Rect2(full))
		if not vis.has_area():
			return
		var pad := maxf(96.0, maxf(vis.size.x, vis.size.y) * 0.3)
		var g := vis.grow(pad).intersection(Rect2(full))
		var t := RG_TILE
		var x0 := int(floor(g.position.x / t)) * t
		var y0 := int(floor(g.position.y / t)) * t
		var x1 := mini(doc_size.x, int(ceil(g.end.x / t)) * t)
		var y1 := mini(doc_size.y, int(ceil(g.end.y / t)) * t)
		var cand := Rect2i(x0, y0, maxi(1, x1 - x0), maxi(1, y1 - y0))
		var cand_ok := cand.get_area() < int(full.get_area() * 0.7)
		if _gesture and Rect2(_rg).encloses(vis) and want == _vk:
			return
		if Rect2(_rg).encloses(vis) and want == _vk:
			if _rg == full and not cand_ok:
				return
			if _rg != full and cand_ok and _rg.get_area() <= int(cand.get_area() * 2.2):
				return
		if cand_ok:
			rg = cand
	while want > 1.0 and maxf(rg.size.x, rg.size.y) * want > 8192.0:
		want *= 0.5
	_apply_vk(want, rg)


func _apply_vk(k: float, rg := Rect2i()) -> void:
	if _vp == null:
		return
	if rg.size == Vector2i.ZERO:
		rg = Rect2i(Vector2i.ZERO, doc_size)
	var sz := Vector2i((Vector2(rg.size) * k).ceil())
	sz = Vector2i(maxi(1, sz.x), maxi(1, sz.y))
	if is_equal_approx(k, _vk) and rg == _rg and _vp.size == sz:
		return
	_vk = k
	_rg = rg
	_vp.size = sz
	_vp.canvas_transform = Transform2D(Vector2(k, 0), Vector2(0, k), -Vector2(rg.position) * k)
	_request_render()
	_request_render.call_deferred()


func _vec_copy(src: Array) -> Array:
	var out: Array = []
	for s in src:
		out.append({"pts": (s["pts"] as PackedVector2Array).duplicate(), "col": s["col"], "w": s["w"]})
	return out


func _strokes_to_data(src: Array) -> Array:
	var out: Array = []
	for s in src:
		var f: Array = []
		for p in (s["pts"] as PackedVector2Array):
			f.append(p.x)
			f.append(p.y)
		out.append({"p": f, "c": (s["col"] as Color).to_html(true), "w": s["w"]})
	return out


func _strokes_from_data(data: Array) -> Array:
	var out: Array = []
	for d in data:
		var pts := PackedVector2Array()
		var f: Array = d["p"]
		for i in range(0, f.size() - 1, 2):
			pts.append(Vector2(f[i], f[i + 1]))
		out.append({"pts": pts, "col": Color.html(String(d["c"])), "w": float(d["w"])})
	return out


func _vec_line(s: Dictionary) -> Line2D:
	var ln := Line2D.new()
	ln.points = s["pts"]
	ln.width = s["w"]
	ln.default_color = s["col"]
	ln.joint_mode = Line2D.LINE_JOINT_ROUND
	ln.begin_cap_mode = Line2D.LINE_CAP_ROUND
	ln.end_cap_mode = Line2D.LINE_CAP_ROUND
	ln.antialiased = true
	return ln


func _vec_rebuild(l: CtLayer) -> void:
	if l.vnode == null:
		l.vnode = Node2D.new()
	for c in l.vnode.get_children():
		l.vnode.remove_child(c)
		c.queue_free()
	for s in l.strokes:
		l.vnode.add_child(_vec_line(s))


func _bake(l: CtLayer) -> void:
	if l == null or l.vnode == null or not is_inside_tree():
		return
	var sv := SubViewport.new()
	sv.size = doc_size
	sv.transparent_bg = true
	sv.disable_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	var copy := l.vnode.duplicate() as Node2D
	copy.visible = true
	copy.modulate = Color.WHITE
	sv.add_child(copy)
	add_child(sv)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	sv.queue_free()
	if img == null or not l.is_vector:
		return
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() == doc_size and l.image != null:
		l.image.copy_from(img)
		l.texture.update(l.image)


func _vec_begin(p: Vector2) -> void:
	if not _can_paint():
		return
	if edit_mask:
		notice.emit("Layer vector tidak punya mask.")
		return
	var l := current
	var q := to_doc(p)
	_vec_layer = l
	_push({"t": "vec", "layer": l, "strokes": _vec_copy(l.strokes)})
	_drawing = true
	_vec_prev = q
	if l.vnode == null:
		_vec_rebuild(l)
	if tool == Tool.BRUSH:
		_vec_mode = "draw"
		var c := color
		c.a = brush_opacity
		var s := {"pts": PackedVector2Array([q, q + Vector2(0.01, 0.0)]), "col": c, "w": maxf(1.0, brush_size)}
		l.strokes.append(s)
		l.vnode.add_child(_vec_line(s))
		_stab.begin(q)
	elif tool == Tool.ERASER:
		_vec_mode = "erase"
		_vec_erase(q)
	else:
		_vec_mode = "move"
		_vec_idx = _vec_hit(l, q)
	_request_render()


func _vec_move(p: Vector2) -> void:
	var l := _vec_layer
	if l == null:
		return
	var q := to_doc(p)
	if _vec_mode == "draw":
		_stab.configure(int(CtSettings.g("stab_mode")) if bool(CtSettings.g("stab_on")) else 0, float(CtSettings.g("smoothing")), bool(CtSettings.g("stab_curve")), zoom)
		_vec_add_points(l, _stab.push(q))
	elif _vec_mode == "erase":
		_vec_erase(q)
	elif _vec_mode == "move":
		var d := q - _vec_prev
		_vec_prev = q
		if _vec_idx >= 0:
			_vec_shift(l, _vec_idx, d)
		else:
			for i in l.strokes.size():
				_vec_shift(l, i, d)
	_request_render()


func _vec_add_points(l: CtLayer, pts: PackedVector2Array) -> void:
	if l.strokes.is_empty() or pts.is_empty():
		return
	var s: Dictionary = l.strokes.back()
	var a: PackedVector2Array = s["pts"]
	for pt in pts:
		a.append(pt)
	s["pts"] = a
	var ln := l.vnode.get_child(l.vnode.get_child_count() - 1) as Line2D
	if ln != null:
		ln.points = a


func _vec_shift(l: CtLayer, i: int, d: Vector2) -> void:
	var a: PackedVector2Array = l.strokes[i]["pts"]
	for k in a.size():
		a[k] += d
	l.strokes[i]["pts"] = a
	var ln := l.vnode.get_child(i) as Line2D
	if ln != null:
		ln.points = a


func _vec_near(pts: PackedVector2Array, q: Vector2, r: float) -> bool:
	if pts.size() == 1:
		return pts[0].distance_to(q) <= r
	for i in range(pts.size() - 1):
		if Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1]).distance_to(q) <= r:
			return true
	return false


func _vec_hit(l: CtLayer, q: Vector2) -> int:
	var tol := 14.0 / maxf(zoom, 0.05)
	for i in range(l.strokes.size() - 1, -1, -1):
		var s: Dictionary = l.strokes[i]
		if _vec_near(s["pts"], q, float(s["w"]) * 0.5 + tol):
			return i
	return -1


func _vec_erase(q: Vector2) -> void:
	var l := _vec_layer
	var r := brush_size * 0.5
	var keep: Array = []
	var hit := false
	for s in l.strokes:
		if _vec_near(s["pts"], q, r + float(s["w"]) * 0.5):
			hit = true
		else:
			keep.append(s)
	if hit:
		l.strokes = keep
		_vec_rebuild(l)


func _vec_end() -> void:
	var l := _vec_layer
	if _vec_mode == "draw" and l != null:
		_vec_add_points(l, _stab.finish())
	_vec_mode = ""
	_drawing = false
	_request_render()
	painted.emit()
	history_changed.emit()
	stroke_ended.emit()
	_bake(l)


func _vec_cancel() -> void:
	_vec_mode = ""
	_drawing = false
	if not _undo.is_empty() and _undo.back()["t"] == "vec":
		var e: Dictionary = _undo.pop_back()
		var l: CtLayer = e["layer"]
		l.strokes = e["strokes"]
		_vec_rebuild(l)
		_request_render()
		history_changed.emit()


class StrokeNode extends Node2D:
	var pend: Array = []
	var batches: Array = []

	func has_pending() -> bool:
		return not pend.is_empty() or not batches.is_empty()

	func clear_pending() -> void:
		pend.clear()
		batches.clear()

	func _draw() -> void:
		for e in pend:
			draw_texture(e[1], e[0])
		for b in batches:
			var tex: Texture2D = b[0]
			var mod: Color = b[2]
			var sq := Vector2(float(b[3]), float(b[3]))
			for p in (b[1] as PackedVector2Array):
				draw_texture_rect(tex, Rect2(p, sq), false, mod)
		pend.clear()
		batches.clear()


const UNPREMUL_CODE := """shader_type canvas_item;
render_mode blend_disabled;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(t.a > 0.0001 ? t.rgb / t.a : vec3(0.0), t.a);
}
"""

const ERASE_CODE := """shader_type canvas_item;
uniform sampler2D ers : filter_linear;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = COLOR * vec4(c.rgb, c.a * (1.0 - texture(ers, UV).a));
}
"""
const ERASE_OUT_CODE := """shader_type canvas_item;
render_mode blend_disabled;
uniform sampler2D ers : filter_nearest;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb, c.a * (1.0 - texture(ers, UV).a));
}
"""

var _sk_key := ""
var _sk_d := -1
var _sk_h := 0.0
var _sk_o := 0.0
var _sk_c := Color()
var _gpu := false
var _gpu_dirty := false
var _gpu_busy := false
var _gpu_layer: CtLayer
var _gpu_vp: SubViewport
var _gpu_out: SubViewport
var _gpu_node: StrokeNode
var _gpu_sprite: Sprite2D
var _gpu_tex := {}


func _gpu_ok() -> bool:
	if _gpu_busy or edit_mask or current == null or current.is_vector:
		return false
	if tool != Tool.BRUSH and tool != Tool.ERASER:
		return false
	if current.alpha_lock or sel.active or not bool(CtSettings.g("gpu_brush")):
		return false
	if _is_outline():
		return false
	if current.blend != 0 or current.clipped or current.mask != null:
		return false
	if tool == Tool.ERASER:
		return current.blend == 0 and not current.clipped and current.mask == null and current.sprite != null and current.sprite.material == null
	if String(brush.get("grain", "")) != "" and _grain_gpu_material() == null:
		return false
	return true


func _erase_material() -> ShaderMaterial:
	if _erase_mat == null:
		var sh := Shader.new()
		sh.code = ERASE_CODE
		_erase_mat = ShaderMaterial.new()
		_erase_mat.shader = sh
	_erase_mat.set_shader_parameter("ers", _gpu_vp.get_texture())
	return _erase_mat


func _erase_restore() -> void:
	var l := _gpu_layer
	if l != null and l.sprite != null and is_instance_valid(l.sprite) and l.sprite.material == _erase_mat and _erase_mat != null:
		l.sprite.material = null


func _gpu_make() -> void:
	if _gpu_vp != null:
		return
	_gpu_vp = SubViewport.new()
	_gpu_vp.transparent_bg = true
	_gpu_vp.disable_3d = true
	_gpu_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_gpu_node = StrokeNode.new()
	_gpu_vp.add_child(_gpu_node)
	add_child(_gpu_vp)
	_gpu_out = SubViewport.new()
	_gpu_out.transparent_bg = true
	_gpu_out.disable_3d = true
	_gpu_out.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var tr := TextureRect.new()
	tr.name = "Src"
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.texture = _gpu_vp.get_texture()
	var sh := Shader.new()
	sh.code = UNPREMUL_CODE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	tr.material = mat
	_gpu_out.add_child(tr)
	var er := TextureRect.new()
	er.name = "Ers"
	er.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	er.stretch_mode = TextureRect.STRETCH_SCALE
	er.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	er.visible = false
	var esh := Shader.new()
	esh.code = ERASE_OUT_CODE
	var emat := ShaderMaterial.new()
	emat.shader = esh
	emat.set_shader_parameter("ers", _gpu_vp.get_texture())
	er.material = emat
	_gpu_out.add_child(er)
	add_child(_gpu_out)
	_gpu_sprite = Sprite2D.new()
	_gpu_sprite.centered = false
	_gpu_sprite.texture = _gpu_vp.get_texture()
	var cm := CanvasItemMaterial.new()
	cm.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	_gpu_sprite.material = cm
	_gpu_sprite.visible = false
	_ov = Sprite2D.new()
	_ov.centered = false
	_ov.texture = _gpu_vp.get_texture()
	_ov.material = cm
	_ov.visible = false
	add_child(_ov)


func _ov_eligible() -> bool:
	if current == null or _has_vec or current.is_vector or current.blend != 0 or current.clipped or current.mask != null or edit_mask:
		return false
	var fl := flat_layers()
	var k := fl.find(current)
	if k < 0:
		return false
	for i in range(k + 1, fl.size()):
		var x: CtLayer = fl[i]
		if x.sprite != null and x.sprite.visible:
			return false
	return true


var _gpu_idle_since := 0


func _release_gpu_idle() -> void:
	if _gpu_vp == null or _gpu or _gpu_busy or _drawing or _gpu_vp.size.x <= 16:
		_gpu_idle_since = 0
		return
	var now := Time.get_ticks_msec()
	if _gpu_idle_since == 0:
		_gpu_idle_since = now
	elif now - _gpu_idle_since > (2500 if CtPerf.tier() == 2 else 12000):
		_gpu_vp.size = Vector2i(2, 2)
		_gpu_out.size = Vector2i(2, 2)
		_gpu_tex.clear()


func _gpu_texture(img: Image) -> Texture2D:
	var id := img.get_instance_id()
	if _gpu_tex.has(id):
		return _gpu_tex[id]
	if _gpu_tex.size() > 128:
		_gpu_tex.clear()
	var t := ImageTexture.create_from_image(img)
	_gpu_tex[id] = t
	return t


func _gpu_begin() -> void:
	_gpu_make()
	_gpu = true
	_gpu_dirty = false
	_gpu_layer = current
	if _gpu_vp.size != doc_size:
		_gpu_vp.size = doc_size
		_gpu_out.size = doc_size
		(_gpu_out.get_node("Src") as TextureRect).size = Vector2(doc_size)
	_gpu_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_gpu_node.clear_pending()
	_gpu_node.material = _grain_gpu_material() if tool == Tool.BRUSH else null
	_gpu_bb_set = false
	if _gpu_sprite.get_parent() != null:
		_gpu_sprite.get_parent().remove_child(_gpu_sprite)
	_vp.add_child(_gpu_sprite)
	_vp.move_child(_gpu_sprite, current.sprite.get_index() + 1)
	_gpu_sprite.visible = false
	_gpu_sprite.modulate = Color(1, 1, 1, eff_opacity(current))
	_ov_mode = CtRenderer.stuffler_on() and _ov_eligible()
	_ov.visible = false
	_ov.modulate = Color(1, 1, 1, eff_opacity(current))
	_gpu_erase = tool == Tool.ERASER
	if _gpu_erase:
		_ov_mode = false
		current.sprite.material = _erase_material()


func _gpu_submit() -> void:
	if _gpu_node == null or not _gpu_node.has_pending():
		return
	_gpu_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_gpu_node.queue_redraw()
	if _gpu_erase:
		_request_render()
		return
	if _ov_mode:
		_ov_sync()
		_ov.visible = true
		return
	_gpu_sprite.visible = true
	_request_render()


func _gpu_abort() -> void:
	_erase_restore()
	_gpu_erase = false
	_gpu = false
	_gpu_dirty = false
	if _gpu_node != null:
		_gpu_node.clear_pending()
	if _gpu_sprite != null:
		_gpu_sprite.visible = false
	if _ov != null:
		_ov.visible = false
	_request_render()


func _gpu_capture(rc: Rect2i, erase: bool, l: CtLayer) -> Image:
	_gpu_out.size = rc.size
	var src := _gpu_out.get_node("Src") as TextureRect
	var ers := _gpu_out.get_node("Ers") as TextureRect
	src.visible = not erase
	ers.visible = erase
	var tgt := ers if erase else src
	tgt.size = Vector2(doc_size)
	tgt.position = -Vector2(rc.position)
	if erase and _alive(l):
		ers.texture = l.texture
	_gpu_out.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := _gpu_out.get_texture().get_image()
	if im == null or im.is_empty() or im.get_size() != rc.size:
		return null
	im.convert(Image.FORMAT_RGBA8)
	return im


func _gpu_commit() -> void:
	var l := _gpu_layer
	var erase := _gpu_erase
	_gpu_busy = true
	_gpu = false
	_gpu_dirty = false
	_gpu_submit()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var full := Rect2i(Vector2i.ZERO, doc_size)
	var rc := full
	if _gpu_bb_set:
		rc = _gpu_bb.grow(2).intersection(full)
	if not rc.has_area():
		rc = Rect2i(0, 0, 1, 1)
	var im := await _gpu_capture(rc, erase, l)
	if im == null and rc != full:
		rc = full
		im = await _gpu_capture(rc, erase, l)
	if im != null and _alive(l) and l.image != null and not l.is_vector:
		if erase:
			l.image.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), rc.position)
		else:
			l.image.blend_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), rc.position)
		l.texture.update(l.image)
	elif im == null:
		push_warning("CreTsu: gagal membaca hasil goresan GPU.")
	_erase_restore()
	_gpu_erase = false
	_gpu_sprite.visible = false
	_ov.visible = false
	_request_render()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	_gpu_busy = false
	stroke_ended.emit()
