# Loads the player's translation files (player/i18n/player.csv -> *.translation on import).
# Kept here so this module works without editing project.godot. When the project adds
# a shared translation list in Project Settings > Localization, this becomes a no-op.
class_name PlayerI18n
extends RefCounted

const FILES := ["res://player/i18n/player.en.translation", "res://player/i18n/player.zh_TW.translation"]
static var _done := false


static func load_translations() -> void:
	if _done:
		return
	_done = true
	for f in FILES:
		if ResourceLoader.exists(f):
			TranslationServer.add_translation(load(f))


## Tool id -> translation key: "seeds:carrot" -> "TOOL_SEEDS_CARROT".
static func tool_key(tool_id: String) -> String:
	return "TOOL_" + tool_id.to_upper().replace(":", "_")
