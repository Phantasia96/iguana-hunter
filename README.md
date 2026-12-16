# 綠鬣蜥獵人

以綠鬣蜥為主題的 3D 狩獵增量遊戲。點擊河岸上的綠鬣蜥捕捉、賺賞金，僱用志工、獵蜥達人、捕蜥犬、夜間巡邏隊、無人機、河道圍網、研究站和捕蜥卡車，牠們會在場景裡實際走動並抓綠鬣蜥。再用裝備升級、解鎖新地區，並用生態修復取得永久加成。

線上遊玩：https://phantasia96.github.io/iguana-hunter/

- `index.html`、`game.js`：3D 版（使用 three.js r149，MIT 授權，`three.min.js`）
- `classic.html`：2D 經典版
- `fps.html`、`fps.js`：第一人稱試玩版（電腦版，WASD＋滑鼠）。`fps.js` 由 `python3 src/build_fps.py` 從 `game.js` 的共用部分和 `src/fps-*.js` 組合產生。
