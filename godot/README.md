# 綠鬣蜥獵人（Godot 4 版）

第一人稱的綠鬣蜥狩獵增量遊戲。用 Godot 4.8 開發，使用 GDScript。

## 怎麼開啟

1. 安裝 Godot 4.8（一般版，不是 .NET 版）。
2. 打開 Godot，在專案管理員按「匯入」，選這個資料夾裡的 `project.godot`。
3. 第一次開啟會花一點時間匯入字型。
4. 按右上角的 ▶（或 F5）開始遊戲。

## 操作

- WASD 移動、Shift 衝刺、空白鍵跳
- 滑鼠瞄準、左鍵揮網
- Tab 管理選單（獵人、裝備、地區、故事、成就）
- Esc 暫停

## 檔案

- `scripts/data.gd`：獵人、裝備、地區、綠鬣蜥種類、成就、角色
- `scripts/story_data.gd`：劇情對話與綠鬣蜥小知識
- `scripts/game.gd`：遊戲狀態、經濟計算、存檔（存在 `user://save.json`）
- `scripts/world.gd`：河谷地形、水、樹、草地、天空與光影
- `scripts/models.gd`：綠鬣蜥、獵人、狗、無人機、卡車等模型
- `scripts/main.gd`：玩家操作、綠鬣蜥與獵人的行為、遊戲迴圈
- `scripts/ui.gd`：介面
- `scripts/sfx.gd`：用程式合成的音效
- `tests/autotest.gd`：自動測試（`godot --path . -- --autotest <截圖資料夾>`）

字型：Noto Sans TC，SIL Open Font License（見 `fonts/OFL.txt`）。
