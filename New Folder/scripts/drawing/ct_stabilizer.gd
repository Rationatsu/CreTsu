class_name CtStabilizer
extends RefCounted

var mode := 1
var amount := 0.2
var curve := true
var zoom := 1.0

var _raw: Array[Vector2] = []
var _s := Vector2.ZERO
var _q := Vector2.ZERO
var _mid := Vector2.ZERO
var _n := 0
var _last_raw := Vector2.ZERO


func configure(p_mode: int, p_amount: float, p_curve: bool, p_zoom: float) -> void:
	mode = p_mode
	amount = clampf(p_amount, 0.0, 1.0)
	curve = p_curve
	zoom = maxf(0.01, p_zoom)


func begin(p: Vector2) -> void:
	_raw.clear()
	_raw.append(p)
	_s = p
	_q = p
	_mid = p
	_n = 0
	_last_raw = p


func push(p: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	_last_raw = p
	if mode == 0 or amount <= 0.001 and mode != 3:
		_s = p
		if curve:
			_emit(p, out)
		else:
			out.append(p)
		return out
	_advance(p)
	_emit(_s, out)
	return out


func finish() -> PackedVector2Array:
	var out := PackedVector2Array()
	if mode == 0 or amount <= 0.001 and mode != 3:
		if not curve:
			return out
	if mode == 1 or mode == 2:
		for i in 24:
			_advance(_last_raw)
			_emit(_s, out)
			if _s.distance_to(_last_raw) < 0.5:
				break
	if not curve or _n == 0:
		return out
	var steps := maxi(1, int(_mid.distance_to(_q) / 2.0))
	for i in range(1, steps + 1):
		out.append(_mid.lerp(_q, float(i) / steps))
	return out


func _advance(p: Vector2) -> void:
	match mode:
		1:
			_s = _s.lerp(p, 1.0 - 0.92 * amount)
		2:
			_raw.append(p)
			var win := 2 + int(amount * 22.0)
			while _raw.size() > win:
				_raw.pop_front()
			var acc := Vector2.ZERO
			var wsum := 0.0
			for i in _raw.size():
				var w := float(i + 1)
				acc += _raw[i] * w
				wsum += w
			_s = acc / wsum
		3:
			var length := amount * 90.0 / zoom
			var d := _s.distance_to(p)
			if d > length:
				_s += (p - _s) / d * (d - length)


func _emit(q: Vector2, out: PackedVector2Array) -> void:
	if not curve:
		out.append(q)
		return
	if _n == 0:
		_q = q
		_mid = q
		_n = 1
		out.append(q)
		return
	var mid := (_q + q) * 0.5
	var steps := maxi(1, int(_mid.distance_to(mid) / 2.0))
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var a := _mid.lerp(_q, t)
		var b := _q.lerp(mid, t)
		out.append(a.lerp(b, t))
	_mid = mid
	_q = q
	_n += 1
