class_name CtPsd
extends RefCounted

const KEYS := ["norm", "mul ", "dark", "norm", "idiv", "lbrn", "dkCl", "lite", "scrn", "div ", "lddg", "lgCl",
	"over", "sLit", "hLit", "vLit", "lLit", "pLit", "hMix", "diff", "smud", "fsub", "fdiv", "hue ", "sat ", "colr", "lum "]
const MAX_SIDE := 4096


static func _b(sp: StreamPeerBuffer, n: int) -> PackedByteArray:
	n = clampi(n, 0, sp.get_size() - sp.get_position())
	return sp.get_data(n)[1]


static func _skip(sp: StreamPeerBuffer) -> void:
	var n := sp.get_u32()
	sp.seek(sp.get_position() + n)


static func _tag(sp: StreamPeerBuffer) -> String:
	return _b(sp, 4).get_string_from_ascii()


static func _chan(sp: StreamPeerBuffer, comp: int, w: int, h: int, length: int, bpp := 1) -> PackedByteArray:
	var n := w * h
	var rw := w * bpp
	var total := n * bpp
	var start := sp.get_position()
	var out := PackedByteArray()
	if comp == 0:
		out = _b(sp, total)
	elif comp == 1:
		var counts := PackedInt32Array()
		for y in h:
			counts.append(sp.get_u16())
		out.resize(total)
		var o := 0
		for y in h:
			var end := sp.get_position() + counts[y]
			var row_end := o + rw
			while sp.get_position() < end and o < row_end:
				var c := sp.get_8()
				if c >= 0:
					var d := _b(sp, c + 1)
					for k in d.size():
						if o < row_end:
							out[o] = d[k]
							o += 1
				elif c != -128:
					var vb := sp.get_u8()
					for k in 1 - c:
						if o < row_end:
							out[o] = vb
							o += 1
			sp.seek(end)
			o = row_end
	elif comp == 2 or comp == 3:
		out = _b(sp, length).decompress(total, FileAccess.COMPRESSION_DEFLATE)
		if comp == 3 and bpp == 1 and out.size() == total:
			for y in h:
				for x in range(1, w):
					out[y * w + x] = (out[y * w + x] + out[y * w + x - 1]) & 255
	if out.size() != total:
		out.resize(total)
	if bpp == 2:
		var o8 := PackedByteArray()
		o8.resize(n)
		for i in n:
			o8[i] = out[i * 2]
		out = o8
	if length >= 0:
		sp.seek(start + length)
	return out


static func _to_image(chs: Dictionary, w: int, h: int) -> Image:
	var n := w * h
	var px := PackedByteArray()
	px.resize(n * 4)
	var r: PackedByteArray = chs.get(0, PackedByteArray())
	var g: PackedByteArray = chs.get(1, PackedByteArray())
	var b: PackedByteArray = chs.get(2, PackedByteArray())
	var a: PackedByteArray = chs.get(-1, PackedByteArray())
	var has_a := a.size() == n
	if r.size() != n or g.size() != n or b.size() != n:
		return Image.create(w, h, false, Image.FORMAT_RGBA8)
	for i in n:
		var o := i * 4
		px[o] = r[i]
		px[o + 1] = g[i]
		px[o + 2] = b[i]
		px[o + 3] = a[i] if has_a else 255
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px)


static func _layer_dict(name: String, group: bool) -> Dictionary:
	return {"name": name, "group": group, "visible": true, "opacity": 1.0, "blend": 0, "alpha_lock": false,
		"locked": false, "clipped": false, "expanded": true, "is_reference": false, "hold": 0, "children": []}


