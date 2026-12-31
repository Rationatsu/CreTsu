class_name CtBucket
extends RefCounted

const CH := 128

const REVEAL := """
shader_type canvas_item;
uniform vec4 fillc : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec2 origin;
uniform vec2 sz;
uniform float radius = 0.0;
uniform float soft = 8.0;
void fragment() {
	float m = texture(TEXTURE, UV).r;
	vec2 p = UV * sz - origin;
	float wob = sin(atan(p.y, p.x) * 6.0 + radius * 0.02) * soft * 0.15;
	float k = 1.0 - smoothstep(radius - soft, radius + wob, length(p));
	COLOR = vec4(fillc.rgb, m * k);
}
"""
static var _rev: Shader


class Flood extends RefCounted:
	const CH := 128
	var d: PackedByteArray
	var dd: PackedByteArray
	var multi := false
	var w := 0
	var h := 0
	var tol := 0
	var sr := 0
	var sg := 0
	var sb := 0
	var sa := 0
	var rgb := true
	var cr := 0
	var cg := 0
	var cb := 0
	var work: Image
	var fillc := Color.BLACK
	var pat_chunk := PackedByteArray()
	var pat_row := PackedByteArray()
	var seen := PackedByteArray()
	var longruns: Array = []
	var rowuni := PackedByteArray()
	var stack: Array[Vector2i] = []
	var fringe := PackedInt32Array()
	var runs := PackedInt32Array()
	var bx0 := 0
	var bx1 := -1
	var by0 := 0
	var by1 := -1

	func setup(job: Dictionary) -> void:
		d = job["d"]
		dd = job["dst"]
		multi = job["multi"]
		w = job["w"]
		h = job["h"]
		tol = job["tol"]
		cr = job["cr"]
		cg = job["cg"]
		cb = job["cb"]
		var p: Vector2i = job["p"]
		var so := (p.y * w + p.x) * 4
		sr = d[so]
		sg = d[so + 1]
		sb = d[so + 2]
		sa = d[so + 3]
		rgb = sa >= 8
		work = (job["src"] as Image).duplicate() as Image
		work.convert(Image.FORMAT_RGBA8)
		fillc = Color8(cr, cg, cb, 255)
		pat_row.resize(w * 4)
		var v := sr | (sg << 8) | (sb << 16) | (sa << 24)
		for i in w:
			pat_row.encode_u32(i * 4, v)
		pat_chunk = pat_row.slice(0, CH * 4)
		seen.resize(w * h)
		longruns.resize(h)
		rowuni.resize(h)
		bx0 = w
		bx1 = -1
		by0 = h
		by1 = -1
		stack.append(p)

	func bbox() -> Rect2i:
		return Rect2i(bx0 - 2, by0 - 2, maxi(bx1 - bx0 + 1, 1) + 4, maxi(by1 - by0 + 1, 1) + 4)

	func matches(o: int) -> bool:
		if absi(d[o + 3] - sa) > tol:
			return false
		if not rgb:
			return true
		return absi(d[o] - sr) <= tol and absi(d[o + 1] - sg) <= tol and absi(d[o + 2] - sb) <= tol

	func row_uniform(y: int) -> bool:
		var k := rowuni[y]
		if k == 0:
			k = 1 if d.slice(y * w * 4, (y + 1) * w * 4) == pat_row else 2
			rowuni[y] = k
		return k == 1

	func chunk_uniform(y: int, c: int) -> bool:
		var o := (y * w + c * CH) * 4
		return d.slice(o, o + CH * 4) == pat_chunk

	func visited(y: int, x: int) -> bool:
		if seen[y * w + x] == 1:
			return true
		var lr = longruns[y]
		if lr == null:
			return false
		var a: PackedInt32Array = lr
		for i in range(0, a.size(), 2):
			if x >= a[i] and x <= a[i + 1]:
				return true
		return false

	func mark(y: int, xl: int, xr: int) -> void:
		if xr - xl < 256:
			var row := y * w
			for x in range(xl, xr + 1):
				seen[row + x] = 1
		else:
			var a := PackedInt32Array()
			if longruns[y] != null:
				a = longruns[y]
			a.append(xl)
			a.append(xr)
			longruns[y] = a

	func extend(y: int, x: int) -> Vector2i:
		if row_uniform(y):
			return Vector2i(0, w - 1)
		var xr := x
		while xr + 1 < w:
			var n := xr + 1
			if n % CH == 0 and n + CH <= w and chunk_uniform(y, n / CH):
				xr = n + CH - 1
				continue
			if matches((y * w + n) * 4):
				xr = n
			else:
				break
		var xl := x
		while xl > 0:
			var n := xl - 1
			if (n + 1) % CH == 0 and n - CH + 1 >= 0 and chunk_uniform(y, (n + 1) / CH - 1):
				xl = n - CH + 1
				continue
			if matches((y * w + n) * 4):
				xl = n
			else:
				break
		return Vector2i(xl, xr)

	func scan_neighbor(ny: int, xl: int, xr: int) -> void:
		if row_uniform(ny):
			if not visited(ny, xl):
				stack.append(Vector2i(xl, ny))
			return
		var row := ny * w
		var x := xl
		var inrun := false
		while x <= xr:
			if x % CH == 0 and x + CH - 1 <= xr and chunk_uniform(ny, x / CH):
				if not inrun and not visited(ny, x):
					stack.append(Vector2i(x, ny))
				inrun = true
				x += CH
				continue
			var o := (row + x) * 4
			if matches(o):
				if not inrun and not visited(ny, x):
					stack.append(Vector2i(x, ny))
				inrun = true
			else:
				inrun = false
				if multi or d[o + 3] < 255:
					fringe.append(row + x)
			x += 1

	func run() -> void:
		while not stack.is_empty():
			var s: Vector2i = stack.pop_back()
			var y := s.y
			var x := s.x
			if visited(y, x) or not matches((y * w + x) * 4):
				continue
			var r := extend(y, x)
			var xl := r.x
			var xr := r.y
			mark(y, xl, xr)
			work.fill_rect(Rect2i(xl, y, xr - xl + 1, 1), fillc)
			runs.append(y)
			runs.append(xl)
			runs.append(xr)
			bx0 = mini(bx0, xl)
			bx1 = maxi(bx1, xr)
			by0 = mini(by0, y)
			by1 = maxi(by1, y)
			if xl > 0 and (multi or d[(y * w + xl - 1) * 4 + 3] < 255):
				fringe.append(y * w + xl - 1)
			if xr < w - 1 and (multi or d[(y * w + xr + 1) * 4 + 3] < 255):
				fringe.append(y * w + xr + 1)
			if y > 0:
				scan_neighbor(y - 1, xl, xr)
			if y < h - 1:
				scan_neighbor(y + 1, xl, xr)
		for i in fringe:
			if seen[i] == 2:
				continue
			seen[i] = 2
			var q := i * 4
			var a := dd[q + 3]
			if a >= 255:
				continue
			var af := a / 255.0
			work.set_pixel(i % w, i / w, Color8(int(dd[q] * af + cr * (1.0 - af) + 0.5), int(dd[q + 1] * af + cg * (1.0 - af) + 0.5), int(dd[q + 2] * af + cb * (1.0 - af) + 0.5), 255))


