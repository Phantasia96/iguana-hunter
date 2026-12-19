## 雜貨攤：按 E 打開商店（由 FarmHUD 顯示）。
## 要賣什麼由 FarmState.shop_items 決定，增量系統解鎖時往裡面加。
class_name ShopStand
extends Node3D

signal open_shop(stand: ShopStand)

func _enter_tree() -> void:
	add_to_group("farm_interactable")

func _ready() -> void:
	var sign_path := FarmData.FARM + "farm_sign.glb"
	if get_child_count() == 0 and ResourceLoader.exists(sign_path):
		var s: Node3D = (load(sign_path) as PackedScene).instantiate()
		s.scale = Vector3.ONE * 1.4
		add_child(s)
	FarmMesh.add_solid(self, 0.7)

func get_interact_prompt(_player = null) -> String:
	return tr("PROMPT_SHOP")

func get_tool_prompt(_tool_id: String, _player = null) -> String:
	return ""

func interact(_player = null) -> bool:
	open_shop.emit(self)
	for hud in get_tree().get_nodes_in_group("farm_hud"):
		hud.open_shop()
	return true

func use_tool(_tool_id: String, _player = null) -> bool:
	return false
