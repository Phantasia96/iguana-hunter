# 把戰鬥接到農場系統（farm/systems）和增量腐化（farm/progression）上。
# 放一個這個節點到農場場景裡就好，它會自己找 FarmState、主角和動物。找不到就什麼都不做。
#
# 做的事：
#   - 晚上（FarmClock.is_night）腐化 3 級以上的 FarmAnimal 會「跑出圈」：原本的動物先藏起來，
#     換成一隻會攻擊的 MutatedAnimal。早上還活著的話就回到圈裡。
#   - 擊倒：動物從農場和腐化名單移除，素材（變異皮／羊毛／羽毛）進背包，可以出貨。
#   - 淨化：用掉背包裡一瓶「淨化劑」，腐化歸零，動物回到圈裡變回可愛的樣子。
#   - 商店多賣淨化劑；主角自動加上 PlayerCombat；被撞昏 = 昏倒（跟凌晨 2 點沒睡一樣）。
class_name CombatBridge
extends Node

const PURIFIER := "purifier"
const PURIFIER_PRICE := 150

var state: FarmState
var progression: FarmProgression
var active := {}        # animal_id -> {farm = FarmAnimal, mutant = MutatedAnimal, bodies = [[StaticBody3D, layer]]}
var hearts: Label
var _tick := 0.0
var _was_night := false

func _ready() -> void:
	CombatI18n.ensure()
	_register_items()
	_hook.call_deferred()

static func _register_items() -> void:
	FarmData.ITEMS[PURIFIER] = {name = "COMBAT_ITEM_PURIFIER", kind = "supply", buy = PURIFIER_PRICE, color = Color(0.75, 0.95, 1.0)}
	FarmData.ITEMS["mutant_hide"] = {name = "COMBAT_ITEM_MUTANT_HIDE", kind = "product", sell = 260, color = Color(0.55, 0.45, 0.6)}
	FarmData.ITEMS["mutant_wool"] = {name = "COMBAT_ITEM_MUTANT_WOOL", kind = "product", sell = 300, color = Color(0.6, 0.55, 0.7)}
	FarmData.ITEMS["mutant_feather"] = {name = "COMBAT_ITEM_MUTANT_FEATHER", kind = "product", sell = 180, color = Color(0.65, 0.6, 0.7)}

func _hook() -> void:
	state = get_tree().get_first_node_in_group("farm_state") as FarmState
	if state == null:
		return
	progression = FarmBridge.get_progression(get_tree())
	if not PURIFIER in state.shop_items:
		state.shop_items.append(PURIFIER)
	CombatHooks.is_night = func() -> bool: return state.clock.is_night()
	CombatHooks.purifier_count = func() -> int: return state.inventory.count(PURIFIER)
	CombatHooks.consume_purifier = func() -> bool: return state.inventory.remove(PURIFIER, 1)
	state.day_started.connect(_on_day_started)
	state.night_settle.connect(func(_d): _return_all())
	_build_hud()

func _process(delta: float) -> void:
	if state == null:
		return
	_ensure_player_combat()
	_update_hud()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	var night := state.clock.is_night()
	if night:
		var spawned := false
		for a in get_tree().get_nodes_in_group("farm_animal"):
			var fa := a as FarmAnimal
			if fa and fa.visible and fa.corruption_level >= 3 and not active.has(fa.animal_id) and MutatedAnimal.SPECIES.has(fa.species):
				_release(fa)
				spawned = true
		if spawned and not _was_night:
			state.say(tr("COMBAT_MUTANT_LOOSE"))
	elif _was_night:
		_return_all()
	_was_night = night

# ---------- 晚上：放出變異動物 ----------
func _release(fa: FarmAnimal) -> void:
	var m := MutatedAnimal.new()
	m.animal_id = fa.animal_id
	m.species = fa.species
	m.corruption_level = fa.corruption_level
	m.model_scale = float(fa.data().get("scale", 1.0))
	m.name = "Mutant_" + fa.animal_id
	get_parent().add_child(m)
	m.global_position = fa.global_position
	# 原本的動物藏起來，連碰撞一起關掉
	var bodies := []
	for b in fa.find_children("*", "StaticBody3D", true, false):
		bodies.append([b, b.collision_layer])
		b.collision_layer = 0
	fa.visible = false
	fa.process_mode = Node.PROCESS_MODE_DISABLED
	# 變異動物不被自己的圍欄擋住（衝出圈）
	if fa.pen:
		for b in fa.pen.find_children("*", "StaticBody3D", true, false):
			m.add_collision_exception_with(b)
	m.defeated.connect(_on_defeated)
	m.purified.connect(_on_purified)
	active[fa.animal_id] = {farm = fa, mutant = m, bodies = bodies}

