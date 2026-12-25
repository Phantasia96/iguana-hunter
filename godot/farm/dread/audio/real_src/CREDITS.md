# 真實雞叫錄音來源

這個資料夾裡的錄音全部來自 **BigSoundBank**（LaSonothèque），錄音者 **Joseph Sardin**，
授權 **CC0 1.0（公眾領域）**：可商用、可修改、可再散布，不需要標示作者（我們還是標上，表示感謝）。
授權說明：https://bigsoundbank.com/licenses.html

| 檔案 | 原始音效 | 編號 | 原始網址 |
|---|---|---|---|
| `henhouse.ogg` | Henhouse（雞舍環境） | #0282 | https://bigsoundbank.com/henhouse-s0282.html |
| `hens_lay.ogg` | Hens Lays（一群母雞下蛋叫） | #0978 | https://bigsoundbank.com/hens-lays-s0978.html |
| `hen_lays.ogg` | Hen lays #2（單隻母雞） | #0976 | https://bigsoundbank.com/hen-lays-2-s0976.html |
| `hen_annoyed.ogg` | Annoyed Hen（生氣的母雞） | #0453 | https://bigsoundbank.com/annoyed-hen-s0453.html |

這幾個檔案是從 GitHub 上 itsJito/ProjectRPG 專案轉存的副本取得（該專案的 CREDITS.txt 註明同樣的來源、編號和 CC0 授權），
因為建置環境連不到 bigsoundbank.com。

遊戲裡用到的雞叫（`../loop_flock.ogg`、`../cluck_*.wav`、`../buk_*.wav`、`../squawk.wav`）
都由 `../make_chicken_real.py` 從這些錄音剪接、混音產生。其他音效和配樂仍是 `../make_audio.py` 合成的。
