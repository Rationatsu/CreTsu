class_name CtIbis
extends RefCounted

const LB := [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
const LE := [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
const DB := [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
const DE := [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]

var _d: PackedByteArray
var _pos := 0
var _bit := 0
var _out := PackedByteArray()


func _bits(n: int) -> int:
	var v := 0
	for i in n:
		if _pos >= _d.size():
			return v
		v |= ((_d[_pos] >> _bit) & 1) << i
		_bit += 1
		if _bit == 8:
			_bit = 0
			_pos += 1
	return v


func _build(lens: Array) -> Array:
	var count := []
	count.resize(16)
	count.fill(0)
	for l in lens:
		count[l] += 1
	count[0] = 0
	var offs := []
	offs.resize(16)
	offs[1] = 0
	for i in range(1, 15):
		offs[i + 1] = offs[i] + count[i]
	var sym := []
	sym.resize(lens.size())
	for i in lens.size():
		if lens[i] != 0:
			sym[offs[lens[i]]] = i
			offs[lens[i]] += 1
	return [count, sym]


func _dec(h: Array) -> int:
	var code := 0
	var first := 0
	var index := 0
	for l in range(1, 16):
		code |= _bits(1)
		var c: int = h[0][l]
		if code - c < first:
			return h[1][index + (code - first)]
		index += c
		first += c
		first <<= 1
		code <<= 1
	return -1


func _codes(lh: Array, dh: Array) -> bool:
	while true:
		var s := _dec(lh)
		if s < 0:
			return false
		if s < 256:
			_out.append(s)
		elif s == 256:
			return true
		else:
			s -= 257
			if s >= 29:
				return false
			var ln: int = LB[s] + _bits(LE[s])
			var ds := _dec(dh)
			if ds < 0 or ds >= 30:
				return false
			var dist: int = DB[ds] + _bits(DE[ds])
			if dist > _out.size():
				return false
			for i in ln:
				_out.append(_out[_out.size() - dist])
	return false


static func inflate(data: PackedByteArray, start: int) -> PackedByteArray:
	var z := CtIbis.new()
	z._d = data
	z._pos = start
	var last := 0
	while last == 0:
		last = z._bits(1)
		var t := z._bits(2)
		if t == 0:
			if z._bit != 0:
				z._bit = 0
				z._pos += 1
			var n := data[z._pos] | (data[z._pos + 1] << 8)
			z._pos += 4
			z._out.append_array(data.slice(z._pos, z._pos + n))
			z._pos += n
		elif t == 1:
			var l := []
			for i in 288:
				l.append(8 if i < 144 else (9 if i < 256 else (7 if i < 280 else 8)))
			var dl := []
			dl.resize(30)
			dl.fill(5)
			if not z._codes(z._build(l), z._build(dl)):
				return PackedByteArray()
		elif t == 2:
			var nl := z._bits(5) + 257
			var nd := z._bits(5) + 1
			var nc := z._bits(4) + 4
			var order := [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
			var cl := []
			cl.resize(19)
			cl.fill(0)
			for i in nc:
				cl[order[i]] = z._bits(3)
			var ch := z._build(cl)
			var lens := []
			while lens.size() < nl + nd:
				var s := z._dec(ch)
				if s < 0:
					return PackedByteArray()
				if s < 16:
					lens.append(s)
				else:
					var rep := 0
					var val := 0
					if s == 16:
						if lens.is_empty():
							return PackedByteArray()
						val = lens[lens.size() - 1]
						rep = 3 + z._bits(2)
					elif s == 17:
						rep = 3 + z._bits(3)
					else:
						rep = 11 + z._bits(7)
					for i in rep:
						lens.append(val)
			if not z._codes(z._build(lens.slice(0, nl)), z._build(lens.slice(nl, nl + nd))):
				return PackedByteArray()
		else:
			return PackedByteArray()
	return z._out


static func is_ibis(b: PackedByteArray) -> bool:
	return b.size() > 10 and b[0] == 0x49 and b[1] == 0x50 and b[2] == 0x42 and b[3] == 0x5A


static func parse(b: PackedByteArray) -> Dictionary:
	if not is_ibis(b):
		return {"ok": false}
	var raw := inflate(b, 8)
	if raw.size() < 40:
		return {"ok": false}
	var d := CtBrushes.new_from({})
	d["name"] = "ibisPaint (Beta)"
	d["round"] = true
	d["frames"] = 0
	d["spacing"] = 0.05
	d["hardness"] = 0.9
	d["p_size"] = 0.5
	d["p_opacity"] = 0.2
	d["ibis_raw"] = raw.hex_encode()
	return {"ok": true, "raw": raw, "brush": d}