static func read(bytes: PackedByteArray) -> Dictionary:
	var sp := StreamPeerBuffer.new()
	sp.big_endian = true
	sp.data_array = bytes
	if bytes.size() < 30 or _tag(sp) != "8BPS":
		return {"error": "Bukan file PSD."}
	if sp.get_u16() != 1:
		return {"error": "PSB (besar) tidak didukung."}
	sp.seek(12)
	var nch := sp.get_u16()
	var H := sp.get_u32()
	var W := sp.get_u32()
	var depth := sp.get_u16()
	var mode := sp.get_u16()
	if depth != 8 and depth != 16:
		return {"error": "PSD %d-bit tidak didukung (hanya 8/16-bit)." % depth}
	if mode != 3:
		return {"error": "Mode warna PSD harus RGB (bukan CMYK/Grayscale/Indexed). Ubah di aplikasi asal lalu ekspor ulang."}
	if W > MAX_SIDE or H > MAX_SIDE:
		return {"error": "Ukuran PSD %dx%d melebihi batas %d px." % [W, H, MAX_SIDE]}
	var bpp := depth / 8
	_skip(sp)
	_skip(sp)
	var lm_len := sp.get_u32()
	var lm_end := sp.get_position() + lm_len
	var recs: Array = []
	if lm_len > 0:
		var li_len := sp.get_u32()
		var li_end := sp.get_position() + li_len
		var count := absi(sp.get_16())
		for i in count:
			var r := {}
			var top := sp.get_32()
			var left := sp.get_32()
			var bottom := sp.get_32()
			var right := sp.get_32()
			r["rect"] = Rect2i(left, top, right - left, bottom - top)
			var cn := sp.get_u16()
			var chl: Array = []
			for c in cn:
				chl.append([sp.get_16(), sp.get_u32()])
			r["chans"] = chl
			sp.get_data(4)
			var key := _tag(sp)
			r["blend"] = KEYS.find(key) if KEYS.find(key) >= 0 else 0
			r["opacity"] = sp.get_u8() / 255.0
			r["clip"] = sp.get_u8() == 1
			var flags := sp.get_u8()
			r["visible"] = (flags & 2) == 0
			r["lock"] = (flags & 1) != 0
			sp.get_u8()
			var ex_len := sp.get_u32()
			var ex_end := sp.get_position() + ex_len
			_skip(sp)
			_skip(sp)
			var nl := sp.get_u8()
			var name := _b(sp, nl).get_string_from_utf8()
			sp.seek(sp.get_position() + ((4 - (nl + 1) % 4) % 4))
			r["name"] = name
			r["sect"] = 0
			while sp.get_position() + 12 <= ex_end:
				var sig := _tag(sp)
				var k := _tag(sp)
				var bl := sp.get_u32()
				var be := sp.get_position() + bl
				if sig != "8BIM" and sig != "8B64":
					break
				if k == "luni":
					var cnt := sp.get_u32()
					var u := _b(sp, cnt * 2)
					var s := ""
					for j in cnt:
						s += char((u[j * 2] << 8) | u[j * 2 + 1])
					r["name"] = s
				elif k == "lsct":
					r["sect"] = sp.get_u32()
				sp.seek(be)
			sp.seek(ex_end)
			recs.append(r)
		for r in recs:
			var chs := {}
			var rc: Rect2i = r["rect"]
			for c in r["chans"]:
				var id: int = c[0]
				var ln: int = c[1]
				if ln < 2:
					continue
				var comp := sp.get_u16()
				if rc.size.x > 0 and rc.size.y > 0 and (id == 0 or id == 1 or id == 2 or id == -1):
					chs[id] = _chan(sp, comp, rc.size.x, rc.size.y, ln - 2, bpp)
				else:
					sp.seek(sp.get_position() + ln - 2)
			if not chs.is_empty():
				var vis := Rect2i(Vector2i.ZERO, Vector2i(W, H)).intersection(rc)
				if vis.has_area():
					var im0 := _to_image(chs, rc.size.x, rc.size.y)
					var src := Rect2i(vis.position - rc.position, vis.size)
					var part := im0 if src == Rect2i(Vector2i.ZERO, im0.get_size()) else im0.get_region(src)
					var pk := {}
					CtLayerPng.pack(part, pk, vis.position)
					if not pk.has("empty"):
						r["pk"] = pk
		sp.seek(li_end)
	var root := _layer_dict("root", true)
	if recs.is_empty():
		var img := _merged(sp, lm_end, W, H, nch) if bpp == 1 else null
		if img == null:
			return {"error": "PSD tidak berisi gambar yang bisa dibaca."}
		var l := _layer_dict("Gambar", false)
		CtLayerPng.pack(img, l)
		root["children"].append(l)
	else:
		var stack: Array = [[]]
		for r in recs:
			var t: int = r["sect"]
			if t == 3:
				stack.append([])
			elif t == 1 or t == 2:
				var g := _layer_dict(r["name"], true)
				g["children"] = stack.pop_back() if stack.size() > 1 else []
				_props(g, r)
				g["expanded"] = t == 1
				stack.back().append(g)
			else:
				var l := _layer_dict(r["name"], false)
				_props(l, r)
				if not r.has("pk"):
					continue
				l.merge(r["pk"], true)
				r.erase("pk")
				stack.back().append(l)
		while stack.size() > 1:
			var extra: Array = stack.pop_back()
			stack.back().append_array(extra)
		root["children"] = stack[0]
	if root["children"].is_empty():
		return {"error": "PSD kosong."}
	return {"doc": {"v": 1, "size": [W, H], "bg": "00000000", "bgv": false, "anim": false, "fps": 12,
		"onion_n": 2, "onion_op": 0.4, "playback": 0, "anim_bg": false, "anim_fg": false, "cur": [], "root": root}}


