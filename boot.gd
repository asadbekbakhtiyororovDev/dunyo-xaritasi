extends Node
# Ishga tushishda GitHub Releases'dan yangilanishni tekshiradi (update.pck).

const BASE := "https://github.com/asadbekbakhtiyororovDev/dunyo-xaritasi/releases/latest/download/"
const PACK := "user://update.pck"
const INFO := "user://update.txt"   # yuklangan paket versiyasi
const GUARD := "user://booting"     # yomon yangilanishdan himoya

var label: Label

func _ready() -> void:
	label = Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = "..."
	add_child(label)
	RenderingServer.set_default_clear_color(Color.BLACK)
	var built := FileAccess.get_file_as_string("res://version.txt").to_int()
	var saved := FileAccess.get_file_as_string(INFO).to_int() if FileAccess.file_exists(INFO) else 0
	# oldingi safar ilova ochilmay qolgan bo'lsa yoki APK yangiroq bo'lsa, paketni o'chiramiz
	if FileAccess.file_exists(GUARD) or saved <= built:
		DirAccess.remove_absolute(PACK)
		DirAccess.remove_absolute(INFO)
		saved = 0
	if not OS.has_feature("editor"):
		await update(maxi(built, saved))
		if FileAccess.file_exists(PACK):
			FileAccess.open(GUARD, FileAccess.WRITE).store_string("1")
			ProjectSettings.load_resource_pack(PACK)
	get_tree().change_scene_to_file.call_deferred("res://main.tscn")

func update(current: int) -> void:
	var info: Variant = JSON.parse_string((await download(BASE + "version.json", 6)).get_string_from_utf8())
	if not info is Dictionary or int(info.get("version", 0)) <= current:
		return
	label.text = "Yangilanmoqda... / Updating..."
	var data := await download(BASE + "update.pck", 90)
	if data.is_empty():
		return
	var file := FileAccess.open(PACK + ".tmp", FileAccess.WRITE)
	file.store_buffer(data)
	file.close()
	if FileAccess.get_sha256(PACK + ".tmp") != info.get("sha256", ""):
		DirAccess.remove_absolute(PACK + ".tmp")
		return
	DirAccess.rename_absolute(PACK + ".tmp", PACK)
	FileAccess.open(INFO, FileAccess.WRITE).store_string(str(int(info.version)))

func download(url: String, timeout: float) -> PackedByteArray:
	var http := HTTPRequest.new()
	http.timeout = timeout
	add_child(http)
	var body := PackedByteArray()
	if http.request(url) == OK:
		var r: Array = await http.request_completed
		if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			body = r[3]
	http.queue_free()
	return body
