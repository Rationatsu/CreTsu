shader_type canvas_item;
render_mode blend_disabled;
uniform sampler2D src : filter_linear, repeat_disable;
uniform int mode = 0;
uniform float a = 0.5;
uniform float b = 0.5;
uniform vec2 px = vec2(0.001);
uniform float sc = 1.0;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.55, 1.0);

vec4 smp(vec2 uv) { vec4 c = texture(src, clamp(uv, vec2(0.0), vec2(1.0))); c.rgb *= c.a; return c; }
vec4 unpre(vec4 c) { if (c.a > 0.0001) c.rgb /= c.a; return c; }
float lw(vec2 uv) { vec4 q = smp(uv); return dot(q.rgb + vec3(1.0 - q.a), vec3(0.299, 0.587, 0.114)); }
float luma(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec2 h22(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int k = i.x + i.y * 4;
	float t[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (t[k] + 0.5) / 16.0;
}

void fragment() {
	vec2 uv = UV;
	vec2 pxs = px * max(sc, 0.25);
	vec4 o = texture(src, uv);
	vec3 c = o.rgb;
	float al = o.a;
	if (mode == 0) {
		c = (c - 0.5) * (b * 2.0) + 0.5 + (a - 0.5) * 1.0;
	} else if (mode == 1) {
		vec3 h = rgb2hsv(c);
		h.x = fract(h.x + (a - 0.5));
		h.y = clamp(h.y * b * 2.0, 0.0, 1.0);
		c = hsv2rgb(h);
	} else if (mode == 2) {
		c = vec3(1.0) - c;
	} else if (mode == 3) {
		c = vec3(luma(c));
	} else if (mode == 4) {
		c = mix(vec3(luma(c)), vec3(luma(c)) * tint.rgb * 1.4, clamp(a * 2.0, 0.0, 1.0));
	} else if (mode == 5) {
		float n = max(2.0, floor(2.0 + a * 10.0));
		c = floor(c * n + 0.5) / n;
	} else if (mode == 6) {
		c = vec3(step(a, luma(c)));
	} else if (mode == 7) {
		float l = luma(c);
		c = mix(vec3(0.05, 0.0, 0.25), mix(vec3(0.9, 0.2, 0.4), vec3(1.0, 0.95, 0.6), clamp(l * 2.0 - 1.0, 0.0, 1.0)), clamp(l * 2.0, 0.0, 1.0));
	} else if (mode == 8) {
		vec4 s = smp(uv); float w = 1.0;
		float r = max(a * 40.0, 0.01);
		for (int i = 1; i < 36; i++) {
			float t = float(i) / 36.0;
			float ang = float(i) * 2.39996323;
			float rad = sqrt(t) * r;
			float k = exp(-t * 2.2);
			s += smp(uv + vec2(cos(ang), sin(ang)) * rad * sc * px) * k; w += k;
		}
		s /= w; vec4 u = unpre(s); c = u.rgb; al = u.a;
	} else if (mode == 9) {
		vec4 s = vec4(0.0);
		for (int i = 0; i < 32; i++) {
			float t = float(i) / 31.0 - 0.5;
			s += smp(vec2(0.5) + (uv - vec2(0.5)) * (1.0 - t * a * 0.5));
		}
		vec4 u = unpre(s / 32.0); c = u.rgb; al = u.a;
	} else if (mode == 10) {
		float ang = b * 6.2831853;
		float len_px = a * 0.15 / max(px.x, px.y);
		vec2 d = vec2(cos(ang), sin(ang)) * len_px * px;
		vec4 s = vec4(0.0);
		for (int i = -16; i <= 16; i++) s += smp(uv + d * float(i) / 16.0);
		vec4 u = unpre(s / 33.0); c = u.rgb; al = u.a;
	} else if (mode == 11) {
		vec2 g = max(vec2(2.0), vec2(a * 60.0 + 2.0) * sc) * px;
		vec4 u = unpre(smp((floor(uv / g) + 0.5) * g)); c = u.rgb; al = u.a;
	} else if (mode == 12) {
		float tl = lw(uv + pxs * vec2(-1.0, -1.0)), t = lw(uv + pxs * vec2(0.0, -1.0)), tr = lw(uv + pxs * vec2(1.0, -1.0));
		float l = lw(uv + pxs * vec2(-1.0, 0.0)), r = lw(uv + pxs * vec2(1.0, 0.0));
		float bl = lw(uv + pxs * vec2(-1.0, 1.0)), bt = lw(uv + pxs * vec2(0.0, 1.0)), br = lw(uv + pxs * vec2(1.0, 1.0));
		float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
		float gy = -tl - 2.0 * t - tr + bl + 2.0 * bt + br;
		c = vec3(0.0); al = clamp(length(vec2(gx, gy)) * (0.5 + a * 3.0), 0.0, 1.0);
	} else if (mode == 13) {
		float d = luma(smp(uv + pxs).rgb) - luma(smp(uv - pxs).rgb);
		c = vec3(0.5 + d * (1.0 + a * 4.0));
	} else if (mode == 14) {
		vec4 s = vec4(0.0);
		for (int i = -2; i <= 2; i++) for (int j = -2; j <= 2; j++) s += smp(uv + vec2(float(i), float(j)) * pxs * 1.5);
		s /= 25.0;
		vec4 base = smp(uv);
		vec3 sh = base.rgb + (base.rgb - s.rgb) * a * 4.0;
		al = base.a;
		c = al > 0.0001 ? clamp(sh / al, 0.0, 1.0) : vec3(0.0);
	} else if (mode == 15) {
		float n = fract(sin(dot(uv / px, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
		c += n * a;
	} else if (mode == 16) {
		float d = distance(uv, vec2(0.5));
		c *= 1.0 - smoothstep(0.25, 0.75, d) * a;
	} else if (mode == 17) {
		vec2 d = vec2(a * 12.0 * sc, 0.0) * px;
		vec4 R = smp(uv + d); vec4 G = smp(uv); vec4 B = smp(uv - d);
		al = max(R.a, max(G.a, B.a));
		c = al > 0.0001 ? clamp(vec3(R.r, G.g, B.b) / al, 0.0, 1.0) : vec3(0.0);
	} else if (mode == 18) {
		c = vec3(dot(c, vec3(0.393, 0.769, 0.189)), dot(c, vec3(0.349, 0.686, 0.168)), dot(c, vec3(0.272, 0.534, 0.131)));
	} else if (mode == 19) {
		float t = (a - 0.5) * 0.5; float g = (b - 0.5) * 0.4;
		c = vec3(c.r + t, c.g + g, c.b - t);
	} else if (mode == 20) {
		c = pow(max(c * exp2((a - 0.5) * 3.0), vec3(0.0)), vec3(1.0 / max(b * 2.0, 0.2)));
	} else if (mode == 21) {
		c = mix(c, vec3(1.0) - c, step(vec3(a), c));
	} else if (mode == 22) {
		vec2 d0 = (uv - vec2(0.5)) / px; vec4 s = vec4(0.0);
		for (int i = 0; i < 24; i++) {
			float t = float(i) / 23.0 - 0.5; float ang = t * a * 0.6;
			float cs = cos(ang); float sn = sin(ang);
			vec2 dd = vec2(d0.x * cs - d0.y * sn, d0.x * sn + d0.y * cs);
			s += smp(dd * px + vec2(0.5));
		}
		vec4 u = unpre(s / 24.0); c = u.rgb; al = u.a;
	} else if (mode == 23) {
		float k = smoothstep(0.05, 0.45, abs(uv.y - b)) * a;
		float r = k * 40.0 + 0.01; vec4 s = smp(uv); float w = 1.0;
		for (int i = 1; i < 28; i++) {
			float t = float(i) / 28.0; float ang = float(i) * 2.39996323;
			float rad = sqrt(t) * r; float kk = exp(-t * 2.2);
			s += smp(uv + vec2(cos(ang), sin(ang)) * rad * sc * px) * kk; w += kk;
		}
		vec4 u = unpre(s / w); c = u.rgb; al = u.a;
	} else if (mode == 24) {
		float cs = max(4.0, a * 40.0 + 4.0) * sc; float ang = b * 1.5707963;
		mat2 R = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
		mat2 Ri = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
		vec2 Q = R * (uv / px); vec2 cell = (floor(Q / cs) + vec2(0.5)) * cs;
		vec4 cc = unpre(smp((Ri * cell) * px));
		float dd = length(Q - cell) / cs; float rr = 0.12 + 0.55 * sqrt(clamp(1.0 - luma(cc.rgb), 0.0, 1.0));
		float dt = 1.0 - smoothstep(rr - 0.06, rr + 0.06, dd);
		c = mix(vec3(1.0), cc.rgb, dt);
	} else if (mode == 25) {
		float tl = lw(uv + pxs * vec2(-1.0, -1.0)), t = lw(uv + pxs * vec2(0.0, -1.0)), tr = lw(uv + pxs * vec2(1.0, -1.0));
		float l = lw(uv + pxs * vec2(-1.0, 0.0)), r = lw(uv + pxs * vec2(1.0, 0.0));
		float bl = lw(uv + pxs * vec2(-1.0, 1.0)), bt = lw(uv + pxs * vec2(0.0, 1.0)), br = lw(uv + pxs * vec2(1.0, 1.0));
		float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
		float gy = -tl - 2.0 * t - tr + bl + 2.0 * bt + br;
		float e = clamp(length(vec2(gx, gy)) * (0.8 + a * 4.0), 0.0, 1.0);
		c = mix(vec3(1.0), vec3(0.08), e); al = max(o.a, e);
	} else if (mode == 26) {
		float n = max(2.0, floor(2.0 + a * 8.0)); vec3 q = floor(c * n + 0.5) / n;
		float tl = lw(uv + pxs * vec2(-1.0, -1.0)), t = lw(uv + pxs * vec2(0.0, -1.0)), tr = lw(uv + pxs * vec2(1.0, -1.0));
		float l = lw(uv + pxs * vec2(-1.0, 0.0)), r = lw(uv + pxs * vec2(1.0, 0.0));
		float bl = lw(uv + pxs * vec2(-1.0, 1.0)), bt = lw(uv + pxs * vec2(0.0, 1.0)), br = lw(uv + pxs * vec2(1.0, 1.0));
		float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
		float gy = -tl - 2.0 * t - tr + bl + 2.0 * bt + br;
		c = q * (1.0 - clamp(length(vec2(gx, gy)) * (0.5 + b * 3.0), 0.0, 1.0));
	} else if (mode == 27) {
		float y = uv.y / (px.y * sc); float per = 2.0 + b * 10.0;
		float s = 0.5 + 0.5 * sin(y * 6.2831853 / per);
		c *= 1.0 - a * 0.7 * s;
	} else if (mode == 28) {
		vec2 d = (uv - vec2(0.5)) / px;
		float R = max(min(1.0 / px.x, 1.0 / px.y) * 0.5 * (0.2 + b), 1.0);
		float f = 1.0 - clamp(length(d) / R, 0.0, 1.0);
		float ang = a * 6.0 * f * f;
		float cs = cos(ang); float sn = sin(ang);
		vec2 dd = vec2(d.x * cs - d.y * sn, d.x * sn + d.y * cs);
		vec4 u = unpre(smp(dd * px + vec2(0.5))); c = u.rgb; al = u.a;
	} else if (mode == 29) {
		vec2 d = (uv - vec2(0.5)) / px; float r = length(d);
		float ang = atan(d.y, d.x) + b * 6.2831853;
		float n = max(2.0, floor(2.0 + a * 10.0)); float seg = 6.2831853 / n;
		ang = mod(ang, seg); ang = abs(ang - seg * 0.5);
		vec4 u = unpre(smp(vec2(cos(ang), sin(ang)) * r * px + vec2(0.5))); c = u.rgb; al = u.a;
	} else if (mode == 30) {
		vec2 q = uv;
		q.x += sin(uv.y / (px.y * sc) * 6.2831853 / (20.0 + (1.0 - b) * 200.0)) * a * 60.0 * sc * px.x;
		vec4 u = unpre(smp(q)); c = u.rgb; al = u.a;
	} else if (mode == 31) {
		vec4 base = smp(uv); vec4 s = vec4(0.0); float r = 4.0 + b * 40.0;
		for (int i = 0; i < 32; i++) {
			float t = (float(i) + 0.5) / 32.0; float ang = float(i) * 2.39996323;
			vec4 q = smp(uv + vec2(cos(ang), sin(ang)) * sqrt(t) * r * sc * px);
			float e = smoothstep(0.4, 0.95, luma(unpre(q).rgb));
			s += q * e;
		}
		vec4 gl = s / 32.0 * (a * 3.0);
		vec3 pm = base.rgb + gl.rgb;
		al = clamp(base.a + gl.a * (1.0 - base.a), 0.0, 1.0);
		c = al > 0.0001 ? clamp(pm / al, 0.0, 1.0) : vec3(0.0);
	} else if (mode == 32) {
		vec2 L = vec2(mix(-0.1, 1.1, b), -0.25);
		vec2 stp = (L - uv) / 64.0 * 0.95;
		vec2 pp = uv; float wgt = 1.0; float acc = 0.0;
		for (int i = 0; i < 64; i++) {
			pp += stp; vec4 q = smp(pp);
			acc += smoothstep(0.35, 0.9, luma(q.rgb)) * wgt; wgt *= 0.965;
		}
		float ra = clamp(acc / 64.0 * (a * 6.0), 0.0, 1.0);
		vec4 base = smp(uv);
		vec3 pm = base.rgb + vec3(1.0, 0.93, 0.72) * ra;
		al = clamp(base.a + ra * (1.0 - base.a), 0.0, 1.0);
		c = al > 0.0001 ? clamp(pm / al, 0.0, 1.0) : vec3(0.0);
	} else if (mode == 33) {
		float lo = a * 0.5; float hi = 1.0 - (1.0 - b) * 0.5;
		c = (c - vec3(lo)) / max(hi - lo, 0.05);
	} else if (mode == 34) {
		vec3 h = rgb2hsv(c); float k = (a - 0.5) * 2.0;
		h.y = clamp(h.y + k * (1.0 - h.y) * 0.8, 0.0, 1.0); c = hsv2rgb(h);
	} else if (mode == 35) {
		float l = luma(c); vec3 dk = vec3(0.04, 0.06, 0.22);
		c = mix(c, mix(dk, tint.rgb, l), clamp(a * 1.25, 0.0, 1.0));
	} else if (mode == 36) {
		c = c * (1.0 - a * 0.35) + vec3(a * 0.2);
		c = mix(c, vec3(luma(c)), b * 0.6);
	} else if (mode == 37) {
		float l = luma(c);
		c += vec3((a - 0.5) * (1.0 - l) * (1.0 - l) * 1.2 + (b - 0.5) * l * l * 1.2);
	} else if (mode == 38) {
		float r = 3.0 + a * 40.0; vec4 s = smp(uv); float w = 1.0;
		for (int i = 1; i < 40; i++) {
			float t = float(i) / 40.0; float ang = float(i) * 2.39996323;
			vec4 q = smp(uv + vec2(cos(ang), sin(ang)) * sqrt(t) * r * sc * px);
			float kk = 1.0 + pow(luma(q.rgb), 4.0) * b * 8.0;
			s += q * kk; w += kk;
		}
		vec4 u = unpre(s / w); c = u.rgb; al = u.a;
	} else if (mode == 39) {
		vec4 base = smp(uv); vec4 s = base; float w = 1.0; float r = 4.0 + a * 40.0;
		for (int i = 1; i < 28; i++) {
			float t = float(i) / 28.0; float ang = float(i) * 2.39996323;
			s += smp(uv + vec2(cos(ang), sin(ang)) * sqrt(t) * r * sc * px); w += 1.0;
		}
		s /= w;
		vec3 scr = vec3(1.0) - (vec3(1.0) - base.rgb) * (vec3(1.0) - s.rgb);
		vec3 pm = mix(base.rgb, scr, b);
		al = mix(base.a, max(base.a, s.a), b);
		c = al > 0.0001 ? clamp(pm / al, 0.0, 1.0) : vec3(0.0);
	} else if (mode == 40) {
		float cs = (6.0 + a * 80.0) * sc; vec2 P = uv / px; vec2 g = floor(P / cs);
		float best = 1.0e9; vec2 bp = P;
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 cell = g + vec2(float(i), float(j));
				vec2 pt = (cell + vec2(0.5) + (h22(cell) - vec2(0.5)) * (0.2 + b * 0.8)) * cs;
				float dd = distance(P, pt);
				if (dd < best) { best = dd; bp = pt; }
			}
		}
		vec4 u = unpre(smp(bp * px)); c = u.rgb; al = u.a;
	} else if (mode == 41) {
		int R = int(1.0 + a * 3.0);
		vec4 m0 = vec4(0.0); vec4 m1 = vec4(0.0); vec4 m2 = vec4(0.0); vec4 m3 = vec4(0.0);
		vec3 v0 = vec3(0.0); vec3 v1 = vec3(0.0); vec3 v2 = vec3(0.0); vec3 v3 = vec3(0.0);
		float n = 0.0;
		for (int j = 0; j <= 4; j++) {
			for (int i = 0; i <= 4; i++) {
				if (i > R || j > R) { continue; }
				vec4 q0 = smp(uv + vec2(-float(i), -float(j)) * pxs);
				vec4 q1 = smp(uv + vec2(float(i), -float(j)) * pxs);
				vec4 q2 = smp(uv + vec2(-float(i), float(j)) * pxs);
				vec4 q3 = smp(uv + vec2(float(i), float(j)) * pxs);
				m0 += q0; m1 += q1; m2 += q2; m3 += q3;
				v0 += q0.rgb * q0.rgb; v1 += q1.rgb * q1.rgb; v2 += q2.rgb * q2.rgb; v3 += q3.rgb * q3.rgb;
				n += 1.0;
			}
		}
		vec4 e0 = m0 / n; vec4 e1 = m1 / n; vec4 e2 = m2 / n; vec4 e3 = m3 / n;
		float s0 = dot(v0 / n - e0.rgb * e0.rgb, vec3(1.0));
		float s1 = dot(v1 / n - e1.rgb * e1.rgb, vec3(1.0));
		float s2 = dot(v2 / n - e2.rgb * e2.rgb, vec3(1.0));
		float s3 = dot(v3 / n - e3.rgb * e3.rgb, vec3(1.0));
		vec4 bestc = e0; float bs = s0;
		if (s1 < bs) { bs = s1; bestc = e1; }
		if (s2 < bs) { bs = s2; bestc = e2; }
		if (s3 < bs) { bs = s3; bestc = e3; }
		vec4 u = unpre(bestc); c = u.rgb; al = u.a;
	} else if (mode == 42) {
		float bh = 0.02 + b * 0.08; float row = floor(uv.y / bh);
		float on = step(0.72, h21(vec2(row, 3.0)));
		float off = (h21(vec2(row, 7.0)) - 0.5) * a * 0.25 * on;
		float sp = a * 0.02 * (0.3 + on);
		vec4 s1 = smp(vec2(uv.x + off + sp, uv.y));
		vec4 s2 = smp(vec2(uv.x + off, uv.y));
		vec4 s3 = smp(vec2(uv.x + off - sp, uv.y));
		c = vec3(unpre(s1).r, unpre(s2).g, unpre(s3).b);
		al = max(s1.a, max(s2.a, s3.a));
	} else if (mode == 43) {
		float tl = lw(uv + pxs * vec2(-1.0, -1.0)), t = lw(uv + pxs * vec2(0.0, -1.0)), tr = lw(uv + pxs * vec2(1.0, -1.0));
		float l = lw(uv + pxs * vec2(-1.0, 0.0)), r = lw(uv + pxs * vec2(1.0, 0.0));
		float bl = lw(uv + pxs * vec2(-1.0, 1.0)), bt = lw(uv + pxs * vec2(0.0, 1.0)), br = lw(uv + pxs * vec2(1.0, 1.0));
		float gx = -tl - 2.0 * l - bl + tr + 2.0 * r + br;
		float gy = -tl - 2.0 * t - tr + bl + 2.0 * bt + br;
		float e = clamp(length(vec2(gx, gy)) * (1.0 + a * 6.0), 0.0, 1.0);
		vec3 base = mix(tint.rgb, o.rgb, o.a);
		c = clamp(vec3(0.02) + base * (1.0 + b * 1.5) * e * 1.6, 0.0, 1.0);
		al = max(o.a, e);
	} else if (mode == 44) {
		float n = max(2.0, floor(2.0 + a * 6.0)); float pz = max(1.0, floor(1.0 + b * 7.0)) * sc;
		vec2 P = floor(uv / px / pz);
		vec4 u = unpre(smp((P + vec2(0.5)) * pz * px));
		float th = bayer4(P) - 0.5;
		c = floor(clamp(u.rgb + vec3(th / n), 0.0, 1.0) * (n - 1.0) + 0.5) / (n - 1.0); al = u.a;
	} else if (mode == 45) {
		vec2 d = (uv - vec2(0.5)) / px; float Rm = 0.5 * min(1.0 / px.x, 1.0 / px.y);
		vec2 p = d / Rm; float r2 = dot(p, p); float k = (a - 0.5) * 2.0;
		vec2 uv2 = p * (1.0 + k * r2) * Rm * px + vec2(0.5);
		vec4 u = unpre(smp(uv2)); c = u.rgb;
		al = u.a * step(max(abs(uv2.x - 0.5), abs(uv2.y - 0.5)), 0.5);
	} else if (mode == 46) {
		vec2 d = (uv - vec2(0.5)) / px; float Rm = 0.5 * min(1.0 / px.x, 1.0 / px.y) * (0.3 + b * 1.2);
		vec2 p = d / Rm; float f = length(p); float k = (a - 0.5) * 2.0;
		vec2 q = p;
		if (f < 1.0) { q = p * (1.0 - k * (1.0 - f * f)); }
		vec4 u = unpre(smp(q * Rm * px + vec2(0.5))); c = u.rgb; al = u.a;
	} else if (mode == 47) {
		vec2 d = (uv - vec2(0.5)) / px; float ln = max(length(d), 0.001); float r = ln / sc;
		float off = sin(r * 6.2831853 / (10.0 + (1.0 - b) * 120.0)) * a * 30.0 * sc;
		vec4 u = unpre(smp(uv + (d / ln) * off * px)); c = u.rgb; al = u.a;
	} else if (mode == 48) {
		vec2 q = uv;
		if (b < 0.5) { if (q.x > a) { q.x = 2.0 * a - q.x; } } else { if (q.y > a) { q.y = 2.0 * a - q.y; } }
		vec4 u = unpre(smp(q)); c = u.rgb; al = u.a;
	} else if (mode == 49) {
		vec2 P = uv / (px * sc); float acc = 0.0;
		for (int L = 0; L < 3; L++) {
			float cs = (30.0 + float(L) * 36.0) * (0.5 + b);
			vec2 Pq = P + vec2(float(L) * 37.0, float(L) * 91.0);
			vec2 g = floor(Pq / cs); vec2 f = fract(Pq / cs); vec2 hh = h22(g + vec2(float(L) * 13.0));
			float on = step(hh.x, a * 0.7);
			vec2 pt = vec2(0.2 + 0.6 * hh.y, 0.2 + 0.6 * h21(g + vec2(5.0)));
			float dd = length((f - pt) * cs);
			acc += on * (1.0 - smoothstep(cs * 0.04, cs * 0.09 + 1.0, dd));
		}
		acc = clamp(acc, 0.0, 1.0);
		vec3 pm = o.rgb * o.a * (1.0 - acc) + vec3(acc);
		al = o.a * (1.0 - acc) + acc;
		c = al > 0.0001 ? clamp(pm / al, 0.0, 1.0) : vec3(0.0);
	} else if (mode == 50) {
		vec2 P = uv / (px * sc); float ang = (b - 0.5) * 0.8;
		mat2 R = mat2(vec2(cos(ang), -sin(ang)), vec2(sin(ang), cos(ang)));
		vec2 Q = R * P; float cw = 10.0; float cx = floor(Q.x / cw);
		float hh = h21(vec2(cx, 1.0)); float fx = abs(fract(Q.x / cw) - 0.5) * cw;
		float ln = 60.0 + hh * 80.0; float yy = mod(Q.y + hh * 1000.0, 220.0);
		float st = (1.0 - smoothstep(0.5, 1.2, fx)) * smoothstep(0.0, 8.0, yy) * (1.0 - smoothstep(ln * 0.8, ln, yy)) * step(hh, a * 0.8);
		float acc = clamp(st * 0.7, 0.0, 1.0);
		vec3 pm = o.rgb * o.a * (1.0 - acc) + vec3(0.85, 0.92, 1.0) * acc;
		al = o.a * (1.0 - acc) + acc;
		c = al > 0.0001 ? clamp(pm / al, 0.0, 1.0) : vec3(0.0);
	} else if (mode == 51) {
		vec2 L = vec2(b, 0.25); float m = min(1.0 / px.x, 1.0 / px.y); vec3 fl = vec3(0.0);
		for (int i = 0; i < 5; i++) {
			float t = float(i) * 0.28;
			vec2 pos = mix(L, vec2(1.0) - L, t);
			float rad = (i == 0) ? 0.18 : 0.04 + 0.05 * float(i);
			float inten = (i == 0) ? 1.0 : 0.35;
			float dist = length((uv - pos) / px) / m;
			float gl = 1.0 - smoothstep(0.0, rad, dist);
			if (i > 0) { gl = max(0.0, 1.0 - abs(dist - rad * 0.8) / (rad * 0.25)); }
			vec3 col = (i == 0) ? vec3(1.0, 0.95, 0.8) : hsv2rgb(vec3(float(i) * 0.17, 0.6, 1.0));
			fl += col * gl * gl * inten * a * 1.5;
		}
		float ra = clamp(max(fl.r, max(fl.g, fl.b)), 0.0, 1.0);
		vec4 base = smp(uv);
		vec3 pm = base.rgb + fl;
		al = clamp(base.a + ra * (1.0 - base.a), 0.0, 1.0);
		c = al > 0.0001 ? clamp(pm / al, 0.0, 1.0) : vec3(0.0);
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), al);
}
