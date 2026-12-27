class_name CtDecode
extends RefCounted

const MIDI_SR := 22050

static func supported(ext: String) -> bool:
	return ext in ["flac", "mid", "midi"]


static func decode(path: String) -> AudioStream:
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 16:
		return null
	match path.get_extension().to_lower():
		"flac":
			return flac(b)
		"mid", "midi":
			return midi(b)
	return null


static func _wav(data: PackedByteArray, rate: int, stereo: bool) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = stereo
	s.data = data
	return s


class Bits:
	var d: PackedByteArray
	var p := 0
	var eof := false

	func _init(data: PackedByteArray, start: int) -> void:
		d = data
		p = start * 8

	func get_bits(n: int) -> int:
		var v := 0
		var need := n
		while need > 0:
			var i := p >> 3
			if i >= d.size():
				eof = true
				return v << need
			var avail := 8 - (p & 7)
			var take := mini(avail, need)
			v = (v << take) | ((d[i] >> (avail - take)) & ((1 << take) - 1))
			p += take
			need -= take
		return v

	func get_signed(n: int) -> int:
		if n == 0:
			return 0
		var v := get_bits(n)
		if v >= (1 << (n - 1)):
			v -= (1 << n)
		return v

	func unary() -> int:
		var q := 0
		while not eof and get_bits(1) == 0:
			q += 1
		return q

	func align() -> void:
		p = (p + 7) & ~7


static func flac(b: PackedByteArray) -> AudioStream:
	if b.slice(0, 4).get_string_from_ascii() != "fLaC":
		return null
	var pos := 4
	var rate := 44100
	var chn := 2
	var bps := 16
	var total := 0
	while pos + 4 <= b.size():
		var hdr := int(b[pos])
		var len := (int(b[pos + 1]) << 16) | (int(b[pos + 2]) << 8) | int(b[pos + 3])
		pos += 4
		if (hdr & 0x7f) == 0 and len >= 34:
			var o := pos + 10
			rate = (int(b[o]) << 12) | (int(b[o + 1]) << 4) | (int(b[o + 2]) >> 4)
			chn = ((int(b[o + 2]) >> 1) & 7) + 1
			bps = (((int(b[o + 2]) & 1) << 4) | (int(b[o + 3]) >> 4)) + 1
			total = ((int(b[o + 3]) & 15) << 32) | (int(b[o + 4]) << 24) | (int(b[o + 5]) << 16) | (int(b[o + 6]) << 8) | int(b[o + 7])
		pos += len
		if (hdr & 0x80) != 0:
			break
	if total <= 0 or chn > 2:
		return null
	var out := PackedByteArray()
	out.resize(total * chn * 2)
	var br := Bits.new(b, pos)
	var written := 0
	var sh := 16 - bps
	while not br.eof and written < total:
		if br.get_bits(14) != 0x3FFE:
			break
		br.get_bits(2)
		var bs_code := br.get_bits(4)
		var sr_code := br.get_bits(4)
		var ca := br.get_bits(4)
		var ss_code := br.get_bits(3)
		br.get_bits(1)
		var first := br.get_bits(8)
		var extra := 0
		if first >= 0xFC:
			extra = 5
		elif first >= 0xF8:
			extra = 4
		elif first >= 0xF0:
			extra = 3
		elif first >= 0xE0:
			extra = 2
		elif first >= 0xC0:
			extra = 1
		for _i in extra:
			br.get_bits(8)
		var bsz := 0
		if bs_code == 1:
			bsz = 192
		elif bs_code >= 2 and bs_code <= 5:
			bsz = 576 << (bs_code - 2)
		elif bs_code == 6:
			bsz = br.get_bits(8) + 1
		elif bs_code == 7:
			bsz = br.get_bits(16) + 1
		elif bs_code >= 8:
			bsz = 256 << (bs_code - 8)
		if sr_code == 12:
			br.get_bits(8)
		elif sr_code == 13 or sr_code == 14:
			br.get_bits(16)
		br.get_bits(8)
		var fb := bps
		match ss_code:
			1: fb = 8
			2: fb = 12
			4: fb = 16
			5: fb = 20
			6: fb = 24
		var nch := ca + 1 if ca < 8 else 2
		var chans: Array = []
		for c in nch:
			var sbps := fb
			if (ca == 8 and c == 1) or (ca == 9 and c == 0) or (ca == 10 and c == 1):
				sbps += 1
			chans.append(_subframe(br, bsz, sbps))
		br.align()
		br.get_bits(16)
		if br.eof:
			break
		if ca == 8:
			var l: PackedInt32Array = chans[0]
			var s: PackedInt32Array = chans[1]
			for i in bsz:
				s[i] = l[i] - s[i]
			chans[1] = s
		elif ca == 9:
			var s2: PackedInt32Array = chans[0]
			var r2: PackedInt32Array = chans[1]
			for i in bsz:
				s2[i] = s2[i] + r2[i]
			chans[0] = s2
		elif ca == 10:
			var m: PackedInt32Array = chans[0]
			var sd: PackedInt32Array = chans[1]
			for i in bsz:
				var mid := (m[i] << 1) | (sd[i] & 1)
				m[i] = (mid + sd[i]) >> 1
				sd[i] = (mid - sd[i]) >> 1
		var n := mini(bsz, total - written)
		var o2 := written * chn * 2
		for i in n:
			for c in chn:
				var v: int = (chans[c] as PackedInt32Array)[i]
				v = (v >> -sh) if sh < 0 else (v << sh)
				out.encode_s16(o2, clampi(v, -32768, 32767))
				o2 += 2
		written += n
	if written == 0:
		return null
	if written < total:
		out.resize(written * chn * 2)
	return _wav(out, rate, chn == 2)


