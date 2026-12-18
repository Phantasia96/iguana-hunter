## 遊戲時鐘：一天從早上 6:00 開始，凌晨 2:00 還沒睡會自動昏倒。
## 預設 6:00 到 24:00 大約是現實 10 分鐘。
class_name FarmClock
extends Node

signal time_changed(minutes: int)     ## 每過一遊戲分鐘
signal hour_changed(hour: int)
signal pass_out                       ## 到了 2:00 還沒睡

const DAY_START := 6 * 60
const PASS_OUT := 26 * 60             ## 隔天凌晨 2 點
const NIGHT_START := 18 * 60

## 每現實秒走幾遊戲分鐘：(24-6)*60 / 600 秒 = 1.8
@export var minutes_per_second := 1.8
@export var paused := false

var day := 1
var minutes: float = DAY_START        ## 從當天 0:00 算起的分鐘，可以超過 24*60

func _process(delta: float) -> void:
	if paused:
		return
	advance(delta * minutes_per_second)

func advance(game_minutes: float) -> void:
	var before := int(minutes)
	minutes = minf(minutes + game_minutes, PASS_OUT)
	var now := int(minutes)
	if now != before:
		time_changed.emit(now)
		if now / 60 != before / 60:
			hour_changed.emit(hour())
		if now >= PASS_OUT and before < PASS_OUT:
			pass_out.emit()

func hour() -> int:
	return (int(minutes) / 60) % 24

func minute() -> int:
	return int(minutes) % 60

## 0 = 早上 6 點、1 = 凌晨 2 點
func day_fraction() -> float:
	return clampf((minutes - DAY_START) / float(PASS_OUT - DAY_START), 0.0, 1.0)

func is_night() -> bool:
	return minutes >= NIGHT_START + 60 or minutes < DAY_START

func time_text() -> String:
	return "%02d:%02d" % [hour(), minute()]

func start_new_day() -> void:
	day += 1
	minutes = DAY_START
	time_changed.emit(int(minutes))
	hour_changed.emit(hour())

func get_save_data() -> Dictionary:
	return {day = day, minutes = minutes}

func load_save_data(d: Dictionary) -> void:
	day = int(d.get("day", 1))
	minutes = float(d.get("minutes", DAY_START))