static func fill_at(cv, p: Vector2i) -> void:
	var w: int = cv.doc_size.x
	var h: int = cv.doc_size.y
	if p.x < 0 or p.y < 0 or p.x >= w or p.y >= h or not cv._can_paint():
		return
	if not cv._bucket_jobs.is_empty():
		return
	var l: CtLayer = cv.current
	var src: Image = l.image
	var dst := src.get_data()
	var sample := _sample(cv, l)
	var multi := sample != null
	var d := sample.get_data() if multi else dst
	var col: Color = cv.color
	var cr := int(col.r * 255.0 + 0.5)
	var cg := int(col.g * 255.0 + 0.5)
	var cb := int(col.b * 255.0 + 0.5)
	var so := (p.y * w + p.x) * 4
	if dst[so] == cr and dst[so + 1] == cg and dst[so + 2] == cb and dst[so + 3] == 255:
		return
	cv._push(cv._make_px_entry(l, false, src))
	var job := {
		"d": d, "dst": dst, "multi": multi, "src": src, "w": w, "h": h, "p": p, "cr": cr, "cg": cg, "cb": cb,
		"tol": int(float(CtSettings.g("bucket_tol")) * 255.0),
	}
	var tid := WorkerThreadPool.add_task(CtBucket.compute.bind(job), false, "bucket")
	cv._bucket_jobs.append({"tid": tid, "job": job, "img": src})


static func _sample(cv, cur: CtLayer) -> Image:
	var list: Array = []
	var others := false
	for l in cv.flat_layers():
		if l != cur:
			if l.is_group or l.image == null or l.is_reference or not cv.eff_visible(l) or cv.eff_opacity(l) < 0.05:
				continue
			if cv.anim and cv._frame_of(l) != cv._frame_of(cur):
				continue
			others = true
		list.append(l)
	if not others:
		return null
	var out := Image.create(cv.doc_size.x, cv.doc_size.y, false, Image.FORMAT_RGBA8)
	for l in list:
		out.blend_rect(l.image, Rect2i(Vector2i.ZERO, cv.doc_size), Vector2i.ZERO)
	return out


