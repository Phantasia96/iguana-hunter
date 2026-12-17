# 遊戲資料：獵人、裝備、地區、綠鬣蜥種類、成就、角色
extends Node

const SD = preload("res://scripts/story_data.gd")

const HUNTERS = [
	{id="vol", n="社區志工", d="拿著捕網在河堤巡邏的熱心鄰居", c=15.0, r=0.1, cap=6, cd=4.5},
	{id="pro", n="獵蜥達人", d="跑得快、徒手抓蜥的在地高手", c=100.0, r=1.0, cap=5, cd=2.6},
	{id="dog", n="捕蜥犬", d="嗅覺靈敏，撲向草叢裡的綠鬣蜥", c=1100.0, r=8.0, cap=5, cd=2.0},
	{id="night", n="夜間巡邏隊", d="戴著頭燈，照到就抓", c=12000.0, r=47.0, cap=5, cd=2.8},
	{id="drone", n="熱感應無人機", d="從空中鎖定，連水裡的也逃不掉", c=130000.0, r=260.0, cap=4, cd=2.4},
	{id="fence", n="河道圍網", d="沿河岸架設，上岸的綠鬣蜥會被攔下", c=1.4e6, r=1400.0, cap=6, cd=3.0},
	{id="lab", n="生態研究站", d="定期發出掃描波，一次抓好幾隻", c=2e7, r=7800.0, cap=1, cd=4.0},
	{id="agency", n="國家捕蜥署", d="捕蜥卡車繞場巡邏，路過就收", c=3.3e8, r=44000.0, cap=3, cd=1.2},
]

# e: 效果清單 [種類, 數值, 對象]；req: 需要擁有 5 位以上的獵人
const UPG = [
	{id="net", n="強化捕網", d="手動捕獲賞金 ×2", c=50.0, e=[["clk", 2]], req=""},
	{id="bait", n="香蕉誘餌", d="綠鬣蜥出現速度 +60%", c=200.0, e=[["spawn", 1.6]], req=""},
	{id="vest", n="志工反光背心", d="社區志工效率 ×3", c=300.0, e=[["h", 3, "vol"]], req="vol"},
	{id="noose", n="長柄套索", d="手動捕獲賞金 ×3", c=1500.0, e=[["clk", 3]], req=""},
	{id="glove", n="防咬手套", d="獵蜥達人效率 ×3", c=2000.0, e=[["h", 3, "pro"]], req="pro"},
	{id="scope", n="雙筒望遠鏡", d="場上綠鬣蜥上限增加，金色綠鬣蜥出現率 ×2", c=6000.0, e=[["max", 3], ["gold", 2]], req=""},
	{id="whistle", n="訓犬哨", d="捕蜥犬效率 ×3", c=15000.0, e=[["h", 3, "dog"]], req="dog"},
	{id="camp", n="獵人訓練營", d="所有獵人效率 ×2", c=40000.0, e=[["hunt", 2]], req=""},
	{id="papaya", n="木瓜陷阱", d="綠鬣蜥出現速度 +60%", c=80000.0, e=[["spawn", 1.6]], req=""},
	{id="lamp", n="強光頭燈", d="夜間巡邏隊效率 ×3", c=150000.0, e=[["h", 3, "night"]], req="night"},
	{id="sub", n="政府加碼補助", d="所有賞金 ×2", c=500000.0, e=[["all", 2]], req=""},
	{id="trap", n="智慧陷阱", d="每次手動捕獲額外獲得每秒收入的 5%", c=1e6, e=[["trap", 1]], req=""},
	{id="battery", n="長效電池", d="熱感應無人機效率 ×3", c=2e6, e=[["h", 3, "drone"]], req="drone"},
	{id="thermal", n="熱成像系統", d="所有獵人效率 ×2", c=1e7, e=[["hunt", 2]], req=""},
	{id="mesh", n="加密網目", d="河道圍網效率 ×3", c=2e7, e=[["h", 3, "fence"]], req="fence"},
	{id="pole", n="碳纖維捕蜥竿", d="手動捕獲賞金 ×5", c=5e7, e=[["clk", 5]], req=""},
	{id="dna", n="環境 DNA 檢測", d="生態研究站效率 ×3", c=3e8, e=[["h", 3, "lab"]], req="lab"},
	{id="gov", n="跨部會合作", d="所有賞金 ×3", c=1e9, e=[["all", 3]], req=""},
	{id="law", n="防治專法", d="國家捕蜥署效率 ×3", c=5e9, e=[["h", 3, "agency"]], req="agency"},
	{id="ai", n="AI 熱點預測", d="所有獵人效率 ×3", c=5e10, e=[["hunt", 3]], req=""},
	{id="radar", n="金色雷達", d="金色綠鬣蜥出現率 ×3", c=1e11, e=[["gold", 3]], req=""},
	{id="world", n="國際防治聯盟", d="所有賞金 ×5", c=1e12, e=[["all", 5]], req=""},
]

