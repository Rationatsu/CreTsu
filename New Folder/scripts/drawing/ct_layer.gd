class_name CtLayer
extends RefCounted

const BLEND_NAMES := ["Normal", "Multiply", "Darken", "Shade", "Color Burn", "Linear Burn", "Darker Color",
	"Lighten", "Screen", "Color Dodge", "Add", "Lighter Color", "Overlay", "Soft Light", "Hard Light",
	"Vivid Light", "Linear Light", "Pin Light", "Hard Mix", "Difference", "Exclusion", "Subtract", "Divide",
	"Hue", "Saturation", "Color", "Luminosity"]

static var _next_id := 1

var id: int
var name: String
var is_group := false
var image: Image
var texture: ImageTexture
var mask: Image
var mask_texture: ImageTexture
var visible := true
var opacity := 1.0
var blend := 0
var alpha_lock := false
var locked := false
var clipped := false
var expanded := true
var is_reference := false
var is_vector := false
var strokes: Array = []
var vnode: Node2D
var hold := 0
var parent: CtLayer = null
var children: Array[CtLayer] = []
var sprite: Sprite2D
var material: ShaderMaterial


func _init(n: String, group: bool, size: Vector2i, fill: Color) -> void:
	id = _next_id
	_next_id += 1
	name = n
	is_group = group
	if not group:
		image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(fill)
		texture = ImageTexture.create_from_image(image)


static func blend_icon(blend_id: int) -> String:
	return "blend-" + String(BLEND_NAMES[blend_id]).to_lower().replace(" ", "-")


func add_mask(size: Vector2i) -> void:
	mask = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	mask.fill(Color.WHITE)
	mask_texture = ImageTexture.create_from_image(mask)


func copy_props(src: CtLayer) -> void:
	visible = src.visible
	opacity = src.opacity
	blend = src.blend
	alpha_lock = src.alpha_lock
	locked = src.locked
	clipped = src.clipped
	expanded = src.expanded
	is_reference = src.is_reference
	hold = src.hold
