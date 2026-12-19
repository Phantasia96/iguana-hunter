# 增量與腐化系統（farm/progression）

《外婆的配方》第一版的金錢、解鎖清單、改良飼料、每隻動物的隱藏腐化、夜間變異、狗的信任度和結局判定。

## 試玩

在編輯器打開 `farm/progression/demo/progression_demo.tscn`，按 **F6**。
右邊面板可以買升級、餵改良飼料、睡覺；右上角切換中文／English。

## 檔案

- `farm_progression.gd`：主要邏輯（`FarmProgression`），建議設成自動載入，名稱 `Progression`
- `unlock_data.gd`：解鎖清單與價格（只有資料，調數值改這裡）
- `farm_bridge.gd`：接到農場系統（`farm/systems/`）用的節點，放一個到農場場景就好
- `mutation_model.gd`：依腐化等級換模型（`farm_<動物>.glb` → `_c1/_c2/_c3`）
- `farm_i18n.gd`：載入翻譯檔；文字在 `farm/i18n/progression.csv`（英文、繁中）
- `tests/test_progression.gd`：自動測試
  `godot --headless --path . -s res://farm/progression/tests/test_progression.gd`

## 腐化怎麼算

- 每吃一次改良飼料，那隻動物的隱藏點數 +1，產品價值馬上 +25%（最多到下一級的倍率），外觀不變。
- 每晚睡覺擲一次機率。比目前等級多出的點數越多，機率越高：
  多 1 點 6%、2 點 25%、3 點 56%、4 點以上 95%。每升一級用掉 2 點。
  （農場裡每隻動物每天最多吃一次，所以大約 3 天變 1 級，10 天左右到 3 級。）
- 第一版最高 3 級（變異），產量倍率 1 / 1.5 / 2 / 3。
- 狗不會被改良。狗的信任度每晚往「100 − 平均腐化 × 35」靠近一半，所以反應慢一拍。
  60 以上開心、35 以上保持距離、15 以上不肯靠近、更低就逃走。
- 信任度 50 以上：狗會陪你打 Boss → 溫馨結局；否則詭異結局。

## 給其他工作線

- 農場系統：`FarmBridge` 會找群組 `farm_state`（用它的錢、背包、`night_settle`、存檔）和 `farm_animal`（聽 `fed` 訊號的 `feed:improved`，寫回 `corruption_points`、`corruption_level`、`value_mult`）。
- 戰鬥：淨化呼叫 `Progression.purify(id)`，擊倒呼叫 `Progression.remove_animal(id)`；Boss 戰用 `dog_joins_boss()` 和 `ending()`。
- 環境（霧、天空）：`Progression.environment_level()`（0–3）。
