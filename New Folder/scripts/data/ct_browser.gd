class_name CtBrowser
extends RefCounted

const ONLINE_URL := "https://www.google.com"

static var _root = null
static var _web = null
static var _desk: CanvasLayer = null


static func is_open() -> bool:
	return _root != null or _desk != null


static func supported() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime")


static func _open_desktop(url: String) -> String:
	if not ClassDB.class_exists("WebView"):
		return "Browser dalam aplikasi di desktop butuh addon godot_wry (folder addons/godot_wry)."
	if _desk != null:
		return ""
	var tree := Engine.get_main_loop() as SceneTree
	var layer := CanvasLayer.new()
	layer.layer = 170
	var bg := ColorRect.new()
	bg.color = Color(0.125, 0.125, 0.125)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 0)
	layer.add_child(v)
	var bar := HBoxContainer.new()
	var title := Label.new()
	title.text = "  Online"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var x := Button.new()
	x.text = "✕ Tutup"
	x.custom_minimum_size = Vector2(110, 44)
	x.pressed.connect(close_browser)
	bar.add_child(x)
	v.add_child(bar)
	var web: Control = ClassDB.instantiate("WebView")
	web.set("url", url)
	web.size_flags_vertical = Control.SIZE_EXPAND_FILL
	web.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(web)
	tree.root.add_child(layer)
	_desk = layer
	return ""


static func _ui(act, cb: Callable) -> void:
	var rt = Engine.get_singleton("AndroidRuntime")
	act.runOnUiThread(rt.createRunnableFromGodotCallable(cb))


static func open(url: String) -> String:
	if not Gallery.ONLINE_ENABLED:
		return "Fitur Online dinonaktifkan sementara."
	if url.strip_edges() == "":
		return "Link galeri online belum diatur."
	if not supported():
		return _open_desktop(url)
	if _root != null:
		return ""
	var act = Engine.get_singleton("AndroidRuntime").getActivity()
	if act == null:
		return "Activity tidak ditemukan."
	_ui(act, func(): _build(act, url))
	return ""


static func _build(act, url: String) -> bool:
	var WV = JavaClassWrapper.wrap("android.webkit.WebView")
	var WC = JavaClassWrapper.wrap("android.webkit.WebViewClient")
	var FL = JavaClassWrapper.wrap("android.widget.FrameLayout")
	var LP = JavaClassWrapper.wrap("android.widget.FrameLayout$LayoutParams")
	var BT = JavaClassWrapper.wrap("android.widget.Button")
	if WV == null or WC == null or FL == null or LP == null or BT == null:
		return false
	var web = WV.call("WebView", act)
	web.setWebViewClient(WC.call("WebViewClient"))
	web.loadUrl(url)
	var root = FL.call("FrameLayout", act)
	root.setBackgroundColor(0xFF202020)
	root.addView(web, LP.call("FrameLayout$LayoutParams", -1, -1))
	var close = BT.call("Button", act)
	close.setText("✕ Tutup")
	_set_click(close)
	var cp = LP.call("FrameLayout$LayoutParams", -2, -2, 0x35)
	root.addView(close, cp)
	act.addContentView(root, LP.call("FrameLayout$LayoutParams", -1, -1))
	_web = web
	_root = root
	return true


static func _set_click(btn) -> void:
	var rt = Engine.get_singleton("AndroidRuntime")
	var CL = JavaClassWrapper.wrap("java.lang.Class")
	var PX = JavaClassWrapper.wrap("java.lang.reflect.Proxy")
	if CL == null or PX == null or not rt.has_method("createInvocationHandlerForGodotCallable"):
		return
	var iface = CL.forName("android.view.View$OnClickListener")
	var handler = rt.createInvocationHandlerForGodotCallable(func(_p = null, _m = null, _a = null): close_browser())
	var loader = btn.getClass().getClassLoader()
	var proxy = PX.newProxyInstance(loader, [iface], handler)
	if proxy != null:
		btn.setOnClickListener(proxy)


static func back() -> void:
	if _desk != null:
		close_browser()
		return
	if _web == null:
		return
	var act = Engine.get_singleton("AndroidRuntime").getActivity()
	_ui(act, func():
		if _web != null and _web.canGoBack():
			_web.goBack()
		else:
			close_browser())


static func close_browser() -> void:
	if _desk != null:
		_desk.queue_free()
		_desk = null
		return
	if _root == null:
		return
	var act = Engine.get_singleton("AndroidRuntime").getActivity()
	var r = _root
	var w = _web
	_root = null
	_web = null
	_ui(act, func():
		w.stopLoading()
		r.removeAllViews()
		r.getParent().removeView(r)
		w.destroy())