static func _props(d: Dictionary, r: Dictionary) -> void:
	d["visible"] = r["visible"]
	d["opacity"] = r["opacity"]
	d["blend"] = r["blend"]
	d["clipped"] = r["clip"]
	d["alpha_lock"] = r["lock"]


static func _merged(sp: StreamPeerBuffer, lm_end: int, W: int, H: int, nch: int) -> Image:
	sp.seek(lm_end)
	if sp.get_position() + 2 > sp.get_size() or nch < 3:
		return null
	var comp := sp.get_u16()
	var chs := {}
	var counts := PackedInt32Array()
	if comp == 1:
		for i in H * nch:
			counts.append(sp.get_u16())
	for c in mini(nch, 4):
		var id := c if c < 3 else -1
		if comp == 0:
			chs[id] = _b(sp, W * H)
		elif comp == 1:
			var n := W * H
			var out := PackedByteArray()
			out.resize(n)
			var o := 0
			for y in H:
				var end := sp.get_position() + counts[c * H + y]
				var row_end := o + W
				while sp.get_position() < end and o < row_end:
					var cc := sp.get_8()
					if cc >= 0:
						var d := _b(sp, cc + 1)
						for k in d.size():
							if o < row_end:
								out[o] = d[k]
								o += 1
					elif cc != -128:
						var vb := sp.get_u8()
						for k in 1 - cc:
							if o < row_end:
								out[o] = vb
								o += 1
				sp.seek(end)
				o = row_end
			chs[id] = out
		else:
			return null
	return _to_image(chs, W, H)


static func _planes(img: Image) -> Array:
	var d := img.get_data()
	var n := d.size() / 4
	var out: Array = []
	for c in 4:
		var p := PackedByteArray()
		p.resize(n)
		for i in n:
			p[i] = d[i * 4 + c]
		out.append(p)
	return out


static func _flat(layer: Dictionary, out: Array) -> void:
	for c in layer["children"]:
		if c["group"]:
			out.append({"k": "div"})
			_flat(c, out)
			out.append({"k": "grp", "l": c})
		else:
			out.append({"k": "lay", "l": c})


static func _block(sp: StreamPeerBuffer, key: String, data: PackedByteArray) -> void:
	while data.size() % 4 != 0:
		data.append(0)
	sp.put_data("8BIM".to_ascii_buffer())
	sp.put_data(key.to_ascii_buffer())
	sp.put_u32(data.size())
	sp.put_data(data)


