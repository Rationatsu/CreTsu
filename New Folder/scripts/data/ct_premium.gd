class_name CtPremium
extends RefCounted

const IDENT_FILE := "user://device_identity.dat"
const DEV_FILE := "user://cretsu_dev.id"
const SALT := "CreTsu|Prem|s4lt|7f3a91"
const DEV_PATH := "res://dev/developer.gd"


static func device_id() -> String:
	var id := OS.get_unique_id()
	if id != "":
		return id
	if FileAccess.file_exists(DEV_FILE):
		return FileAccess.get_file_as_string(DEV_FILE).strip_edges()
	var gen := str(Time.get_unix_time_from_system()) + str(randi())
	var f := FileAccess.open(DEV_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(gen)
	return gen


static func get_or_create_encrypted_uid() -> String:
	var pw := "CreTsuIdent|" + SALT
	if FileAccess.file_exists(IDENT_FILE):
		var f := FileAccess.open_encrypted_with_pass(IDENT_FILE, FileAccess.READ, pw)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary and str((parsed as Dictionary).get("encrypted_user_id", "")) != "":
				return str((parsed as Dictionary)["encrypted_user_id"])
	var hex := (device_id() + SALT).sha256_text()
	var uid := ""
	for i in 20:
		uid += str(hex.substr(i * 2, 2).hex_to_int() % 10)
	var w := FileAccess.open_encrypted_with_pass(IDENT_FILE, FileAccess.WRITE, pw)
	if w != null:
		w.store_string(JSON.stringify({"encrypted_user_id": uid}))
	return uid


static func _dev_owner() -> bool:
	if not ResourceLoader.exists(DEV_PATH):
		return false
	var sc: Variant = load(DEV_PATH)
	return sc != null and bool(sc.is_owner())


static func is_premium_active() -> bool:
	return _dev_owner()


static func remaining_seconds() -> int:
	return 0x7FFFFFFF if is_premium_active() else 0


static func format_remaining(_sec: int) -> String:
	return "permanen"


static func open(host: Node) -> void:
	var text := "Kamu memakai CreTsu Premium. Semua fitur terbuka." if is_premium_active() else "Kamu memakai CreTsu Free. Ambient, Edit UI, export video tanpa batas (Free: 2 kali sebulan), dan brushpack Premium (setelah 7 hari) ada di CreTsu Premium.\n" + CtTrial.text()
	var d := CtDialog._frame(host, "CreTsu Premium", text, null)
	CtDialog.buttons(d, [["OK", Callable(), "bold"]])

