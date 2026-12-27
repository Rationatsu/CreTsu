class_name CtBplist
extends RefCounted

var _b: PackedByteArray
var _osz := 1
var _rsz := 1
var _offs: Array = []


static func parse(bytes: PackedByteArray) -> Variant:
	var n := bytes.size()
	if n < 40 or bytes.slice(0, 8).get_string_from_ascii() != "bplist00":
		return null
	var p := CtBplist.new()
	p._b = bytes
	p._osz = bytes[n - 26]
	p._rsz = bytes[n - 25]
	var count := p._uint(n - 24, 8)
	var top := p._uint(n - 16, 8)
	var table := p._uint(n - 8, 8)
	for i in count:
		p._offs.append(p._uint(table + i * p._osz, p._osz))
	return p._obj(top)


func _uint(pos: int, size: int) -> int:
	var v := 0
	for i in size:
		v = (v << 8) | _b[pos + i]
	return v


func _count(off: int, lo: int) -> Array:
	if lo != 15:
		return [lo, off + 1]
	var sz := 1 << (_b[off + 1] & 15)
	return [_uint(off + 2, sz), off + 2 + sz]


func _be_float(pos: int, size: int) -> float:
	var r := PackedByteArray()
	for i in size:
		r.append(_b[pos + size - 1 - i])
	return r.decode_float(0) if size == 4 else r.decode_double(0)


func _obj(i: int) -> Variant:
	var off: int = _offs[i]
	var m := _b[off]
	var hi := m >> 4
	var lo := m & 15
	match hi:
		0x0:
			if lo == 8:
				return false
			if lo == 9:
				return true
			return null
		0x1:
			return _uint(off + 1, 1 << lo)
		0x2, 0x3:
			var sz := 1 << lo if hi == 0x2 else 8
			return _be_float(off + 1, sz)
		0x4:
			var c := _count(off, lo)
			return _b.slice(c[1], c[1] + c[0])
		0x5:
			var c := _count(off, lo)
			return _b.slice(c[1], c[1] + c[0]).get_string_from_ascii()
		0x6:
			var c := _count(off, lo)
			var raw := _b.slice(c[1], c[1] + c[0] * 2)
			var s := ""
			for k in c[0]:
				s += String.chr((raw[k * 2] << 8) | raw[k * 2 + 1])
			return s
		0x8:
			return {"__uid": _uint(off + 1, lo + 1)}
		0xA, 0xC:
			var c := _count(off, lo)
			var arr: Array = []
			for k in c[0]:
				arr.append(_obj(_uint(c[1] + k * _rsz, _rsz)))
			return arr
		0xD:
			var c := _count(off, lo)
			var d := {}
			for k in c[0]:
				var key = _obj(_uint(c[1] + k * _rsz, _rsz))
				d[key] = _obj(_uint(c[1] + (c[0] + k) * _rsz, _rsz))
			return d
	return null