static func _be32(v: int) -> PackedByteArray:
	return PackedByteArray([(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255])


static func write(doc: Dictionary, composite: Image) -> PackedByteArray:
	var sz: Array = doc["size"]
	var W: int = sz[0]
	var H: int = sz[1]
	var list: Array = []
	_flat(doc["root"], list)
	var recs := StreamPeerBuffer.new()
	var data := StreamPeerBuffer.new()
	for sp in [recs, data]:
		sp.big_endian = true
	for e in list:
		var l: Dictionary = e.get("l", {})
		var kind: String = e["k"]
		var is_lay := kind == "lay"
		var name: String = "</Layer group>" if kind == "div" else l["name"]
		var planes: Array = []
		if is_lay:
			var im := CtLayerPng.unpack(l, Vector2i(W, H))
			if im == null:
				im = Image.create(W, H, false, Image.FORMAT_RGBA8)
			planes = _planes(im)
			recs.put_32(0)
			recs.put_32(0)
			recs.put_32(H)
			recs.put_32(W)
		else:
			for i in 4:
				recs.put_32(0)
		recs.put_u16(4)
		var chan_len := 2 + (W * H if is_lay else 0)
		for id in [0, 1, 2, -1]:
			recs.put_16(id)
			recs.put_u32(chan_len)
		recs.put_data("8BIM".to_ascii_buffer())
		recs.put_data(KEYS[l.get("blend", 0)].to_ascii_buffer() if kind != "div" else "norm".to_ascii_buffer())
		recs.put_u8(int(round(clampf(l.get("opacity", 1.0), 0.0, 1.0) * 255.0)))
		recs.put_u8(1 if l.get("clipped", false) else 0)
		var flags := (0 if l.get("visible", true) else 2) | (1 if l.get("alpha_lock", false) else 0)
		recs.put_u8(flags)
		recs.put_u8(0)
		var ex := StreamPeerBuffer.new()
		ex.big_endian = true
		ex.put_u32(0)
		ex.put_u32(0)
		var ascii := ""
		for ch in name:
			ascii += ch if ch.unicode_at(0) < 128 else "_"
		ascii = ascii.substr(0, 31)
		ex.put_u8(ascii.length())
		ex.put_data(ascii.to_ascii_buffer())
		for p in (4 - (ascii.length() + 1) % 4) % 4:
			ex.put_u8(0)
		var lu := StreamPeerBuffer.new()
		lu.big_endian = true
		lu.put_u32(name.length())
		for ch in name:
			lu.put_u16(ch.unicode_at(0))
		_block(ex, "luni", lu.data_array)
		if kind != "lay":
			var ls := StreamPeerBuffer.new()
			ls.big_endian = true
			ls.put_u32(3 if kind == "div" else (1 if l.get("expanded", true) else 2))
			ls.put_data("8BIM".to_ascii_buffer())
			ls.put_data("pass".to_ascii_buffer())
			_block(ex, "lsct", ls.data_array)
		recs.put_u32(ex.get_size())
		recs.put_data(ex.data_array)
		for i in 4:
			data.put_u16(0)
			if is_lay:
				data.put_data(planes[i])
	var info := StreamPeerBuffer.new()
	info.big_endian = true
	info.put_16(list.size())
	info.put_data(recs.data_array)
	info.put_data(data.data_array)
	if info.get_size() % 2 == 1:
		info.put_u8(0)
	var out := StreamPeerBuffer.new()
	out.big_endian = true
	out.put_data("8BPS".to_ascii_buffer())
	out.put_u16(1)
	for i in 6:
		out.put_u8(0)
	out.put_u16(3)
	out.put_u32(H)
	out.put_u32(W)
	out.put_u16(8)
	out.put_u16(3)
	out.put_u32(0)
	out.put_u32(0)
	out.put_u32(4 + info.get_size() + 4)
	out.put_u32(info.get_size())
	out.put_data(info.data_array)
	out.put_u32(0)
	var flat := Image.create(W, H, false, Image.FORMAT_RGBA8)
	flat.fill(Color.WHITE)
	var cmp := composite.duplicate() as Image
	cmp.convert(Image.FORMAT_RGBA8)
	if cmp.get_size() == Vector2i(W, H):
		flat.blend_rect(cmp, Rect2i(0, 0, W, H), Vector2i.ZERO)
	out.put_u16(0)
	var pl := _planes(flat)
	for i in 3:
		out.put_data(pl[i])
	return out.data_array
