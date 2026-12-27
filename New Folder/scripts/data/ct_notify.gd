class_name CtNotify
extends RefCounted

const DELAY_SEC := 24 * 3600
const TASK := "CreTsuReminder"
const HELPER := "art.rationatsu.cretsu.notify.NotifHelper"
const SOUND_BIN := "res://assets/sfx/notify/cretsu_notify.bin"
const TITLE := "CreTsu"
const BODY := "%s Belum nih, Selesaikan Wip Mu Artist! Jangan Jadi Pemalas!"
const FALLBACK_NAME := "Karya"
const NY_URL := "https://rationatsu-art.itch.io/newyear2027"
const NY_BODY := "Diskon Game 100%! https://rationatsu-art.itch.io/newyear2027"
const NY_FLAG := "user://ny2027.flag"


static func ny_target() -> int:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var utc := int(Time.get_unix_time_from_datetime_dict({"year": 2027, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0}))
	return utc - bias * 60


static func ny_secs_left() -> int:
	return ny_target() - int(Time.get_unix_time_from_system())


static func ny_done() -> bool:
	return FileAccess.file_exists(NY_FLAG)


static func ny_mark() -> void:
	var f := FileAccess.open(NY_FLAG, FileAccess.WRITE)
	if f != null:
		f.store_string("1")
		f.close()


static func ny_due() -> bool:
	var left := ny_secs_left()
	return left <= 0 and left > -31 * 86400 and not ny_done()


static func ny_toast_now() -> void:
	if not bool(CtSettings.g("remind_on")):
		return
	match OS.get_name():
		"Windows":
			var ps := _win_write_toast_script(NY_BODY)
			if ps != "":
				OS.create_process("powershell.exe", ["-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", ps])
		"Android":
			_android_schedule(1, NY_BODY)


static func supported() -> bool:
	var n := OS.get_name()
	return n == "Windows" or n == "Android"


static func enabled() -> bool:
	return supported() and bool(CtSettings.g("remind_on"))


static func project_name(cur: String) -> String:
	var n := cur.strip_edges().replace("\n", " ")
	if n != "" and n != "Edit UI":
		CtSettings.set_v("remind_name", n)
		return n
	var saved := String(CtSettings.g("remind_name")).strip_edges()
	return saved if saved != "" else FALLBACK_NAME


static func touch(cur_name: String, wait := false, delay := DELAY_SEC) -> bool:
	if not enabled():
		return false
	var body := BODY % project_name(cur_name)
	var ny_left := ny_secs_left()
	if ny_left > 0 and ny_left <= delay and not ny_done():
		delay = ny_left
		body = NY_BODY
	match OS.get_name():
		"Android":
			return _android_schedule(delay, body)
		"Windows":
			return _win_schedule(delay, body, wait)
	return false


static func disable() -> void:
	match OS.get_name():
		"Android":
			var h: Object = _helper()
			var rt: Object = _runtime()
			if h != null and rt != null:
				h.cancel(rt.getApplicationContext())
		"Windows":
			OS.create_process("powershell.exe", ["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-Command",
				"Unregister-ScheduledTask -TaskName '%s' -Confirm:$false -ErrorAction SilentlyContinue" % TASK])


static func request_permission() -> void:
	if OS.get_name() == "Android" and not OS.has_feature("editor"):
		OS.request_permission("android.permission.POST_NOTIFICATIONS")


static func test(cur_name: String, quick := false) -> String:
	if not OS.is_debug_build():
		return "Hanya tersedia di build debug."
	if not supported():
		return "Notifikasi hanya untuk Windows & Android."
	var body := BODY % project_name(cur_name)
	if OS.get_name() == "Android":
		if OS.has_feature("editor"):
			return "Mode editor: kode Java belum ikut. Export APK (Gradle build) lalu tes dari APK."
		request_permission()
		var secs := 60 if quick else 5
		if _android_schedule(secs, body):
			return "Android: notifikasi muncul %d detik lagi. Tekan Home / keluar dari aplikasi untuk melihatnya." % secs
		return "Gagal: kelas NotifHelper tidak ditemukan. Pastikan APK dibuild dengan Gradle + addon cretsu_notify aktif (lihat logcat)."
	if quick:
		return "Windows: tugas terjadwal 60 dtk lagi." if _win_schedule(60, body, true) else "Windows: gagal menjadwalkan."
	var ps := _win_write_toast_script(body)
	if ps == "":
		return "Windows: gagal menulis skrip."
	OS.create_process("powershell.exe", ["-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", ps])
	return "Windows: notifikasi + suara dikirim sekarang."


