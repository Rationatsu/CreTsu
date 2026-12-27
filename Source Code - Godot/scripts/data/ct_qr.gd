class_name CtQr
extends RefCounted

const EC := {1: [7, 1, 19, 0, 0], 2: [10, 1, 34, 0, 0], 3: [15, 1, 55, 0, 0], 4: [20, 1, 80, 0, 0], 5: [26, 1, 108, 0, 0],
	6: [18, 2, 68, 0, 0], 7: [20, 2, 78, 0, 0], 8: [24, 2, 97, 0, 0], 9: [30, 2, 116, 0, 0], 10: [18, 2, 68, 2, 69],
	11: [20, 4, 81, 0, 0], 12: [24, 2, 92, 2, 93], 13: [26, 4, 107, 0, 0], 14: [30, 3, 115, 1, 116], 15: [22, 5, 87, 1, 88]}
const EC_M := {1: [10, 1, 16, 0, 0], 2: [16, 1, 28, 0, 0], 3: [26, 1, 44, 0, 0], 4: [18, 2, 32, 0, 0], 5: [24, 2, 43, 0, 0],
	6: [16, 4, 27, 0, 0], 7: [18, 4, 31, 0, 0], 8: [22, 2, 38, 2, 39], 9: [22, 3, 36, 2, 37], 10: [26, 4, 43, 1, 44],
	11: [30, 1, 50, 4, 51], 12: [22, 6, 36, 2, 37], 13: [22, 8, 37, 1, 38], 14: [24, 4, 40, 5, 41], 15: [24, 5, 41, 5, 42]}
const ALIGN := {1: [], 2: [6, 18], 3: [6, 22], 4: [6, 26], 5: [6, 30], 6: [6, 34], 7: [6, 22, 38], 8: [6, 24, 42], 9: [6, 26, 46],
	10: [6, 28, 50], 11: [6, 30, 54], 12: [6, 32, 58], 13: [6, 34, 62], 14: [6, 26, 46, 66], 15: [6, 26, 48, 70]}
static var _exp := PackedInt32Array()
static var _log := PackedInt32Array()


static func _gf() -> void:
	if _exp.size() > 0:
		return
	_exp.resize(512)
	_log.resize(256)
	var x := 1
	for i in 255:
		_exp[i] = x
		_log[x] = i
		x <<= 1
		if x & 0x100:
			x ^= 0x11D
	for i in range(255, 512):
		_exp[i] = _exp[i - 255]


static func _mul(a: int, b: int) -> int:
	if a == 0 or b == 0:
		return 0
	return _exp[_log[a] + _log[b]]


static func _rs(data: Array, n: int) -> Array:
	_gf()
	var gen := [1]
	for i in n:
		var ng := []
		ng.resize(gen.size() + 1)
		ng.fill(0)
		for j in gen.size():
			ng[j] ^= gen[j]
			ng[j + 1] ^= _mul(gen[j], _exp[i])
		gen = ng
	var rem := []
	rem.resize(n)
	rem.fill(0)
	for b in data:
		var f: int = b ^ rem[0]
		rem.pop_front()
		rem.append(0)
		for j in n:
			rem[j] ^= _mul(gen[j + 1], f)
	return rem


static func _caps(v: int) -> int:
	var e: Array = EC[v]
	return e[1] * e[2] + e[3] * e[4]


static func _template(v: int) -> Dictionary:
	var n := v * 4 + 17
	var mod := PackedByteArray()
	var isf := PackedByteArray()
	mod.resize(n * n)
	isf.resize(n * n)
	var put := func(x: int, y: int, dark: bool):
		if x >= 0 and y >= 0 and x < n and y < n:
			mod[y * n + x] = 1 if dark else 0
			isf[y * n + x] = 1
	for i in n:
		put.call(6, i, i % 2 == 0)
		put.call(i, 6, i % 2 == 0)
	for c in [[3, 3], [n - 4, 3], [3, n - 4]]:
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var d := maxi(absi(dx), absi(dy))
				put.call(c[0] + dx, c[1] + dy, d != 2 and d != 4)
	var al: Array = ALIGN[v]
	for i in al.size():
		for j in al.size():
			if (i == 0 and j == 0) or (i == 0 and j == al.size() - 1) or (i == al.size() - 1 and j == 0):
				continue
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					put.call(al[i] + dx, al[j] + dy, maxi(absi(dx), absi(dy)) != 1)
	if v >= 7:
		var rem := v
		for i in 12:
			rem = (rem << 1) ^ ((rem >> 11) * 0x1F25)
		var bits := (v << 12) | rem
		for i in 18:
			var b := ((bits >> i) & 1) == 1
			put.call(n - 11 + i % 3, i / 3, b)
			put.call(i / 3, n - 11 + i % 3, b)
	_format(n, 0, put)
	return {"n": n, "mod": mod, "isf": isf}


