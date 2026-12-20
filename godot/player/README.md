# 主角與第三人稱操作（player 模組）

這個資料夾是《外婆的配方》的主角：Q 版模型、移動、鏡頭、互動鍵、工具欄。
**不用改 `project.godot`**：按鍵和翻譯檔都在程式裡自動註冊。

## 試玩

在 Godot 左下「檔案系統」雙擊 `player/demo/player_demo.tscn`，按 **F6**。
點一下畫面抓住滑鼠，Esc 放開。F1 切換中文／英文。

| 按鍵 | 動作 |
|---|---|
| WASD | 移動（跟著鏡頭方向） |
| Shift | 跑步 |
| 空白鍵 | 跳 |
| 滑鼠 | 轉鏡頭（越肩視角，約 3 公尺） |
| 滾輪 | 切換快速欄（跟 1–5 一樣） |
| （自動） | 按 E 互動時鏡頭會稍微推近一下 |
| V | 切換越肩第三人稱／第一人稱（第一人稱時身體跟著準心轉，攻擊打準心方向） |
| E | 互動（最近、面前的東西） |
| 左鍵 | 使用手上的工具 |
| 1–5 | 切換工具 |
| Tab | 發出 `menu_requested` 訊號（給背包面板用） |

## 放進自己的場景

把 `player/player.tscn` 拖進場景就好，它自己帶鏡頭和介面（互動提示、工具欄）。
地面要有碰撞（StaticBody3D）。

## 放進農場場景

場景裡有農場介面（group `farm_hud`）時，主角會自動接上（`farm_link.gd`）：

- 提示和 5 格快速欄由農場介面顯示。快速欄放的是背包裡的物品（工具、種子、飼料…），在背包（Tab）裡把物品拖到快速欄就能裝備，拖回背包或按右鍵拿掉；空格 = 空手。快速欄存在存檔裡（`player_quick_bar`）。
- 開背包／商店／結算畫面時主角不會動；關掉後滑鼠自動回到鏡頭，不用再點一下。
- 目標選的是腳前約 1.1 公尺那一點最近的東西，所以種田時光圈會在面朝的那一格。

## 給其他工作線的介面

**可以互動的東西**（農場系統、動物、出貨箱…）：

```gdscript
func _ready():
    add_to_group("farm_interactable")

func get_interact_prompt(player) -> String:   # 已翻譯的文字；回傳 "" 表示現在不能互動
    return tr("PROMPT_FEED")

func interact(player) -> void:                # 按 E
    ...

func use_tool(tool_id: String, player) -> bool:   # 按左鍵（可省略）
    ...

func get_tool_prompt(tool_id: String, player) -> String:   # 左鍵提示（可省略），例如「鋤地」
    ...
```

主角會挑 2.6 公尺內、在面前、E 提示或左鍵提示不是空字串的最近一個。
畫面下方會顯示「[E] 摸摸　[左鍵] 餵食」。只有左鍵動作的東西（還沒鋤的田、食槽）也選得到。

**主角（`FarmPlayer`，在 group `"player"`）**

- `held_tool: String`：手上的工具 id（`"hand"`、`"hoe"`、`"watering_can"`、`"seeds:carrot"`、`"feed:hay"`…）
- `set_tools(ids: Array[String])`：設定 1–5 格的工具
- `set_input_enabled(on)`：開選單、對話、過場時關掉操作
- `set_first_person(on)` / `is_first_person()`，訊號 `view_changed(first_person)`
- `set_camera_tension(t)`：鏡頭氣氛，0 = 白天農場，1 = 晚上／地窖／打 Boss（鏡頭更低、更近、視野更窄，約 1 秒內慢慢變過去）。中間值也可以，例如腐化越高越接近 1
- `play_oneshot("interact" / "use_tool")`：播一次動作
- `ground_point()`：腳前 1.2 公尺的地面點（鋤地用）
- `tool_socket`：右手的掛點，工具模型掛在這裡
- 訊號：`interacted(target)`、`tool_used(tool_id, target, ground_point)`（target 可能是 null）、
  `held_tool_changed(tool_id)`、`target_changed(target, prompt)`、`menu_requested`

**外觀（`Look` 節點，`PlayerLook`）**：`hair_style`（Short / Bob / Ponytail / Buns）、
`hair_color`、`shirt_color`、`overalls_color`、`shoes_color`。在編輯器的屬性面板直接改就看得到。
`to_dict()` / `from_dict()` 給存檔用。

目前有的手持模型：鋤頭、澆水壺、種子、飼料、乾草叉、淨化噴霧槍、電擊棒（`assets/farm/farm_tool_*.glb`），切到對應工具就會拿在右手。

工具名稱的翻譯鍵：`"seeds:carrot"` → `TOOL_SEEDS_CARROT`，新工具請在 `i18n/player.csv` 加一行。

## 模型

`assets/farm/farm_player.glb`，由 `blender/farm/player.py` 產生：

```
blender -b -P blender/farm/player.py -- godot/assets/farm/farm_player.glb
```

動畫：`idle`、`walk`、`run`（循環）、`interact`（伸手）、`use_tool`（揮工具）。
不要改這些節點名字：`Body`、`Head`、`ArmL/ArmR`、`LegL/LegR`、`Hair_*`、`Ponytail`、`ToolSocket`；
材質 `Hair`、`Shirt`、`Overalls`、`Shoes` 是換色用的。

## 自動截圖測試

```
godot --path . res://player/tests/player_shots.tscn -- <截圖資料夾>
```
