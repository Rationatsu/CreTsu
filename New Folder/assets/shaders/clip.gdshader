shader_type canvas_item;

uniform sampler2D clip_tex : filter_linear;
uniform sampler2D mask_tex : filter_linear;
uniform float opacity = 1.0;
uniform bool use_clip = false;
uniform sampler2D clip_mask_tex : filter_linear;
uniform bool use_clip_mask = false;
uniform bool use_mask = false;

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	float a = src.a * opacity;
	if (use_clip) {
		float cb = texture(clip_tex, UV).a;
		if (use_clip_mask) cb *= texture(clip_mask_tex, UV).r;
		a *= cb;
	}
	if (use_mask) a *= texture(mask_tex, UV).r;
	COLOR = vec4(src.rgb, a);
}
