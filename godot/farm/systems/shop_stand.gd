## 雜貨攤：按 E 打開商店（由 FarmHUD 顯示）。
## 要賣什麼由 FarmState.shop_items 決定，增量系統解鎖時往裡面加。
class_name ShopStand
extends Node3D

signal open_shop(stand: ShopStand)

func _enter_tree() -> void:
	add_to_group("farm_interactable")

var _sign: Label3D

func _ready() -> void:
	# 有頂棚的小攤子（模型庫的 farm_market_stall），沒有的話用木牌
	var path := FarmData.FARM + "farm_market_stall.glb"
	if not ResourceLoader.exists(path):
		path = FarmData.FARM + "farm_sign.glb"
	if get_child_count() == 0 and ResourceLoader.exists(path):
		var s: Node3D = (load(path) as PackedScene).instantiate()
		s.name = "Stall"
		s.scale = Vector3.ONE * 1.5
		add_child(s)
		s.position.y = -FarmMesh.local_aabb(s).position.y * s.scale.y
	FarmMesh.add_solid(self, 0.9)
	# 大大的招牌，遠遠就看得到
	_sign = Label3D.new()
	_sign.text = "SHOP_SIGN"
	_sign.font_size = 120
	_sign.outline_size = 28
	_sign.modulate = Color(1.0, 0.92, 0.6)
	_sign.outline_modulate = Color(0.45, 0.25, 0.18)
	_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_sign.position.y = FarmMesh.local_aabb(self).end.y + 0.35
	add_child(_sign)
	var coin := Label3D.new()
	coin.text = "$"
	coin.font_size = 150
	coin.outline_size = 30
	coin.modulate = Color(1.0, 0.8, 0.3)
	coin.outline_modulate = Color(0.45, 0.25, 0.18)
	coin.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	coin.position.y = _sign.position.y + 1.0
	coin.name = "Coin"
	add_child(coin)

func _process(delta: float) -> void:
	var coin := get_node_or_null("Coin") as Label3D
	if coin:
		coin.position.y += sin(Time.get_ticks_msec() * 0.003) * 0.003
		coin.rotation.y += delta * 2.0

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