static func _format(n: int, mask: int, put: Callable) -> void:
	var data := (1 << 3) | mask
	var rem := data << 10
	for i in range(14, 9, -1):
		if (rem >> i) & 1:
			rem ^= 0x537 << (i - 10)
	var bits := (((data << 10) | rem) ^ 0x5412)
	for i in 6:
		put.call(8, i, ((bits >> i) & 1) == 1)
	put.call(8, 7, ((bits >> 6) & 1) == 1)
	put.call(8, 8, ((bits >> 7) & 1) == 1)
	put.call(7, 8, ((bits >> 8) & 1) == 1)
	for i in range(9, 15):
		put.call(14 - i, 8, ((bits >> i) & 1) == 1)
	for i in 8:
		put.call(n - 1 - i, 8, ((bits >> i) & 1) == 1)
	for i in range(8, 15):
		put.call(8, n - 15 + i, ((bits >> i) & 1) == 1)
	put.call(8, n - 8, true)


static func _positions(n: int, isf: PackedByteArray) -> Array:
	var out := []
	var right := n - 1
	while right >= 1:
		if right == 6:
			right = 5
		for vert in n:
			for j in 2:
				var x := right - j
				var upward := ((right + 1) & 2) == 0
				var y := n - 1 - vert if upward else vert
				if isf[y * n + x] == 0:
					out.append(y * n + x)
		right -= 2
	return out


static func encode(bytes: PackedByteArray) -> Dictionary:
	var v := 0
	for k in range(1, 16):
		if 4 + (8 if k < 10 else 16) + 8 * bytes.size() <= _caps(k) * 8:
			v = k
			break
	if v == 0:
		return {}
	var bits := []
	var add := func(val: int, len: int):
		for i in range(len - 1, -1, -1):
			bits.append((val >> i) & 1)
	add.call(4, 4)
	add.call(bytes.size(), 8 if v < 10 else 16)
	for b in bytes:
		add.call(b, 8)
	var cap := _caps(v) * 8
	for i in mini(4, cap - bits.size()):
		bits.append(0)
	while bits.size() % 8 != 0:
		bits.append(0)
	var cw := []
	for i in range(0, bits.size(), 8):
		var b := 0
		for j in 8:
			b = (b << 1) | bits[i + j]
		cw.append(b)
	var pad := [0xEC, 0x11]
	var pi := 0
	while cw.size() < _caps(v):
		cw.append(pad[pi % 2])
		pi += 1
	var e: Array = EC[v]
	var blocks := []
	var ecs := []
	var pos := 0
	for bi in e[1] + e[3]:
		var len: int = e[2] if bi < e[1] else e[4]
		var blk := cw.slice(pos, pos + len)
		pos += len
		blocks.append(blk)
		ecs.append(_rs(blk, e[0]))
	var final := []
	for i in maxi(e[2], e[4]):
		for blk in blocks:
			if i < blk.size():
				final.append(blk[i])
	for i in e[0]:
		for ec in ecs:
			final.append(ec[i])
	var t := _template(v)
	var n: int = t["n"]
	var mod: PackedByteArray = t["mod"]
	var order := _positions(n, t["isf"])
	for i in order.size():
		var bit := 0
		if i < final.size() * 8:
			bit = (final[i >> 3] >> (7 - (i & 7))) & 1
		var p: int = order[i]
		var x := p % n
		var y := p / n
		if (x + y) % 2 == 0:
			bit ^= 1
		mod[p] = bit
	return {"n": n, "mod": mod}


static func to_image(q: Dictionary, scale := 8, quiet := 4) -> Image:
	var n: int = q["n"]
	var mod: PackedByteArray = q["mod"]
	var s := (n + quiet * 2) * scale
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for y in n:
		for x in n:
			if mod[y * n + x] == 1:
				img.fill_rect(Rect2i((x + quiet) * scale, (y + quiet) * scale, scale, scale), Color.BLACK)
	return img


