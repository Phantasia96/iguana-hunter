# 農場Q版動物（Blender 程式產生）

這裡的 Python 檔用 Blender 產生 `godot/assets/farm/` 裡的模型。每隻動物都由圓滾滾的零件組成，有兩段動畫：

- `idle`：待機（呼吸、搖頭、搖尾巴）
- `walk`：走路

動畫是節點動畫，Godot 匯入後會有 `AnimationPlayer`。遊戲裡播放時記得設成循環：
`anim_player.get_animation("walk").loop_mode = Animation.LOOP_LINEAR`

## 重新產生

需要 Blender 4.4 以上（或 `pip install bpy`）：

```
blender -b -P blender/farm/pig.py -- godot/assets/farm/farm_pig.glb
blender -b -P blender/farm/cow.py -- godot/assets/custom/chibi_cow.glb godot/assets/farm/farm_cow.glb
```

會動的節點名字（`Body`、`Head`、`Tail`、`Leg1~4`、`LegL/LegR`、`WingL/WingR`、`EarL/EarR`）不要改，動畫靠它們。
