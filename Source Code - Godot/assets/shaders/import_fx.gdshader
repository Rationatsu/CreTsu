shader_type canvas_item;

uniform int mode = 0;
uniform float amount = 1.0;
uniform float threshold = 0.5;
uniform float brightness = 0.0;
uniform float contrast = 0.0;
uniform float saturation = 0.0;
uniform float opacity = 1.0;

float luma(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	vec3 c = src.rgb + vec3(brightness);
	c = (c - 0.5) * (1.0 + contrast) + 0.5;
	c = clamp(mix(vec3(luma(c)), c, 1.0 + saturation), 0.0, 1.0);
	float g = luma(c);
	float a = src.a;
	vec3 f = c;
	if (mode == 1) f = vec3(g);
	else if (mode == 2) f = vec3(step(threshold, g));
	else if (mode == 3) f = vec3(dot(c, vec3(0.393, 0.769, 0.189)), dot(c, vec3(0.349, 0.686, 0.168)), dot(c, vec3(0.272, 0.534, 0.131)));
	else if (mode == 4) f = 1.0 - c;
	else if (mode == 5) f = vec3(smoothstep(0.18, 0.82, g));
	else if (mode == 6) f = c * vec3(0.90, 0.85, 0.70) + vec3(0.12, 0.08, 0.05);
	else if (mode == 7) f = c * vec3(1.14, 1.02, 0.84);
	else if (mode == 8) f = c * vec3(0.84, 1.00, 1.16);
	else if (mode == 9) f = floor(c * 4.0 + 0.5) / 4.0;
	else if (mode == 10) {
		float line = clamp((threshold + 0.25 - g) * 2.0, 0.0, 1.0);
		a = src.a * mix(1.0, line, amount);
	}
	f = clamp(f, 0.0, 1.0);
	c = mode == 10 ? mix(c, vec3(0.0), amount) : mix(c, f, amount);
	COLOR = vec4(c, a * opacity);
}