var AREAS = [
	{n="屏東河堤", b=1.0, pop=3000.0, d="river", sky=Color("8fd0ee"), grass=Color("7cbb48"), grass2=Color("5f9c38"), water=Color("3d93b8"), leaf=Color("3f8f45")},
	{n="高雄都會公園", b=6.0, pop=2e5, d="park", sky=Color("9cd6ef"), grass=Color("86c552"), grass2=Color("6aa83f"), water=Color("4aa2c0"), leaf=Color("2f7d45")},
	{n="南部果園", b=40.0, pop=5e6, d="orchard", sky=Color("f4c27a"), grass=Color("9fbf4c"), grass2=Color("7ea53a"), water=Color("5b9b9c"), leaf=Color("3c7e36")},
	{n="紅樹林濕地", b=300.0, pop=3e8, d="mangrove", sky=Color("a9d2c8"), grass=Color("6f924b"), grass2=Color("56763a"), water=Color("4f8b79"), leaf=Color("24603a")},
	{n="熱帶離島", b=2500.0, pop=3e10, d="island", sky=Color("56c3ef"), grass=Color("ead39a"), grass2=Color("d5b977"), water=Color("1fa8cf"), leaf=Color("2b9a5a")},
]

var TYPES = [
	{n="幼蜥", m=1.0, hp=1, s=0.3, c=Color("7fd645"), c2=Color("4f9a2e"), dw=Color("a8e57a"), w=1.0},
	{n="成蜥", m=4.0, hp=1, s=0.4, c=Color("5aa83c"), c2=Color("2f6b28"), dw=Color("cfe29a"), w=0.45},
	{n="橘色雄蜥", m=12.0, hp=2, s=0.46, c=Color("e38b33"), c2=Color("9c4f17"), dw=Color("ffc06a"), w=0.12},
	{n="巨蜥", m=25.0, hp=4, s=0.62, c=Color("3f7d35"), c2=Color("244a20"), dw=Color("b9cf80"), w=0.07},
]
var GOLD = {n="金色綠鬣蜥", m=1.0, hp=1, s=0.42, c=Color("f3c534"), c2=Color("b07f0c"), dw=Color("ffe78a"), w=0.0}

const ACH = [
	{n="第一隻", d="捕獲 1 隻綠鬣蜥"},
	{n="河堤新手", d="手動捕獲 100 隻"},
	{n="手速驚人", d="手動捕獲 1,000 隻"},
	{n="金光閃閃", d="抓到金色綠鬣蜥"},
	{n="巨獸剋星", d="抓到 10 隻巨蜥"},
	{n="團隊作戰", d="同時擁有 50 名獵人"},
	{n="自動化", d="獵人每秒捕獲 100 隻"},
	{n="萬元獵人", d="累積賺得 1 萬賞金"},
	{n="億萬賞金", d="累積賺得 1 億賞金"},
	{n="跨區作業", d="抵達紅樹林濕地"},
	{n="環島任務", d="抵達熱帶離島"},
	{n="全劇終", d="把所有地區的綠鬣蜥都移除"},
	{n="十萬大軍", d="總共捕獲 10 萬隻"},
	{n="清河大業", d="總共捕獲 1 億隻"},
	{n="綠鬣蜥博士", d="收集全部的綠鬣蜥小知識"},
]

var CH = {
	nar={n="旁白", c=Color.WHITE, ch=""},
	lin={n="林科長", c=Color("2f8a3f"), ch="林"},
	de={n="阿德師", c=Color("8a6a3a"), ch="德"},
	mei={n="王阿姨", c=Color("e0782a"), ch="王"},
	jie={n="訓犬師阿傑", c=Color("7a4a2a"), ch="傑"},
	yun={n="研究員小芸", c=Color("3f7fbf"), ch="芸"},
	chen={n="公園管理員陳先生", c=Color("4a5a6a"), ch="陳"},
	ama={n="果園阿嬤", c=Color("c0583a"), ch="嬤"},
	you={n="你", c=Color("9be15d"), ch="我"},
}

var STORY = SD.STORY
var TIPS = SD.TIPS

func hunter(id: String) -> Dictionary:
	for h in HUNTERS:
		if h.id == id:
			return h
	return {}