static func compute(job: Dictionary) -> void:
	var f := Flood.new()
	f.setup(job)
	f.run()
	job["work"] = f.work
	job["runs"] = f.runs
	job["bbox"] = f.bbox()
	job["d"] = PackedByteArray()
	job["dst"] = PackedByteArray()


static func _apply(cv, e: Dictionary) -> void:
	var job: Dictionary = e["job"]
	var src: Image = e["img"]
	if job.has("work"):
		src.copy_from(job["work"])
		job.erase("work")
	if cv.sel.active and not cv._undo.is_empty():
		cv.sel.clip(src, cv._entry_img(cv._undo.back()), Rect2i(0, 0, job["w"], job["h"]))
	cv._flush()
	if cv._flush_pending:
		cv._do_flush()


static func _release(cv, spr: Sprite2D) -> void:
	if not is_instance_valid(cv):
		return
	var t: SceneTree = cv.get_tree()
	if t == null:
		return
	await t.process_frame
	await t.process_frame
	await RenderingServer.frame_post_draw
	if is_instance_valid(spr):
		if is_instance_valid(cv) and cv._fill_ov == spr:
			cv._fill_ov = null
		spr.queue_free()


static func _end(cv, e: Dictionary, spr: Sprite2D) -> void:
	if e.get("ended", false):
		return
	e["ended"] = true
	_apply(cv, e)
	cv._bucket_jobs.erase(e)
	if spr != null:
		_release(cv, spr)


static func skip_anim(cv) -> bool:
	for e in cv._bucket_jobs.duplicate():
		if not e.get("anim", false):
			return false
	for e in cv._bucket_jobs.duplicate():
		var tw: Tween = e.get("tween")
		if tw != null and tw.is_valid():
			tw.kill()
		_end(cv, e, e.get("spr"))
	return cv._bucket_jobs.is_empty()


static func finish(cv, e: Dictionary) -> void:
	WorkerThreadPool.wait_for_task_completion(e["tid"])
	var job: Dictionary = e["job"]
	if cv.sel.active or not job.has("work") or not cv.is_inside_tree() or DisplayServer.get_name() == "headless":
		_apply(cv, e)
		cv._bucket_jobs.erase(e)
		return
	var w: int = job["w"]
	var h: int = job["h"]
	var p: Vector2i = job["p"]
	var bb: Rect2i = job["bbox"]
	var o := Vector2(p) + Vector2(0.5, 0.5)
	var maxd := 1.0
	for c in [Vector2(bb.position), Vector2(bb.end.x, bb.position.y), Vector2(bb.position.x, bb.end.y), Vector2(bb.end)]:
		maxd = maxf(maxd, o.distance_to(c))
	var k := maxi(1, int(ceil(float(maxi(w, h)) / 2048.0)))
	var mw := int(ceil(float(w) / float(k)))
	var mh := int(ceil(float(h) / float(k)))
	var mask := Image.create(mw, mh, false, Image.FORMAT_L8)
	var runs: PackedInt32Array = job["runs"]
	for i in range(0, runs.size(), 3):
		var x0 := runs[i + 1] / k
		var x1 := runs[i + 2] / k
		mask.fill_rect(Rect2i(x0, runs[i] / k, x1 - x0 + 1, 1), Color.WHITE)
	var soft := clampf(maxd * 0.03, 3.0, 24.0)
	if _rev == null:
		_rev = Shader.new()
		_rev.code = REVEAL
	var mat := ShaderMaterial.new()
	mat.shader = _rev
	mat.set_shader_parameter("fillc", Color8(job["cr"], job["cg"], job["cb"], 255))
	mat.set_shader_parameter("origin", o)
	mat.set_shader_parameter("sz", Vector2(w, h))
	mat.set_shader_parameter("soft", soft)
	mat.set_shader_parameter("radius", 0.0)
	var spr := Sprite2D.new()
	spr.centered = false
	spr.texture = ImageTexture.create_from_image(mask)
	spr.set_meta("k", float(k))
	spr.material = mat
	spr.modulate = Color(1, 1, 1, cv.eff_opacity(cv.current))
	cv.add_child(spr)
	cv._fill_ov = spr
	cv._fill_ov_sync()
	var dur := clampf(0.14 + maxd / 4500.0, 0.16, 0.36)
	var tw: Tween = cv.create_tween()
	e["anim"] = true
	e["spr"] = spr
	e["tween"] = tw
	tw.tween_method(func(v: float): mat.set_shader_parameter("radius", v), 0.0, maxd + soft + 4.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _end(cv, e, spr))
