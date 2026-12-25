# 綠鬣蜥獵人（Godot 4 版）

第一人稱的綠鬣蜥狩獵增量遊戲：抓綠鬣蜥、裝上貨車、出售換裝備，目標是移除 100 萬隻。用 Godot 4.8 開發，使用 GDScript。

## 怎麼開啟

1. 安裝 Godot 4.8（一般版，不是 .NET 版）。
2. 打開 Godot，在專案管理員按「匯入」，選這個資料夾裡的 `project.godot`。
3. 第一次開啟會花一點時間匯入字型。
4. 按右上角的 ▶（或 F5）開始遊戲。

## 操作

- WASD 移動、Shift 衝刺、空白鍵跳
- 滑鼠瞄準、左鍵揮網
- 走到貨車旁邊會自動卸貨，按 F 出售
- Tab 選單（玩家、狗狗、綠鬣蜥、地區、故事、成就）
- Esc 暫停

## 檔案

- `scripts/data.gd`：獵人、裝備、地區、綠鬣蜥種類、成就、角色
- `scripts/story_data.gd`：劇情對話與綠鬣蜥小知識
- `scripts/game.gd`：遊戲狀態、經濟計算、存檔（存在 `user://save.json`）
- `scripts/world.gd`：河谷地形、水、樹、草地、天空與光影
- `scripts/models.gd`：綠鬣蜥、獵人、狗、無人機、卡車等模型（程式版本，以及讀取 `models/*.tscn` 的程式）
- `scripts/cute.gd`：卡通風格的樹、灌木、草、花與材質
- `models/`：每個模型的場景檔，可以在編輯器裡直接修改
- `showcase.tscn`：模型展示間
- `tools/export_models.tscn`：把程式產生的模型匯出成 `models/*.tscn`
- `scripts/main.gd`：玩家操作、綠鬣蜥與獵人的行為、遊戲迴圈
- `scripts/ui.gd`：介面
- `scripts/sfx.gd`：用程式合成的音效
- `tests/autotest.gd`：自動測試（`godot --path . -- --autotest <截圖資料夾>`）

## 看模型、改模型

**展示間**：在左下「檔案系統」雙擊 `showcase.tscn`，按 **F6**（執行目前場景）。
←/→ 切換模型，左鍵拖曳旋轉，滾輪縮放，空白鍵暫停旋轉。

**修改模型**：雙擊 `models/` 裡的檔案（例如 `hunter_dog.tscn`），就會在 3D 畫面打開。
- 點左邊場景樹裡的零件，用移動（W）、旋轉（E）、縮放（R）工具調整。
- 改顏色：點零件，右邊屬性面板找 `Material Override`，展開後改 `Albedo > Color`。
  同一種材質的零件會一起變色；只想改一個的話，在材質上按右鍵選「唯一化」（Make Unique）。
- 改完按 Ctrl+S 存檔，再按 F5 進遊戲就會看到。
- **不要改這些英文名字的節點**，遊戲靠它們做動畫：
  `Body`、`Head`、`Leg1~4`、`Tail1~7`、`Spark`、`Torso`、`Arm1~2`、`NetPole`、`TailWag`、`Rotor1~4`、`Beam`、`Net`、`Dish`、`Wheel1~4`、`Light1~2`。
  可以在它們底下新增或刪除零件（中文名字的節點都可以隨意改）。
- 改壞了想還原：刪掉那個 `.tscn`，遊戲會自動改用程式版本；或請 Claude 重新匯出。

模型檔對照：`iguana_baby` 幼蜥、`iguana_adult` 成蜥、`iguana_orange` 橘色雄蜥、`iguana_giant` 巨蜥、`iguana_gold` 金色綠鬣蜥、
`hunter_vol` 社區志工、`hunter_pro` 獵蜥達人、`hunter_dog` 捕蜥犬、`hunter_night` 夜間巡邏隊、`hunter_drone` 熱感應無人機、
`hunter_fence` 河道圍網、`hunter_lab` 生態研究站、`hunter_agency` 國家捕蜥署卡車、`net_viewmodel` 第一人稱捕網。

## 免費素材

- `assets/kenney_nature/`：Kenney Nature Kit（329 個樹、花、草、石頭、河岸等模型），CC0 授權，可免費商用，不強制標註（建議在製作名單寫上 Kenney）。授權見 `assets/kenney_nature/License.txt`。
- 在展示間按 **Tab** 切換到「Kenney 素材」就能逐一預覽。
- `assets/farm/`：新農場遊戲的Q版動物（牛、雞、豬、羊、小狗；牛是原本 `custom/chibi_cow.glb` 拆成零件加上動畫的版本），有待機和走路動畫。在展示間按 **Tab** 會先看到它們，按 **Q** 切換動畫。產生它們的 Blender 程式在 `blender/farm/`。

字型：Noto Sans TC，SIL Open Font License（見 `fonts/OFL.txt`）。

## 給朋友試玩的 Windows 版

`export_presets.cfg` 裡的「雞版試玩 Windows」會帶 `chicken_demo` 功能標籤，
`project.godot` 用 `run/main_scene.chicken_demo` 讓匯出的版本直接打開雞場主選單；
在編輯器按 F5 仍然是原本的 `main.tscn`。

自己匯出：編輯器 → 專案 → 匯出 → 選「雞版試玩 Windows」→ 匯出專案（第一次要先按「管理匯出範本」下載 4.8 範本）。
匯出的 exe 已經內嵌資料包，一個檔案就能玩。存檔在朋友電腦的 `%APPDATA%\Godot\app_userdata\十萬隻雞（試玩版）\`。
