# 遊戲資料：升級、地區、綠鬣蜥種類、成就、角色
extends Node

const SD = preload("res://scripts/story_data.gd")

const GOAL := 1000000.0

# 升級項目：c0 起始價格、k 每升一級價格倍率、max 最高等級
# 玩家
const PUP = [
	{id="hand", n="大背包", c0=15.0, k=1.75, max=15},
	{id="spd", n="輕快球鞋", c0=40.0, k=1.9, max=10},
	{id="net", n="加大捕網", c0=120.0, k=2.6, max=6},
	{id="truck", n="加長貨斗", c0=50.0, k=1.85, max=25},
	{id="price", n="收購議價", c0=300.0, k=2.3, max=15},
	{id="bait", n="香蕉誘餌", c0=80.0, k=2.2, max=10},
	{id="auto", n="自動出售合約", c0=8000.0, k=1.0, max=1},
]
# 狗狗
const DUP = [
	{id="dogs", n="多養一隻狗狗", c0=100.0, k=1.6, max=20},
	{id="dspd", n="狗狗跑步訓練", c0=150.0, k=1.9, max=10},
	{id="carry", n="狗狗大嘴巴", c0=220.0, k=2.1, max=9},
	{id="nose", n="狗狗靈敏鼻子", c0=500.0, k=2.4, max=5},
]
# 綠鬣蜥：解鎖品種、蜥群
const BUP = [
	{id="b1", n="解鎖：成蜥", c0=40.0, k=1.0, max=1},
	{id="b2", n="解鎖：橘色雄蜥", c0=900.0, k=1.0, max=1},
	{id="b3", n="解鎖：巨蜥", c0=25000.0, k=1.0, max=1},
	{id="group", n="蜥群出沒", c0=1500.0, k=4.0, max=8},
]
const GROUP := [1, 3, 6, 12, 25, 50, 100, 200, 400]

# at：累計移除多少隻後前往這個地區；b：收購價倍率
var AREAS = [
	{n="屏東河堤", b=1.0, at=0.0, d="river", sky=Color("8fd0ee"), grass=Color("7cbb48"), grass2=Color("5f9c38"), water=Color("3d93b8"), leaf=Color("3f8f45")},
	{n="高雄都會公園", b=2.0, at=3000.0, d="park", sky=Color("9cd6ef"), grass=Color("86c552"), grass2=Color("6aa83f"), water=Color("4aa2c0"), leaf=Color("2f7d45")},
	{n="南部果園", b=4.0, at=25000.0, d="orchard", sky=Color("f4c27a"), grass=Color("9fbf4c"), grass2=Color("7ea53a"), water=Color("5b9b9c"), leaf=Color("3c7e36")},
	{n="紅樹林濕地", b=8.0, at=120000.0, d="mangrove", sky=Color("a9d2c8"), grass=Color("6f924b"), grass2=Color("56763a"), water=Color("4f8b79"), leaf=Color("24603a")},
	{n="熱帶離島", b=15.0, at=400000.0, d="island", sky=Color("56c3ef"), grass=Color("ead39a"), grass2=Color("d5b977"), water=Color("1fa8cf"), leaf=Color("2b9a5a")},
]

# v：每隻收購價；req：需要解鎖的項目；w：出現權重
var TYPES = [
	{n="幼蜥", v=1.0, hp=1, s=0.3, req="", c=Color("7fd645"), c2=Color("4f9a2e"), dw=Color("a8e57a"), w=1.0},
	{n="成蜥", v=4.0, hp=1, s=0.4, req="b1", c=Color("5aa83c"), c2=Color("2f6b28"), dw=Color("cfe29a"), w=0.9},
	{n="橘色雄蜥", v=15.0, hp=2, s=0.46, req="b2", c=Color("e38b33"), c2=Color("9c4f17"), dw=Color("ffc06a"), w=0.6},
	{n="巨蜥", v=60.0, hp=3, s=0.62, req="b3", c=Color("3f7d35"), c2=Color("244a20"), dw=Color("b9cf80"), w=0.35},
]
var GOLD = {n="金色綠鬣蜥", v=1.0, hp=1, s=0.42, req="", c=Color("f3c534"), c2=Color("b07f0c"), dw=Color("ffe78a"), w=0.0}

const ACH = [
	{n="第一隻", d="親手抓到 1 隻綠鬣蜥"},
	{n="第一車", d="第一次出售貨車"},
	{n="滿載而歸", d="出售一台裝滿的貨車"},
	{n="手速驚人", d="親手揮網抓到 500 次"},
	{n="金光閃閃", d="抓到金色綠鬣蜥"},
	{n="巨獸剋星", d="抓到 10 隻巨蜥"},
	{n="狗狗軍團", d="同時擁有 10 隻狗狗"},
	{n="一網一群", d="一次抓到 25 隻以上的蜥群"},
	{n="萬元獵人", d="累積賺得 1 萬元"},
	{n="百萬富翁", d="累積賺得 100 萬元"},
	{n="跨區作業", d="抵達紅樹林濕地"},
	{n="環島任務", d="抵達熱帶離島"},
	{n="十萬大軍", d="總共移除 10 萬隻"},
	{n="百萬達成", d="總共移除 100 萬隻"},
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

func upg(id: String) -> Dictionary:
	for L in [PUP, DUP, BUP]:
		for u in L:
			if u.id == id:
				return u
	return {}
