# 載入戰鬥的翻譯檔（combat/i18n/combat.csv，Godot 匯入後會產生 .translation）。
# 用程式載入而不寫進 project.godot，避免跟其他工作線的翻譯設定互相衝突。
class_name CombatI18n
extends RefCounted

const FILES := ["res://combat/i18n/combat.en.translation", "res://combat/i18n/combat.zh_TW.translation"]
static var _done := false

static func ensure() -> void:
	if _done:
		return
	_done = true
	for f in FILES:
		if ResourceLoader.exists(f):
			TranslationServer.add_translation(load(f))
		else:
			push_warning("找不到翻譯檔：%s（請在 Godot 編輯器開一次專案讓它匯入）" % f)