func _restore(id: String, delay := 0.0) -> void:
	if not active.has(id):
		return
	var e: Dictionary = active[id]
	active.erase(id)
	var fa: FarmAnimal = e.farm
	var m: MutatedAnimal = e.mutant
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	if is_instance_valid(m):
		m.queue_free()
	if not is_instance_valid(fa):
		return
	for pair in e.bodies:
		if is_instance_valid(pair[0]):
			pair[0].collision_layer = pair[1]
	if fa.pen:
		fa.position = fa.pen.random_point()
	fa.visible = true
	fa.process_mode = Node.PROCESS_MODE_INHERIT

func _return_all() -> void:
	for id in active.keys():
		var m: MutatedAnimal = active[id].mutant
		if is_instance_valid(m) and m.state != MutatedAnimal.State.DEFEATED:
			_restore(id)

# ---------- 擊倒／淨化 ----------
func _on_defeated(m: MutatedAnimal, drops: Array) -> void:
	var id := m.animal_id
	var e: Dictionary = active.get(id, {})
	active.erase(id)
	for d in drops:
		state.inventory.add(d)
	if progression:
		progression.remove_animal(id)
	var fa = e.get("farm")
	if is_instance_valid(fa):
		fa.queue_free()
	get_tree().create_timer(1.0).timeout.connect(func(): if is_instance_valid(m): m.queue_free())
	state.say(tr("COMBAT_DEFEATED") % [m.display_name(), ", ".join(drops.map(func(d): return MutatedAnimal.item_name(d)))])

func _on_purified(m: MutatedAnimal) -> void:
	var id := m.animal_id
	if progression:
		while progression.purify(id):
			pass
	var e: Dictionary = active.get(id, {})
	var fa = e.get("farm")
	if is_instance_valid(fa):
		fa.corruption_points = 0.0
		fa.corruption_level = 0
		fa.value_mult = progression.value_multiplier(id) if progression else 1.0
	state.say(tr("COMBAT_PURIFIED") % m.display_name())
	_restore(id, 2.0)   # 讓玩家看一下變回可愛的樣子，再回到圈裡

# ---------- 試玩捷徑：F9 把豬圈的豬變成 3 級並跳到晚上 8 點 ----------
func _unhandled_key_input(event: InputEvent) -> void:
	if state and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F9:
		debug_corrupt_and_night("pig")

func debug_corrupt_and_night(species: String) -> void:
	for a in get_tree().get_nodes_in_group("farm_animal"):
		var fa := a as FarmAnimal
		if fa and fa.species == species:
			if progression and progression.animals.has(fa.animal_id):
				progression.animals[fa.animal_id].level = 3
				progression.animals[fa.animal_id].points = FarmProgression.POINTS_PER_LEVEL * 3
			fa.corruption_level = 3
	state.clock.minutes = 20 * 60
	_tick = 0.0

# ---------- 主角 ----------
func _ensure_player_combat() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p == null or not p.has_signal("tool_used") or PlayerCombat.of(p):
		return
	var pc := PlayerCombat.new()
	p.add_child(pc)
	pc.fainted.connect(_on_fainted)

func _on_fainted() -> void:
	state.say(tr("COMBAT_FAINTED"))
	(func(): state.sleep(true)).call_deferred()

func _on_day_started(_day: int, _report: Dictionary) -> void:
	_return_all()
	var pc := PlayerCombat.of(get_tree().get_first_node_in_group("player"))
	if pc:
		pc.health.reset()

# ---------- 介面：體力（晚上或受傷時才顯示） ----------
func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	hearts = Label.new()
	hearts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hearts.offset_left = -200; hearts.offset_right = 200; hearts.offset_top = 64
	hearts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hearts.add_theme_font_size_override("font_size", 30)
	hearts.add_theme_color_override("font_color", Color("ff8a8a"))
	hearts.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hearts.add_theme_constant_override("outline_size", 8)
	layer.add_child(hearts)

func _update_hud() -> void:
	var pc := PlayerCombat.of(get_tree().get_first_node_in_group("player"))
	if pc == null or hearts == null:
		return
	var h := pc.health
	hearts.visible = state.clock.is_night() or h.hp < h.max_hp
	hearts.text = "%s  %s" % [tr("COMBAT_HP"), "♥".repeat(h.hp) + "♡".repeat(h.max_hp - h.hp)]