static func _subframe(br: Bits, bsz: int, bps: int) -> PackedInt32Array:
	var res := PackedInt32Array()
	res.resize(bsz)
	br.get_bits(1)
	var type := br.get_bits(6)
	var wasted := 0
	if br.get_bits(1) == 1:
		wasted = br.unary() + 1
	var sb := bps - wasted
	if type == 0:
		var v := br.get_signed(sb)
		res.fill(v)
	elif type == 1:
		for i in bsz:
			res[i] = br.get_signed(sb)
	elif (type >= 8 and type <= 12) or type >= 32:
		var order := type - 8 if type < 32 else type - 31
		for i in order:
			res[i] = br.get_signed(sb)
		var coefs: Array = []
		var shift := 0
		if type < 32:
			match order:
				0: coefs = []
				1: coefs = [1]
				2: coefs = [2, -1]
				3: coefs = [3, -3, 1]
				4: coefs = [4, -6, 4, -1]
		else:
			var prec := br.get_bits(4) + 1
			shift = br.get_signed(5)
			for i in order:
				coefs.append(br.get_signed(prec))
		_residual(br, res, bsz, order)
		for i in range(order, bsz):
			var acc := 0
			for j in order:
				acc += int(coefs[j]) * res[i - 1 - j]
			res[i] = res[i] + ((acc >> shift) if type >= 32 else acc)
	else:
		return res
	if wasted > 0:
		for i in bsz:
			res[i] = res[i] << wasted
	return res


static func _residual(br: Bits, res: PackedInt32Array, bsz: int, order: int) -> void:
	var method := br.get_bits(2)
	var po := br.get_bits(4)
	var pbits := 4 if method == 0 else 5
	var esc := 15 if method == 0 else 31
	var parts := 1 << po
	var idx := order
	for part in parts:
		var cnt := (bsz >> po) - (order if part == 0 else 0)
		var k := br.get_bits(pbits)
		if k == esc:
			var rb := br.get_bits(5)
			for _i in cnt:
				res[idx] = br.get_signed(rb)
				idx += 1
		else:
			for _i in cnt:
				var q := br.unary()
				var v := (q << k) | br.get_bits(k)
				res[idx] = (v >> 1) ^ -(v & 1)
				idx += 1


static func _vlq(b: PackedByteArray, pos: Array) -> int:
	var v := 0
	for _i in 4:
		var x := int(b[pos[0]])
		pos[0] += 1
		v = (v << 7) | (x & 0x7f)
		if (x & 0x80) == 0:
			break
	return v


