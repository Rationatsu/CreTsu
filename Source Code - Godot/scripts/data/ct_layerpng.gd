class_name CtLayerPng
extends RefCounted


static func pack(img: Image, d: Dictionary, offset := Vector2i.ZERO) -> void:
	d.erase("png")
	d.erase("ox")
	d.erase("oy")
	if img == null:
		d["empty"] = true
		return
	if img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate() as Image
		img.convert(Image.FORMAT_RGBA8)
	var rc := img.get_used_rect()
	if not rc.has_area():
		d["empty"] = true
		return
	var part := img if rc == Rect2i(Vector2i.ZERO, img.get_size()) else img.get_region(rc)
	d["png"] = part.save_png_to_buffer()
	var o := rc.position + offset
	if o != Vector2i.ZERO:
		d["ox"] = o.x
		d["oy"] = o.y


static func rect_image(d: Dictionary) -> Dictionary:
	var b: Variant = d.get("png", PackedByteArray())
	if not (b is PackedByteArray) or (b as PackedByteArray).is_empty():
		return {}
	var im := Image.new()
	if im.load_png_from_buffer(b) != OK:
		return {}
	im.convert(Image.FORMAT_RGBA8)
	return {"img": im, "pos": Vector2i(int(d.get("ox", 0)), int(d.get("oy", 0)))}


static func unpack(d: Dictionary, size: Vector2i) -> Image:
	var r := rect_image(d)
	if r.is_empty():
		return null
	var im: Image = r["img"]
	var pos: Vector2i = r["pos"]
	if pos == Vector2i.ZERO and im.get_size() == size:
		return im
	var full := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	full.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), pos)
	return full