static func _locate(d: PackedByteArray, w: int, h: int) -> Array:
	for y in h:
		var runs := []
		var x := 0
		while x < w:
			var dk := d[y * w + x] < 128
			var st := x
			while x < w and (d[y * w + x] < 128) == dk:
				x += 1
			runs.append([st, x - st, dk])
		var cands := []
		for i in range(0, runs.size() - 4):
			if not runs[i][2]:
				continue
			var tot := 0
			for k in 5:
				tot += runs[i + k][1]
			var m := tot / 7.0
			if m < 1.0:
				continue
			var ok := absf(runs[i][1] - m) < m * 0.6 and absf(runs[i + 1][1] - m) < m * 0.6 and absf(runs[i + 2][1] - 3.0 * m) < m * 1.2 and absf(runs[i + 3][1] - m) < m * 0.6 and absf(runs[i + 4][1] - m) < m * 0.6
			if ok:
				cands.append([runs[i][0], m])
		if cands.size() >= 2:
			var l: Array = cands[0]
			var r: Array = cands[cands.size() - 1]
			if r[0] - l[0] > 10.0 * l[1]:
				var m: float = l[1]
				var cx := int(l[0] + m * 0.5)
				var y0 := y
				while y0 > 0 and d[(y0 - 1) * w + cx] < 128:
					y0 -= 1
				var bw := int(r[0] + 7.0 * float(r[1])) - int(l[0])
				var n := int(round(bw / m))
				if n >= 21 and n <= 77 and n % 4 == 1:
					var ms := float(bw) / n
					if _finder_ok(d, w, h, l[0], y0, ms) and _finder_ok(d, w, h, l[0] + bw - 7.0 * ms, y0, ms):
						return [int(l[0]), y0, bw, m]
	return []


static func _finder_ok(d: PackedByteArray, w: int, h: int, x0: float, y0: float, ms: float) -> bool:
	for j in 7:
		for i in 7:
			var dist := maxi(absi(i - 3), absi(j - 3))
			var want := dist != 2
			var px := clampi(int(x0 + (i + 0.5) * ms), 0, w - 1)
			var py := clampi(int(y0 + (j + 0.5) * ms), 0, h - 1)
			if (d[py * w + px] < 128) != want:
				return false
	return true


static func decode(img: Image) -> PackedByteArray:
	var im := img.duplicate() as Image
	im.convert(Image.FORMAT_L8)
	var w := im.get_width()
	var h := im.get_height()
	var d := im.get_data()
	var loc := _locate(d, w, h)
	if loc.is_empty():
		return PackedByteArray()
	var x0: int = loc[0]
	var y0: int = loc[1]
	var bw: int = loc[2]
	var m: float = loc[3]
	var n := int(round(bw / m))
	var v := (n - 17) / 4
	if v < 1 or v > 15 or n != v * 4 + 17:
		return PackedByteArray()
	var ms := float(bw) / n
	var grid := PackedByteArray()
	grid.resize(n * n)
	for y in n:
		for x in n:
			var px := int(x0 + (x + 0.5) * ms)
			var py := int(y0 + (y + 0.5) * ms)
			grid[y * n + x] = 1 if d[clampi(py, 0, h - 1) * w + clampi(px, 0, w - 1)] < 128 else 0
	var fb := 0
	for i in 6:
		fb |= grid[i * n + 8] << i
	fb |= grid[7 * n + 8] << 6
	fb |= grid[8 * n + 8] << 7
	fb |= grid[8 * n + 7] << 8
	for i in range(9, 15):
		fb |= grid[8 * n + 14 - i] << i
	fb ^= 0x5412
	var mask := (fb >> 10) & 7
	var lvl := (fb >> 13) & 3
	if lvl != 1 and lvl != 0:
		return PackedByteArray()
	var t := _template(v)
	var order := _positions(n, t["isf"])
	var raw := []
	var cur := 0
	for i in order.size():
		var p: int = order[i]
		var x := p % n
		var y := p / n
		var bit: int = grid[p]
		var flip := false
		match mask:
			0: flip = (x + y) % 2 == 0
			1: flip = y % 2 == 0
			2: flip = x % 3 == 0
			3: flip = (x + y) % 3 == 0
			4: flip = (y / 2 + x / 3) % 2 == 0
			5: flip = (x * y) % 2 + (x * y) % 3 == 0
			6: flip = ((x * y) % 2 + (x * y) % 3) % 2 == 0
			7: flip = ((x + y) % 2 + (x * y) % 3) % 2 == 0
		if flip:
			bit ^= 1
		cur = (cur << 1) | bit
		if i % 8 == 7:
			raw.append(cur)
			cur = 0
	var e: Array = EC[v] if lvl == 1 else EC_M[v]
	var nb: int = e[1] + e[3]
	var blocks := []
	for bi in nb:
		blocks.append([])
	var idx := 0
	for i in maxi(e[2], e[4]):
		for bi in nb:
			var len: int = e[2] if bi < e[1] else e[4]
			if i < len:
				blocks[bi].append(raw[idx])
				idx += 1
	var cw := []
	for b in blocks:
		cw.append_array(b)
	var bits := []
	for c in cw:
		for j in range(7, -1, -1):
			bits.append((c >> j) & 1)
	var rd := func(pos: int, len: int) -> int:
		var r := 0
		for k in len:
			r = (r << 1) | bits[pos + k]
		return r
	if rd.call(0, 4) != 4:
		return PackedByteArray()
	var lb := 8 if v < 10 else 16
	var cnt: int = rd.call(4, lb)
	var out := PackedByteArray()
	for k in cnt:
		out.append(rd.call(4 + lb + k * 8, 8))
	return out