static func midi(b: PackedByteArray) -> AudioStream:
	if b.slice(0, 4).get_string_from_ascii() != "MThd":
		return null
	var ntr := (int(b[10]) << 8) | int(b[11])
	var div := (int(b[12]) << 8) | int(b[13])
	if div & 0x8000 != 0 or div == 0:
		div = 480
	var pos := [8 + ((int(b[4]) << 24) | (int(b[5]) << 16) | (int(b[6]) << 8) | int(b[7]))]
	var tempos: Array = [[0, 500000]]
	var notes: Array = []
	for _t in ntr:
		if pos[0] + 8 > b.size() or b.slice(pos[0], pos[0] + 4).get_string_from_ascii() != "MTrk":
			break
		var tl := (int(b[pos[0] + 4]) << 24) | (int(b[pos[0] + 5]) << 16) | (int(b[pos[0] + 6]) << 8) | int(b[pos[0] + 7])
		pos[0] += 8
		var end := mini(pos[0] + tl, b.size())
		var tick := 0
		var run := 0
		var prog := PackedInt32Array()
		prog.resize(16)
		var open := {}
		while pos[0] < end:
			tick += _vlq(b, pos)
			if pos[0] >= end:
				break
			var st := int(b[pos[0]])
			if st >= 0x80:
				pos[0] += 1
				if st < 0xF0:
					run = st
			else:
				st = run
			if st == 0xFF:
				var mt := int(b[pos[0]])
				pos[0] += 1
				var ml := _vlq(b, pos)
				if mt == 0x51 and ml == 3:
					tempos.append([tick, (int(b[pos[0]]) << 16) | (int(b[pos[0] + 1]) << 8) | int(b[pos[0] + 2])])
				pos[0] += ml
			elif st == 0xF0 or st == 0xF7:
				pos[0] += _vlq(b, pos)
			else:
				var ch := st & 15
				var hi := st & 0xF0
				var d1 := int(b[pos[0]])
				pos[0] += 1
				var d2 := 0
				if hi != 0xC0 and hi != 0xD0:
					d2 = int(b[pos[0]])
					pos[0] += 1
				if hi == 0xC0:
					prog[ch] = d1
				elif hi == 0x90 and d2 > 0:
					open[ch * 128 + d1] = [tick, d2, prog[ch]]
				elif hi == 0x80 or (hi == 0x90 and d2 == 0):
					var key := ch * 128 + d1
					if open.has(key):
						var o: Array = open[key]
						notes.append([o[0], tick, ch, d1, o[1], o[2]])
						open.erase(key)
		for key in open.keys():
			var o2: Array = open[key]
			notes.append([o2[0], tick, int(key) / 128, int(key) % 128, o2[1], o2[2]])
		pos[0] = end
	if notes.is_empty():
		return null
	tempos.sort_custom(func(x, y): return x[0] < y[0])
	var tt: Array = []
	var sec := 0.0
	var lt := 0
	var lus := 500000
	for t in tempos:
		sec += float(int(t[0]) - lt) * lus / 1000000.0 / div
		tt.append([int(t[0]), sec, int(t[1])])
		lt = int(t[0])
		lus = int(t[1])
	var tosec := func(tk: int) -> float:
		var k := 0
		for i in tt.size():
			if int(tt[i][0]) <= tk:
				k = i
		return float(tt[k][1]) + float(tk - int(tt[k][0])) * float(tt[k][2]) / 1000000.0 / div
	var last := 0.0
	for n in notes:
		n[0] = tosec.call(int(n[0]))
		n[1] = tosec.call(int(n[1]))
		last = maxf(last, float(n[1]))
	last = minf(last, 720.0)
	var total := int((last + 2.5) * MIDI_SR)
	var mix := PackedFloat32Array()
	mix.resize(total)
	var cache := {}
	for n in notes:
		var s0 := int(float(n[0]) * MIDI_SR)
		if s0 >= total:
			continue
		var ch := int(n[2])
		var kind := _kind(int(n[5]), ch)
		var key2 := kind * 128 + int(n[3])
		if not cache.has(key2):
			cache[key2] = _tone(kind, int(n[3]))
		var tone: Array = cache[key2]
		var w: PackedFloat32Array = tone[0]
		var loop: int = tone[1]
		var len := maxi(int((float(n[1]) - float(n[0])) * MIDI_SR), 800) + (1500 if loop > 0 else 0)
		if loop == 0:
			len = mini(len, w.size())
		len = mini(len, total - s0)
		var g := float(n[4]) / 127.0 * (0.5 if kind == 4 else 0.28)
		var rel := mini(1500, len)
		var att := mini(300, len) if loop > 0 else 0
		for i in len:
			var env := g
			if i < att:
				env *= float(i) / att
			if i > len - rel and (loop > 0 or len < w.size()):
				env *= float(len - i) / rel
			mix[s0 + i] += (w[i % loop] if loop > 0 else w[i]) * env
	var peak := 0.001
	for v in mix:
		peak = maxf(peak, absf(v))
	var sc := 30000.0 / peak * 0.95
	var out := PackedByteArray()
	out.resize(total * 2)
	for i in total:
		out.encode_s16(i * 2, clampi(int(mix[i] * sc), -32768, 32767))
	return _wav(out, MIDI_SR, false)


