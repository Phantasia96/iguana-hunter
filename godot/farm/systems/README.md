# 農場系統（種植、養殖、日夜、背包、出貨、存檔）

《外婆的配方》第一版的農場系統。所有程式都在 `farm/systems/`，不改專案設定，也不加 autoload。

## 試玩

在 Godot 打開 `farm/systems/demo/farm_systems_demo.tscn`，按 **F6**。

- WASD 移動、Shift 跑、按住右鍵拖曳轉鏡頭
- **E** 互動（收產品、摸動物、收成、出貨、睡覺、開商店）
- **左鍵** 用手上的工具（翻土、澆水、播種、倒飼料）
- **1–5** 或**滾輪**換快速欄、**Tab** 背包（格子，可拖曳換位置；拖到下方快速欄就能裝備）、**F2** 切換中英文

（demo 裡的藍色小人是測試用主角，正式主角在 `player/` 那條線。）

## 一天的流程

1. 鋤頭翻土 → 種子播種 → 澆水壺澆水。有澆水的那晚作物才會長一天。
2. 乾草倒進食槽，整欄還沒吃的動物都吃到；多的留在槽裡，隔天早上自動餵。也可以拿在手上單獨餵一隻。
3. 吃飽的動物隔天早上頭上出現泡泡，按 E 收產品。每天摸一摸會加好感，好感 6 以上改產高級品（大雞蛋、濃醇牛奶、細羊毛）。沒吃飽會掉好感。
4. 產品按 E 放進出貨箱，睡覺時結算成錢。
5. 床按 E 睡覺；凌晨 2 點沒睡會昏倒，扣一點醫藥費。睡覺後自動存檔。

| 動物 | 產品 | 幾天一次 |
|---|---|---|
| 雞 | 雞蛋 / 大雞蛋 | 1 |
| 豬 | 松露 | 2 |
| 羊 | 羊毛 / 細羊毛 | 3 |
| 牛 | 牛奶 / 濃醇牛奶 | 1 |
| 狗 | 不產東西、不吃飼料（不會被改良） | – |

| 作物 | 幾天成熟 | 種子價 | 賣價 |
|---|---|---|---|
| 紅蘿蔔 | 3 | 20 | 45 |
| 蕪菁 | 4 | 30 | 70 |
| 小麥 | 2 | 10 | 30 ×2 |
| 南瓜 | 6 | 80 | 180 |

數字都在 `farm_data.gd`，直接改就好。

## 檔案

| 檔案 | 內容 |
|---|---|
| `farm_data.gd` | 物品、作物、動物的數值表 |
| `farm_state.gd` | 中心節點：錢、背包、時鐘、睡覺結算、存檔 |
| `farm_clock.gd` | 遊戲時鐘（6:00 到 24:00 約現實 10 分鐘） |
| `farm_sky.gd` | 日夜光影與畫面氣氛：太陽、有雲和星星的天空、環境光、霧、調色、暗角。白天是暖色繪本風，入夜（或 `extra_tension = 1`，地窖／Boss 用）漸漸變成陰鬱童話風 |
| `farm_scenery.gd` | 農場的景：地面材質和泥土小路、隨風擺動的草叢、外圍樹林、石頭／樹樁／蘑菇／花、晚上會亮的燈籠。位置由 demo 的 `_build_scenery()` 設定 |
| `look/` | 地面、草、天空、全螢幕後處理的 shader；`preview.jpg` 是改版前後對比 |
| `farm_inventory.gd` | 背包 |
| `crop_plot.gd` / `farm_field.gd` | 一格田 / 一整塊田 |
| `farm_animal.gd` / `farm_pen.gd` / `feed_trough.gd` | 動物 / 動物圈 / 食槽 |
| `shipping_bin.gd` / `shop_stand.gd` / `farm_bed.gd` | 出貨箱 / 雜貨攤 / 床 |
| `farm_hud.gd` | 介面（時間、錢、工具列、背包、商店、結算畫面） |
| `i18n/farm_systems.csv` | 中英文翻譯（加語言就多加一欄） |
| `tests/farm_autotest.gd` | 自動測試 |

## 給其他工作線的介面

**主角操作**：會互動的節點都在 group `farm_interactable`，有這四個方法：
`get_interact_prompt(player)`（E 的提示，空字串 = 現在沒事做）、`interact(player)`、
`get_tool_prompt(tool_id, player)`（左鍵的提示）、`use_tool(tool_id, player)`。
工具 id：`hand`、`hoe`、`watering_can`、`seeds:carrot`、`feed:hay`…
介面可以呼叫 `FarmHUD.set_prompt(text)`、`set_hotbar(tools, selected)`。

**增量與腐化**：`FarmState.find(node)` 拿到中心節點。
- 錢：`money`、`add_money()`、`spend_money()`、`money_changed`
- 背包：`inventory.add/remove/count`
- 商店清單：`shop_items`（解鎖時往裡加）
- 結算：`night_settle(day)` 在動物產出之前發出；`day_started(day, report)` 在早上發出
- 動物（group `farm_animal`）：`species`、`animal_id`（存讀檔不變）、`corruption_points`、
  `corruption_level`（0–4，設定後自動換成 `farm_<動物>_c<N>.glb`）、`value_mult`（產品價值倍率）、
  `fed(animal, item_id)` 訊號。改良飼料 id 是 `feed:improved`。
- 自動澆水：`FarmField.auto_water = true`；市集加價：`ShippingBin.price_mult`
- 天空變紅：`FarmSky.tint_amount`（0–1）
- 主角鏡頭：`FarmSky` 會在 19–21 點把主角的 `set_camera_tension` 從 0 拉到 1；地窖或 Boss 戰可以設 `FarmSky.extra_tension = 1`
- 存檔：`FarmState.register_saveable(key, obj)`，obj 要有 `get_save_data()` 和 `load_save_data(d)`

## 自動測試

```
godot --path . res://farm/systems/demo/farm_systems_demo.tscn -- --farmtest <截圖資料夾>
```

會跑 5 天的流程（種田、餵食、收成、出貨、睡覺、存讀檔、凌晨昏倒），檢查 37 項結果並截圖。

## 調畫面

- 日夜的顏色、亮度在 `farm_sky.gd` 的 `KEYS`；白天和陰鬱兩組調色（飽和度、霧、暗角、顆粒）在 `DAY_LOOK`、`GLOOM_LOOK`。
- 草的顏色、樹林顏色、燈籠顏色和亮度是 `FarmScenery` 的 export 變數。
- 前後對比截圖：`godot --path . res://tools/look/look_preview.tscn -- --out /tmp/look`（加 `--tension` 看地窖／Boss 的樣子）。
