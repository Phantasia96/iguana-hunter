# 載入農場翻譯檔（farm/i18n/*.csv 匯入後的 .translation）。
# 之後若在專案設定的「本地化 → 翻譯」裡加好了，這裡就不會重複加。
class_name FarmI18n
extends RefCounted

const FILES := [
	"res://farm/i18n/progression.en.translation",
	"res://farm/i18n/progression.zh_TW.translation",
]
static var _loaded := false

static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var listed: PackedStringArray = ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray())
	for f in FILES:
		if f in listed or not ResourceLoader.exists(f):
			continue
		TranslationServer.add_translation(load(f))

# tr 加上 {n} 代入，例如 FarmI18n.f("UI_MONEY", 120)
static func f(key: String, n = null) -> String:
	var s := TranslationServer.translate(key)
	return s.replace("{n}", str(n)) if n != null else s