static func _kind(prog: int, ch: int) -> int:
	if ch == 9:
		return 4
	if prog >= 32 and prog <= 39:
		return 1
	if (prog >= 40 and prog <= 55) or (prog >= 88 and prog <= 103):
		return 2
	if prog >= 56 and prog <= 87:
		return 3
	return 0


static func _tone(kind: int, note: int) -> Array:
	var sr := float(MIDI_SR)
	var w := PackedFloat32Array()
	if kind == 4:
		var n := int(sr * 0.35)
		w.resize(n)
		var ph := 0.0
		for i in n:
			var t := float(i) / sr
			var v := 0.0
			if note == 35 or note == 36:
				ph += TAU * (50.0 + 110.0 * exp(-t * 28.0)) / sr
				v = sin(ph) * exp(-t * 12.0)
			elif note == 38 or note == 40:
				v = (randf() * 2.0 - 1.0) * exp(-t * 18.0) * 0.8 + sin(TAU * 190.0 * t) * exp(-t * 25.0) * 0.5
			elif note == 42 or note == 44:
				v = (randf() * 2.0 - 1.0) * exp(-t * 70.0) * 0.5
			elif note == 46 or note == 49 or note == 51 or note == 57:
				v = (randf() * 2.0 - 1.0) * exp(-t * 9.0) * 0.4
			else:
				ph += TAU * (90.0 + float(note) * 2.0) / sr
				v = sin(ph) * exp(-t * 14.0) + (randf() * 2.0 - 1.0) * exp(-t * 40.0) * 0.2
			w[i] = v
		return [w, 0]
	var f := 440.0 * pow(2.0, float(note - 69) / 12.0)
	if kind == 0 or kind == 1:
		var n2 := int(sr * (2.0 if kind == 0 else 1.6))
		w.resize(n2)
		var dec := 3.2 if kind == 0 else 2.2
		for i in n2:
			var t2 := float(i) / sr
			var p := TAU * f * t2
			var v2 := sin(p) + 0.45 * sin(2.0 * p) * exp(-t2 * 2.0) + 0.2 * sin(3.0 * p) * exp(-t2 * 4.0)
			w[i] = v2 * exp(-t2 * dec) * minf(t2 * 400.0, 1.0)
		return [w, 0]
	var cyc := maxi(1, int(round(f * 0.25)))
	var l := maxi(int(round(float(cyc) * sr / f)), 8)
	w.resize(l)
	for i in l:
		var p2 := TAU * float(cyc) * float(i) / float(l)
		if kind == 2:
			w[i] = (sin(p2) + 0.5 * sin(2.0 * p2) + 0.33 * sin(3.0 * p2) + 0.2 * sin(4.0 * p2)) * 0.6
		else:
			w[i] = (sin(p2) + 0.33 * sin(3.0 * p2) + 0.2 * sin(5.0 * p2)) * 0.8
	return [w, l]
