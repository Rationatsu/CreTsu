class_name CtFilter
extends RefCounted

const CATS := ["Semua", "Warna", "Blur", "Gaya", "Cahaya", "Distorsi"]
const LIST := [
	["Kecerahan & Kontras", 1, 0, "Kecerahan", "Kontras", 0.5, 0.5],
	["Hue Saturasi", 1, 1, "Hue", "Saturasi", 0.5, 0.5],
	["Invert Warna", 1, 2, "", "", 0.5, 0.5],
	["Grayscale", 1, 3, "", "", 0.5, 0.5],
	["Warna Mono", 1, 4, "Kekuatan", "", 0.5, 0.5],
	["Sepia", 1, 18, "", "", 0.5, 0.5],
	["Posterize", 1, 5, "Level", "", 0.3, 0.5],
	["Hitam & Putih", 1, 6, "Ambang", "", 0.5, 0.5],
	["Peta Gradasi", 1, 7, "", "", 0.5, 0.5],
	["Gaussian Blur", 2, 8, "Radius", "", 0.3, 0.5],
	["Zooming Blur", 2, 9, "Kekuatan", "", 0.4, 0.5],
	["Moving Blur", 2, 10, "Jarak", "Arah", 0.4, 0.0],
	["Mosaic", 3, 11, "Ukuran", "", 0.2, 0.5],
	["Cari Tepi", 3, 12, "Kekuatan", "", 0.4, 0.5],
	["Emboss", 3, 13, "Kekuatan", "", 0.4, 0.5],
	["Pertajam", 3, 14, "Kekuatan", "", 0.4, 0.5],
	["Noise", 3, 15, "Jumlah", "", 0.2, 0.5],
	["Vignette", 3, 16, "Kekuatan", "", 0.6, 0.5],
	["Aberasi Kromatik", 3, 17, "Kekuatan", "", 0.4, 0.5],
	["Suhu Warna", 1, 19, "Suhu", "Rona", 0.5, 0.5],
	["Eksposur & Gamma", 1, 20, "Eksposur", "Gamma", 0.5, 0.5],
	["Solarize", 1, 21, "Ambang", "", 0.5, 0.5],
	["Radial Blur", 2, 22, "Kekuatan", "", 0.4, 0.5],
	["Tilt Shift", 2, 23, "Blur", "Posisi", 0.5, 0.5],
	["Halftone", 3, 24, "Ukuran", "Sudut", 0.3, 0.25],
	["Sketsa", 3, 25, "Kekuatan", "", 0.5, 0.5],
	["Kartun", 3, 26, "Level", "Garis", 0.4, 0.5],
	["Garis Pindai", 3, 27, "Kekuatan", "Jarak", 0.5, 0.3],
	["Pusaran", 3, 28, "Kekuatan", "Radius", 0.5, 0.6],
	["Kaleidoskop", 3, 29, "Segmen", "Sudut", 0.3, 0.0],
	["Gelombang", 3, 30, "Amplitudo", "Frekuensi", 0.3, 0.4],
	["Glow", 4, 31, "Kekuatan", "Radius", 0.5, 0.5],
	["God Ray", 4, 32, "Kekuatan", "Posisi cahaya", 0.5, 0.7],
	["Level Warna", 1, 33, "Titik hitam", "Titik putih", 0.0, 1.0],
	["Vibrance", 1, 34, "Jumlah", "", 0.7, 0.5],
	["Duotone", 1, 35, "Kekuatan", "", 0.8, 0.5],
	["Pudar", 1, 36, "Jumlah", "Desaturasi", 0.4, 0.3],
	["Bayangan & Sorotan", 1, 37, "Bayangan", "Sorotan", 0.7, 0.4],
	["Blur Lensa", 2, 38, "Radius", "Kilau", 0.4, 0.5],
	["Fokus Lembut", 2, 39, "Blur", "Intensitas", 0.4, 0.6],
	["Kristal", 3, 40, "Ukuran", "Keacakan", 0.3, 0.6],
	["Cat Minyak", 3, 41, "Radius", "", 0.5, 0.5],
	["Glitch", 3, 42, "Kekuatan", "Ukuran blok", 0.5, 0.4],
	["Neon", 3, 43, "Kekuatan", "Cahaya", 0.4, 0.5],
	["Dither", 3, 44, "Level", "Ukuran piksel", 0.3, 0.2],
	["Salju", 4, 49, "Jumlah", "Ukuran", 0.5, 0.5],
	["Hujan", 4, 50, "Jumlah", "Sudut", 0.5, 0.6],
	["Lens Flare", 4, 51, "Kekuatan", "Posisi cahaya", 0.6, 0.7],
	["Fisheye", 5, 45, "Kekuatan", "", 0.7, 0.5],
	["Cembung", 5, 46, "Kekuatan", "Radius", 0.7, 0.5],
	["Riak", 5, 47, "Amplitudo", "Frekuensi", 0.4, 0.5],
	["Cermin", 5, 48, "Posisi sumbu", "Arah", 0.5, 0.25],
]
static var _shader: Shader


static func _sh() -> Shader:
	if _shader == null:
		_shader = load("res://assets/shaders/filters.gdshader") as Shader
	return _shader


static func apply(host: Node, img: Image, f: Array, a: float, b: float, tint := Color(1.0, 0.8, 0.55), scale := 1.0) -> Image:
	var src := img.duplicate() as Image
	src.convert(Image.FORMAT_RGBA8)
	var sz := src.get_size()
	var vp := SubViewport.new()
	vp.size = sz
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(src)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size = Vector2(sz)
	var m := ShaderMaterial.new()
	m.shader = _sh()
	m.set_shader_parameter("src", tr.texture)
	m.set_shader_parameter("mode", int(f[2]))
	m.set_shader_parameter("a", a)
	m.set_shader_parameter("b", b)
	m.set_shader_parameter("px", Vector2(1.0 / sz.x, 1.0 / sz.y))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("sc", scale)
	tr.material = m
	vp.add_child(tr)
	host.get_tree().root.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	vp.queue_free()
	if out == null:
		return src
	out.convert(Image.FORMAT_RGBA8)
	return out
