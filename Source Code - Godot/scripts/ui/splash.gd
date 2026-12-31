extends Control

const VIDEO := "res://assets/splash/splash.ogv"
const MAIN := "res://main.tscn"
const ICON := "res://assets/icon_192.png"
const VIDEO_ASPECT := 16.0 / 9.0
const VIDEO_LEN := 7.58
const VIDEO_NY := "res://assets/splash/newyear.ogv"
const NY_LEN := 10.0
const NY_DIM := [[8.9, 1.0], [9.0, 0.98], [9.3, 0.90], [9.6, 0.55], [9.9, 0.19], [10.03, 0.14]]
const C_TL := Color("f3f2eb")
const C_TR := Color("e3dfd7")
const C_BL := Color("e7e3dd")
const C_BR := Color("dedad0")
const BG_SHADER := """
shader_type canvas_item;
uniform vec4 vrect;
uniform vec4 c_tl : source_color;
uniform vec4 c_tr : source_color;
uniform vec4 c_bl : source_color;
uniform vec4 c_br : source_color;
uniform vec2 bg_size;
uniform float dim = 1.0;
void fragment() {
	vec2 p = UV * bg_size;
	vec2 t = clamp((p - vrect.xy) / vrect.zw, 0.0, 1.0);
	vec4 c = mix(mix(c_tl, c_tr, t.x), mix(c_bl, c_br, t.x), t.y);
	COLOR = vec4(c.rgb * dim, c.a);
}
"""

const FADE_EDGE := """
shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float e = 0.06;
	float a = smoothstep(0.0, e, UV.x) * smoothstep(0.0, e, 1.0 - UV.x) * smoothstep(0.0, e, UV.y) * smoothstep(0.0, e, 1.0 - UV.y);
	COLOR = vec4(c.rgb, c.a * a);
}
"""
const ROUND_ICON := """
shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 p = abs(UV - vec2(0.5)) - vec2(0.5 - 0.22);
	float d = length(max(p, vec2(0.0))) - 0.22;
	COLOR = vec4(c.rgb, c.a * (1.0 - smoothstep(-0.01, 0.01, d)));
}
"""

var _vp: VideoStreamPlayer
var _bg: ColorRect
var _bgm: ShaderMaterial
var _icon: TextureRect
var _t := 0.0
var _done := false
var _ny := false
var _vpath := VIDEO


func _ready() -> void:
	if CtNameFilter.tampered():
		_done = true
		set_process(false)
		get_tree().quit()
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bsh := Shader.new()
	bsh.code = BG_SHADER
	_bgm = ShaderMaterial.new()
	_bgm.shader = bsh
	_bgm.set_shader_parameter("c_tl", C_TL)
	_bgm.set_shader_parameter("c_tr", C_TR)
	_bgm.set_shader_parameter("c_bl", C_BL)
	_bgm.set_shader_parameter("c_br", C_BR)
	_bg.material = _bgm
	add_child(_bg)

	ResourceLoader.load_threaded_request(MAIN)
	_ny = _is_new_year() and ResourceLoader.exists(VIDEO_NY)
	_vpath = VIDEO_NY if _ny else VIDEO
	var vs: VideoStream = null
	if ResourceLoader.exists(_vpath) and CtPerf.tier() < 2:
		vs = load(_vpath) as VideoStream
	if vs == null:
		push_warning("[Splash] video tidak bisa dimuat: " + _vpath)
		_show_static_logo()
		return
	_vp = VideoStreamPlayer.new()
	_vp.stream = vs
	_vp.expand = true
	_vp.volume_db = -80.0
	_vp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = FADE_EDGE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_vp.material = mat
	_vp.finished.connect(_finish)
	add_child(_vp)

	if not _ny:
		_icon = TextureRect.new()
		_icon.texture = load(ICON)
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh2 := Shader.new()
		sh2.code = ROUND_ICON
		var m2 := ShaderMaterial.new()
		m2.shader = sh2
		_icon.material = m2
		_icon.modulate.a = 0.0
		add_child(_icon)

	resized.connect(_layout)
	_layout()
	_vp.play()


func _show_static_logo() -> void:
	_icon = TextureRect.new()
	_icon.texture = load(ICON)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh2 := Shader.new()
	sh2.code = ROUND_ICON
	var m2 := ShaderMaterial.new()
	m2.shader = sh2
	_icon.material = m2
	_icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var s := 160.0
	_icon.custom_minimum_size = Vector2(s, s)
	_icon.size = Vector2(s, s)
	_icon.position = (size - Vector2(s, s)) * 0.5
	_icon.modulate.a = 0.0
	add_child(_icon)
	var tw := create_tween()
	tw.tween_property(_icon, "modulate:a", 1.0, 0.4)
	tw.tween_interval(1.0)
	tw.tween_property(_icon, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_finish)


func _layout() -> void:
	if _vp == null:
		return
	var a := size
	var w := a.x
	var h := a.x / VIDEO_ASPECT
	if h > a.y:
		h = a.y
		w = a.y * VIDEO_ASPECT
	_vp.size = Vector2(w, h)
	_vp.position = (a - Vector2(w, h)) * 0.5
	_bgm.set_shader_parameter("vrect", Vector4(_vp.position.x, _vp.position.y, w, h))
	_bgm.set_shader_parameter("bg_size", a)
	if _icon == null:
		return
	var s := clampf(minf(a.x, a.y) * 0.16, 72.0, 140.0)
	_icon.size = Vector2(s, s)
	_icon.position = Vector2((a.x - s) * 0.5, a.y - s - maxf(24.0, a.y * 0.05))


static func _is_new_year() -> bool:
	return int(Time.get_datetime_dict_from_system()["month"]) == 1


func _ny_dim(pos: float) -> float:
	if pos <= float(NY_DIM[0][0]):
		return 1.0
	for i in range(1, NY_DIM.size()):
		var a: Array = NY_DIM[i - 1]
		var b: Array = NY_DIM[i]
		if pos <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), (pos - float(a[0])) / (float(b[0]) - float(a[0])))
	return float(NY_DIM[NY_DIM.size() - 1][1])


func _process(d: float) -> void:
	if _done:
		return
	_t += d
	if _ny and _vp != null and _bgm != null:
		var pos := _vp.stream_position if _vp.is_playing() else _t
		_bgm.set_shader_parameter("dim", _ny_dim(pos))
	if _icon == null:
		return
	var fin := clampf((_t - 0.5) / 0.6, 0.0, 1.0)
	var fout := clampf((VIDEO_LEN - _t) / 1.0, 0.0, 1.0)
	_icon.modulate.a = minf(fin, fout)


func _input(event: InputEvent) -> void:
	if _done or _t < 1.0:
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _ny and _bgm != null and _t >= NY_LEN - 0.4:
		_bgm.set_shader_parameter("dim", float(NY_DIM[NY_DIM.size() - 1][1]))
	if _vp != null:
		_vp.stop()
	var st := ResourceLoader.load_threaded_get_status(MAIN)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS or st == ResourceLoader.THREAD_LOAD_LOADED:
		var ps := ResourceLoader.load_threaded_get(MAIN) as PackedScene
		if ps != null:
			if _ny:
				_fade_into(ps)
				return
			get_tree().change_scene_to_packed(ps)
			return
	get_tree().change_scene_to_file(MAIN)


func _fade_into(ps: PackedScene) -> void:
	var inst := ps.instantiate()
	var root := get_tree().root
	root.add_child(inst)
	root.move_child(inst, maxi(0, get_index()))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	get_tree().current_scene = inst
	queue_free()