static func _runtime() -> Object:
	if Engine.has_singleton("AndroidRuntime"):
		return Engine.get_singleton("AndroidRuntime")
	return null


static var _h_tried := false
static var _h_cache: Object = null


static func _helper() -> Object:
	if OS.get_name() != "Android" or OS.has_feature("editor"):
		return null
	if not _h_tried:
		_h_tried = true
		_h_cache = JavaClassWrapper.wrap(HELPER)
	return _h_cache


static func _android_schedule(secs: int, body: String) -> bool:
	var rt: Object = _runtime()
	var h: Object = _helper()
	if rt == null or h == null:
		return false
	h.schedule(rt.getApplicationContext(), secs, TITLE, body)
	return true


static func _q(s: String) -> String:
	return "'" + s.replace("'", "''") + "'"


static func _dir() -> String:
	var d := ProjectSettings.globalize_path("user://notify")
	DirAccess.make_dir_recursive_absolute(d)
	return d


static func _write_ps(path: String, text: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	f.store_buffer(text.to_utf8_buffer())
	f.close()
	return true


static func _win_sound() -> String:
	var dst := _dir().path_join("cretsu_notify.mp3")
	if not FileAccess.file_exists(dst):
		var data := FileAccess.get_file_as_bytes(SOUND_BIN)
		var f := FileAccess.open(dst, FileAccess.WRITE)
		if f != null:
			f.store_buffer(data)
			f.close()
	return dst


static func _win_write_toast_script(body: String) -> String:
	var path := _dir().path_join("notify.ps1")
	var sound := _win_sound()
	var txt := """$ErrorActionPreference = 'SilentlyContinue'
$title = %s
$body = %s
$sound = %s
[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null
$t = [Security.SecurityElement]::Escape($title)
$b = [Security.SecurityElement]::Escape($body)
$xml = New-Object Windows.Data.Xml.Dom.XmlDocument
$xml.LoadXml("<toast><visual><binding template='ToastGeneric'><text>$t</text><text>$b</text></binding></visual><audio silent='true'/></toast>")
$toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
$id = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\\WindowsPowerShell\\v1.0\\powershell.exe'
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($id).Show($toast)
Add-Type -AssemblyName presentationCore
$p = New-Object System.Windows.Media.MediaPlayer
$p.Open([Uri]$sound)
Start-Sleep -Milliseconds 400
$p.Play()
Start-Sleep -Seconds 4
""" % [_q(TITLE), _q(body), _q(sound)]
	return path if _write_ps(path, txt) else ""


static func _win_schedule(secs: int, body: String, wait: bool) -> bool:
	var ps := _win_write_toast_script(body)
	if ps == "":
		return false
	var reg := _dir().path_join("register.ps1")
	var arg := '-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%s"' % ps
	var txt := """$ErrorActionPreference = 'SilentlyContinue'
$a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument %s
$t = New-ScheduledTaskTrigger -Once -At (Get-Date).AddSeconds(%d)
$s = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 2)
Register-ScheduledTask -TaskName '%s' -Action $a -Trigger $t -Settings $s -Force | Out-Null
""" % [_q(arg), secs, TASK]
	if not _write_ps(reg, txt):
		return false
	var args := PackedStringArray(["-NoProfile", "-NonInteractive", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", reg])
	if wait:
		return OS.execute("powershell.exe", args, [], false, false) == 0
	return OS.create_process("powershell.exe", args) > 0
