# 農場Q版動物（Blender 程式產生）

這裡的 Python 檔用 Blender 產生 `godot/assets/farm/` 裡的模型。每隻動物都由圓滾滾的零件組成，有兩段動畫：

- `idle`：待機（呼吸、搖頭、搖尾巴）
- `walk`：走路

動畫是節點動畫，Godot 匯入後會有 `AnimationPlayer`。遊戲裡播放時記得設成循環：
`anim_player.get_animation("walk").loop_mode = Animation.LOOP_LINEAR`

## 場景物件

`props.py` 產生穀倉、筒倉、風車、圍欄、柵門、乾草、木牌、木桶、木箱、花箱、雛菊、草叢、樹、灌木。
會動的有：風車 `spin`（扇葉轉動）、柵門 `open`（開關門）、樹 `sway`（樹冠輕晃）。
圍欄每段 2 公尺，只有左邊一根柱子，一段接一段排（間隔 2）就不會重疊，最右邊再放一個 `farm_fence_post` 收尾。

```
blender -b -P blender/farm/props.py -- godot/assets/farm            # 全部
blender -b -P blender/farm/props.py -- godot/assets/farm barn silo  # 只做某幾個
```

`scene.py` 會把所有模型排成一張預覽圖。

## 變異動物與母體

`corrupt.py` 定義腐化 1–3 級的變化，雞、豬、羊、牛的腳本讀環境變數 `CORR` 決定等級：

- 1 微妙：顏色微微發灰、眼睛沒有反光、沒有腮紅，待機時歪頭盯著看
- 2 不對勁：更灰、額頭多一隻眼、嘴巴裂一條縫，待機時會突然抽一下
- 3 變異：灰紫色、紅色發光瞳孔、滿口尖牙、身上長肉瘤和眼睛、身體腫脹，一直在抖

```
CORR=3 blender -b -P blender/farm/pig.py -- godot/assets/farm/farm_pig_c3.glb
```

狗不會變異（企劃設定）。

`grandma.py` 是Q版外婆（`idle`、`walk`）。

`player.py` 是主角：中性 Q 版，四種髮型（`Hair_Short`、`Hair_Bob`、`Hair_Ponytail`、`Hair_Buns`），材質 `Hair`／`Shirt`／`Overalls`／`Shoes` 在遊戲裡換色，動畫 `idle`、`walk`、`run`、`interact`、`use_tool`。說明見 `godot/player/README.md`。

`boss.py` 是最終 Boss「母體」，也就是被自己的改良配方吞掉的外婆：頭頂長出戴著紅色鏡片眼鏡的外婆頭，兩側伸出穿著洋裝袖子的手臂，身上融合了所有動物的特徵（牛斑、羊毛、雞冠、豬耳、牛角），有 `idle`（呼吸、眼睛亂轉、觸根蠕動）和 `attack`（往前撲、嘴巴張大）兩段動畫。

## 重新產生

需要 Blender 4.4 以上（或 `pip install bpy`）：

```
blender -b -P blender/farm/pig.py -- godot/assets/farm/farm_pig.glb
blender -b -P blender/farm/cow.py -- godot/assets/custom/chibi_cow.glb godot/assets/farm/farm_cow.glb
```

會動的節點名字（`Body`、`Head`、`Tail`、`Leg1~4`、`LegL/LegR`、`WingL/WingR`、`EarL/EarR`）不要改，動畫靠它們。
