shader_type canvas_item;

uniform sampler2D backdrop : hint_screen_texture, filter_nearest;
uniform sampler2D clip_tex : filter_linear;
uniform sampler2D mask_tex : filter_linear;
uniform int mode = 0;
uniform float opacity = 1.0;
uniform bool use_clip = false;
uniform sampler2D clip_mask_tex : filter_linear;
uniform bool use_clip_mask = false;
uniform bool use_mask = false;

float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }

vec3 clip_color(vec3 c) {
	float l = lum(c);
	float n = min(min(c.r, c.g), c.b);
	float x = max(max(c.r, c.g), c.b);
	if (n < 0.0) c = l + (c - l) * l / max(l - n, 0.0001);
	if (x > 1.0) c = l + (c - l) * (1.0 - l) / max(x - l, 0.0001);
	return c;
}
vec3 set_lum(vec3 c, float l) { return clip_color(c + (l - lum(c))); }
float sat(vec3 c) { return max(max(c.r, c.g), c.b) - min(min(c.r, c.g), c.b); }
vec3 set_sat(vec3 c, float s) {
	float mx = max(max(c.r, c.g), c.b);
	float mn = min(min(c.r, c.g), c.b);
	if (mx > mn) return (c - mn) * s / (mx - mn);
	return vec3(0.0);
}

vec3 color_burn(vec3 b, vec3 s) { return 1.0 - min((1.0 - b) / max(s, vec3(0.001)), vec3(1.0)); }
vec3 color_dodge(vec3 b, vec3 s) { return min(b / max(1.0 - s, vec3(0.001)), vec3(1.0)); }
vec3 soft_light(vec3 b, vec3 s) {
	vec3 d = mix(sqrt(b), ((16.0 * b - 12.0) * b + 4.0) * b, step(b, vec3(0.25)));
	return mix(b - (1.0 - 2.0 * s) * b * (1.0 - b), b + (2.0 * s - 1.0) * (d - b), step(0.5, s));
}

vec3 blend_fn(vec3 b, vec3 s) {
	if (mode == 1) return b * s;
	if (mode == 2) return min(b, s);
	if (mode == 3) return b * (0.5 + 0.5 * s);
	if (mode == 4) return color_burn(b, s);
	if (mode == 5) return max(b + s - 1.0, vec3(0.0));
	if (mode == 6) return lum(s) < lum(b) ? s : b;
	if (mode == 7) return max(b, s);
	if (mode == 8) return 1.0 - (1.0 - b) * (1.0 - s);
	if (mode == 9) return color_dodge(b, s);
	if (mode == 10) return min(b + s, vec3(1.0));
	if (mode == 11) return lum(s) > lum(b) ? s : b;
	if (mode == 12) return mix(2.0 * b * s, 1.0 - 2.0 * (1.0 - b) * (1.0 - s), step(0.5, b));
	if (mode == 13) return soft_light(b, s);
	if (mode == 14) return mix(2.0 * b * s, 1.0 - 2.0 * (1.0 - b) * (1.0 - s), step(0.5, s));
	if (mode == 15) return mix(color_burn(b, min(2.0 * s, vec3(1.0))), color_dodge(b, 2.0 * (s - 0.5)), step(0.5, s));
	if (mode == 16) return clamp(b + 2.0 * s - 1.0, 0.0, 1.0);
	if (mode == 17) return mix(min(b, 2.0 * s), max(b, 2.0 * (s - 0.5)), step(0.5, s));
	if (mode == 18) return step(vec3(1.0), b + s);
	if (mode == 19) return abs(b - s);
	if (mode == 20) return b + s - 2.0 * b * s;
	if (mode == 21) return max(b - s, vec3(0.0));
	if (mode == 22) return min(b / max(s, vec3(0.001)), vec3(1.0));
	if (mode == 23) return set_lum(set_sat(s, sat(b)), lum(b));
	if (mode == 24) return set_lum(set_sat(b, sat(s)), lum(b));
	if (mode == 25) return set_lum(s, lum(b));
	if (mode == 26) return set_lum(b, lum(s));
	return s;
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float a = src.a * opacity;
	if (use_clip) {
		float cb = texture(clip_tex, UV).a;
		if (use_clip_mask) cb *= texture(clip_mask_tex, UV).r;
		a *= cb;
	}
	if (use_mask) a *= texture(mask_tex, UV).r;
	vec4 bd = texture(backdrop, SCREEN_UV);
	vec3 c = mix(src.rgb, clamp(blend_fn(bd.rgb, src.rgb), 0.0, 1.0), bd.a);
	COLOR = vec4(c, a);
}
