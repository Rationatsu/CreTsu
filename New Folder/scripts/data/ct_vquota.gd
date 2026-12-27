class_name CtVquota
extends RefCounted

const LIMIT := 2
const FN := ".cretsu_vq"


static func _paths() -> Array[String]:
	var out: Array[String] = []
	for p in CtTrial._paths():
		out.append(p.get_base_dir().path_join(FN))
	return out


static func _month() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d" % [d["year"], d["month"]]


static func _load() -> Dictionary:
	var month := _month()
	var used := 0
	var found := false
	var bad := false
	for p in _paths():
		if not FileAccess.file_exists(p):
			continue
		var d := CtTrial._read(p)
		if d.is_empty() or str(d.get("device_id", "")) != CtPremium.device_id():
			bad = true
			continue
		found = true
		var m := str(d.get("month", ""))
		if m > month:
			month = m
			used = int(d.get("used", 0))
		elif m == month:
			used = maxi(used, int(d.get("used", 0)))
	if bad and not found:
		used = LIMIT
	return {"month": month, "used": used}


static func remaining() -> int:
	if CtPremium.is_premium_active():
		return 0x7FFFFFFF
	return maxi(0, LIMIT - int(_load()["used"]))


static func consume() -> void:
	if CtPremium.is_premium_active():
		return
	var s := _load()
	var d := {"device_id": CtPremium.device_id(), "month": s["month"], "used": int(s["used"]) + 1}
	for p in _paths():
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_buffer(CtTrial._pack(d))
			f.close()
			CtTrial._bad.erase(p)
