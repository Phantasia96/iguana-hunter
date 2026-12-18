# 戰鬥（第一版）

![預覽：夜晚衝撞、暈倒選擇、淨化後、擊倒後](preview.png)

《外婆的配方》的戰鬥系統。第一版範圍：**鋤頭近戰、一種晚上會攻擊的變異動物、擊倒與淨化**。母體 Boss 留到之後的版本，但架構已經預留。

## 試玩

在 Godot 左下「檔案系統」雙擊 `combat/combat_test.tscn`，按 **F6**。

- WASD 移動、Shift 跑、按住右鍵拖曳轉鏡頭、滾輪縮放
- 左鍵揮鋤頭
- 小豬暈倒時：**左鍵** 再打一下＝擊倒；**按住 E** 2.5 秒＝淨化（用掉一瓶淨化劑）
- N 切換白天／夜晚（白天小豬不會攻擊）、R 重來、L 切換中英文

自動測試加截圖：
`godot --path . res://combat/combat_test.tscn -- --combat-shots <截圖資料夾>`（最後印出 `COMBAT_TEST PASS`）

## 玩法規則

| 狀態 | 發生什麼 |
|---|---|
| 平靜 | 白天，或腐化未滿 3 級：慢慢晃 |
| 盯上 | 晚上、玩家在 14 公尺內：走過來 |
| 預告 | 距離 5.5 公尺：原地發抖、眼睛發紅光 0.75 秒（玩家該閃了） |
| 衝撞 | 直線衝 0.7 秒，撞到扣 1 點體力並擊退 |
| 喘氣 | 衝完停 1.2 秒，最好的反擊時機 |
| 暈倒 | 體力 4 → 0：倒在地上冒星星 8 秒，玩家選擊倒或淨化；都不做就半血站起來 |
| 擊倒 | 動物消失，掉一個稀有素材（小豬是「變異皮」） |
| 淨化 | 換回可愛的模型，腐化歸零，不再攻擊 |

鋤頭：1 點傷害、距離 2.2 公尺、前方 110°，舉起 0.22 秒、打下 0.12 秒、收回 0.38 秒（慢但穩）。數值都在檔案最上面的 `@export`，可以在編輯器右邊直接調。

## 檔案

- `scripts/hoe_weapon.gd`（`HoeWeapon`）：鋤頭模型與揮擊判定
- `scripts/mutated_animal.gd`（`MutatedAnimal`）：變異動物的行為；豬、牛、羊、雞都能用（`species`）
- `scripts/combat_health.gd`（`CombatHealth`）：生命值，玩家、動物、Boss 共用
- `scripts/combat_hooks.gd`（`CombatHooks`）：跟其他系統的接點（見下面）
- `scripts/combat_i18n.gd`：載入翻譯
- `i18n/combat.csv`：所有文字（英文、繁中）。要加語言就多一欄，例如 `ja`
- `scripts/combat_test_player.gd`、`scripts/combat_test.gd`、`combat_test.tscn`：測試場景，用臨時主角

## 怎麼接到其他工作線

**主角與操作**：主角加入 `"player"` 群組，並有 `take_hit(damage, from_pos, attacker)`。拿鋤頭時把 `HoeWeapon` 掛在手上，左鍵呼叫 `swing()`。按住 E 時對 `CombatTestPlayer.find_purifiable(self)` 找到的動物呼叫 `begin_purify(self)`，放開呼叫 `cancel_purify()`。可以照抄 `combat_test_player.gd`。

**農場系統／增量與腐化**：遊戲開始時替換 `CombatHooks` 的函式：

```gdscript
CombatHooks.is_night = func(): return DayNight.is_night()
CombatHooks.purifier_count = func(): return Inventory.count("purifier")
CombatHooks.consume_purifier = func(): return Inventory.remove("purifier", 1)
CombatHooks.on_animal_defeated = func(id, drops): Farm.remove_animal(id); for d in drops: Inventory.add(d)
CombatHooks.on_animal_purified = func(id): Corruption.reset_animal(id)
```

在農場產生動物時，腐化 3 級以上的用 `MutatedAnimal`（設定 `animal_id`、`species`、`corruption_level`）。

**翻譯**：`CombatI18n.ensure()` 在執行時載入戰鬥的翻譯檔，不改 `project.godot`，避免和其他工作線衝突。之後如果統一成一個翻譯檔，把 `combat.csv` 的內容搬過去即可，key 都以 `COMBAT_` 開頭。

## 往母體 Boss 擴充（之後的版本）

- 母體用 `CombatHealth`，加入 `"combat_target"` 群組並實作 `take_hit`，鋤頭和之後的武器不用改就能打。
- 攻擊招式沿用「預告 → 出招 → 喘氣」的節奏，讓玩家看得懂、閃得掉。
- 強度跟全農場總腐化掛勾：`max_hp`、招式數量、體型用腐化值算。
- 結局：打到暈倒後，狗在場（低腐化）可以淨化外婆＝溫馨結局；狗不在只能擊倒＝詭異結局。這跟小豬的「擊倒 vs 淨化」是同一個機制。
