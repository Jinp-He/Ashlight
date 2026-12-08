extends Control
const Generator = preload("res://battle/map/chapter_generator.gd")
@export var panel_size := Vector2(1400, 700)
@export var layer_spacing: float = 110.0
@export var node_size := Vector2(86, 48)
@export var shade_opacity: float = 0.6
var map_hud: Control
var canvas: Control
var info: Label
var reveal_button: Button
var scroll: ScrollContainer
var current := "0:2"
var points: Dictionary = {}
var links: Array = []
var visited: Dictionary = {"0:2":true}
var node_buttons: Dictionary = {}
var node_names: Dictionary = {}
var drawing: Control
var fog_coverage: Dictionary = {}
var steps: int = 0
var saving: bool = false
var reach_outline: StyleBoxFlat
var reach_markers: Dictionary = {}

func _ready() -> void:
	MapSession.active = true
	if MapSession.map_data.is_empty():
		MapSession.map_data = Generator.generate(Generator.share(1))
	layer_spacing = float(MapSession.map_data.get("config", {}).get("layer_spacing", layer_spacing))
	current = MapSession.current
	visited = MapSession.visited
	steps = MapSession.steps
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0,0,0,shade_opacity)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := Control.new()
	panel.size = panel_size
	panel.position = (get_viewport_rect().size-panel_size)*0.5
	add_child(panel)
	var bg := TextureRect.new()
	bg.texture = preload("res://assets/map/map_background.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.size = panel_size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bg)
	var heading := Label.new()
	heading.text = "坎特伯雷 → 古国遗迹　｜　第一章"
	heading.position = Vector2(30,18)
	heading.add_theme_color_override("font_color",Color("30271c"))
	heading.add_theme_font_size_override("font_size",24)
	panel.add_child(heading)
	scroll = ScrollContainer.new()
	scroll.position = Vector2((panel_size.x - 850) * 0.5,65)
	scroll.size = Vector2(850,panel_size.y-95)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	canvas = Control.new()
	canvas.custom_minimum_size = Vector2(820, (8 if MapSession.map_data.has("grid_cells") else 16)*layer_spacing+80)
	scroll.add_child(canvas)
	info = Label.new()
	info.position = Vector2(580,24)
	info.add_theme_color_override("font_color",Color("30271c"))
	panel.add_child(info)
	var copy_code := Button.new()
	copy_code.text = str(MapSession.map_data.get("share","旧版存档")) + " · 复制"
	copy_code.position = Vector2(1030,18)
	copy_code.disabled = not MapSession.map_data.has("share")
	copy_code.pressed.connect(func():
		DisplayServer.clipboard_set(str(MapSession.map_data.share))
		info.text = "已复制分享码"
	)
	panel.add_child(copy_code)
	reveal_button = Button.new()
	reveal_button.position = Vector2(30, panel_size.y - 42)
	reveal_button.pressed.connect(_reveal_routes)
	panel.add_child(reveal_button)
	_build_layout()
	map_hud = preload("res://battle/map/MapHud.tscn").instantiate()
	map_hud.state = MapSession.hud
	add_child(map_hud)
	map_hud.state.fog_step_height = layer_spacing
	_refresh_map()
	call_deferred("_focus_start")
	if not MapSession.map_data.get("test_mode", false): BattlePreparation.warm()
	if MapSession.needs_commit: call_deferred("_save_here")

func _focus_start() -> void:
	scroll.scroll_vertical = int(points[current].y - scroll.size.y * 0.5)

func _build_layout() -> void:
	links = MapSession.map_data.links
	node_names = MapSession.map_data.names
	reach_outline = StyleBoxFlat.new()
	reach_outline.draw_center = false
	reach_outline.set_border_width_all(2)
	reach_outline.set_corner_radius_all(5)
	var colors: Array[Color] = [Color("ab7958"),Color("96af73"),Color("bab379"),Color("83adbf"),Color("ac9abc"),Color("d38c89")]
	for id in MapSession.map_data.points:
		var xy: Array = MapSession.map_data.points[id]
		points[id] = Vector2(float(xy[0]),float(xy[1]))
		var button := Button.new()
		button.position = points[id] - node_size * 0.5
		button.size = node_size
		var region := Generator.PLACES.find(str(node_names[id]).get_slice(" · ",0))
		if region >= 0: button.modulate = colors[region]
		button.pressed.connect(_select_node.bind(str(id)))
		canvas.add_child(button)
		node_buttons[id] = button
		var marker := Panel.new()
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.add_theme_stylebox_override("panel",reach_outline)
		button.add_child(marker)
		marker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		reach_markers[id] = marker
	_build_road_drawing()

func _visible_node(id: String) -> bool:
	return not MapSession.map_data.get("hidden", {}).has(id) or MapSession.unlocked.has(id)

func _build_road_drawing() -> void:
	drawing = Control.new()
	drawing.name = "RoadDrawing"
	drawing.size = canvas.custom_minimum_size
	drawing.custom_minimum_size = canvas.custom_minimum_size
	drawing.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(drawing)
	canvas.move_child(drawing,0)
	drawing.draw.connect(func() -> void:
		for edge in links:
			if not _visible_node(edge[0]) or not _visible_node(edge[1]): continue
			if edge in MapSession.map_data.get("shortcuts", []):
				drawing.draw_dashed_line(points[edge[0]],points[edge[1]],Color("67dbe0"),3,8)
			else: drawing.draw_line(points[edge[0]],points[edge[1]],Color("68573e"),3,true)
		var fog_color := Color(0.21,0.15,0.29,0.55)
		for edge in links:
			if fog_coverage.has(edge[0]) and fog_coverage.has(edge[1]):
				drawing.draw_line(points[edge[0]],points[edge[1]],fog_color,24,true)
		for id in fog_coverage:
			if points.has(id): drawing.draw_circle(points[id],42,fog_color,true,-1,true)
		drawing.draw_circle(points[current],34,Color("ffe89a"),false,4,true))
	drawing.queue_redraw()

func is_node_in_fog(id: String) -> bool:
	return fog_coverage.has(id)

func _neighbors(id: String) -> Array[String]:
	var result: Array[String] = []
	for edge in links:
		if not _visible_node(edge[0]) or not _visible_node(edge[1]): continue
		if str(edge[0]) == id: result.append(str(edge[1]))
		elif str(edge[1]) == id: result.append(str(edge[0]))
	return result

func _select_node(target: String) -> void:
	if MapSession.in_battle or saving or not _visible_node(target): return
	if target == current:
		_try_encounter()
		return
	if not visited.has(target) and target not in _neighbors(current):
		info.text = "只能进入相邻地块；已走过的地块可沿道路返回。"
		return
	var queue: Array[String] = [current]
	var previous: Dictionary = {current:""}
	for id in queue:
		if id == target: break
		for other in _neighbors(id):
			if previous.has(other): continue
			previous[other] = id
			queue.append(other)
	if not previous.has(target): return
	var path: Array[String] = []
	var cursor: String = target
	while cursor != current:
		path.push_front(cursor)
		cursor = str(previous[cursor])
	for next in path:
		current = next
		visited[current] = true
		steps += 1
		var previous_advances: int = map_hud.state.fog_advances
		map_hud.state.move_one_edge()
		if previous_advances != map_hud.state.fog_advances:
			fog_coverage = MapSession.fog_nodes()
		# 按本步亮度消耗后的灰雾覆盖判断，每条边最多增加一次。
		if is_node_in_fog(current):
			MapSession.fatigue += 1
		if next != target and _pending_encounter(next): break
	MapSession.current = current
	MapSession.steps = steps
	_refresh_map()
	_try_encounter()

func _pending_encounter(id: String) -> bool:
	if MapSession.completed.has(id): return false
	var kind := str(node_names[id]).get_slice(" · ",1)
	if kind == "商店": return not MapSession.facilities.has(id)
	if kind == "篝火": return not visited.has(id) or not MapSession.facilities.get(id,{}).get("used",false)
	return kind != "起点" and kind != "隐藏通路"

func _reveal_routes() -> void:
	if saving or MapSession.in_battle: return
	for id in MapSession.map_data.get("hidden", {}):
		if MapSession.map_data.hidden[id] == current: MapSession.unlocked[id] = true
	_refresh_map()
	MapSession.request_commit()
	await _save_here()

func _refresh_map() -> void:
	fog_coverage = MapSession.fog_nodes()
	var locked_here := false
	for id in MapSession.map_data.get("hidden", {}):
		if MapSession.map_data.hidden[id] == current and not MapSession.unlocked.has(id):
			locked_here = true
	reveal_button.text = "调查线索，揭示隐藏房间"
	reveal_button.visible = locked_here and MapSession.map_data.has("grid_cells")
	reachable = _neighbors(current)
	for id in node_buttons:
		var button: Button = node_buttons[id]
		button.visible = _visible_node(id)
		reach_markers[id].visible = id in reachable
		var in_fog: bool = is_node_in_fog(str(id))
		button.set_meta("in_fog", in_fog)
		button.self_modulate = Color(0.72,0.65,0.83) if in_fog else Color.WHITE
		button.tooltip_text = str(node_names[id]) + ("\n灰雾中：移动到此处疲劳＋1" if in_fog else "\n灰雾外：不增加疲劳")
		button.text = ("● " if id == current else "✓ " if MapSession.completed.has(id) else "") + str(node_names[id]).split(" · ")[1]
	info.text = "疲劳 %d  ·  %d 步%s" % [MapSession.fatigue, steps, "  ·  地图测试" if MapSession.map_data.get("test_mode",false) else ""]
	if MapSession.completed.has(Generator.BOSS): info.text += "  ·  第一章完成"
	drawing.queue_redraw()

func _try_encounter() -> void:
	var kind: String = str(node_names[current]).split(" · ")[1]
	if kind == "工坊" or (kind == "事件" and not MapSession.completed.has(current)):
		saving = true
		var visit_wipe := await SceneWipe.cover(get_tree())
		if visit_wipe == null:
			saving = false
			return
		visit_wipe.reveal_after_change()
		var scene_path := "res://battle/map/WorkshopVisit.tscn" if kind == "工坊" else "res://battle/map/FacilityVisit.tscn"
		if current == MapSession.map_data.get("village","") and MapSession.map_data.get("village_event",false):
			scene_path = "res://battle/map/VillageLesson.tscn"
		if get_tree().change_scene_to_file(scene_path) != OK:
			saving = false
			visit_wipe.reveal()
		return
	if kind == "商店":
		saving = true
		var shop_wipe := await SceneWipe.cover(get_tree())
		if shop_wipe == null:
			saving = false
			return
		shop_wipe.reveal_after_change()
		if get_tree().change_scene_to_file("res://battle/map/ShopVisit.tscn") != OK:
			saving = false
			shop_wipe.reveal()
		return
	var revealed := false
	var hidden_nodes: Dictionary = MapSession.map_data.get("hidden", {})
	for id in hidden_nodes:
		if not MapSession.map_data.has("grid_cells") and hidden_nodes[id] == current and not MapSession.unlocked.has(id):
			MapSession.unlocked[id] = true
			revealed = true
	if revealed:
		_refresh_map()
		MapSession.request_commit()
	if kind=="篝火":
		if bool(MapSession.facilities.get(current,{}).get("used",false)):
			MapSession.request_commit()
			await _save_here()
			info.text="此处篝火已使用"
			return
		if saving:return
		saving=true
		var wipe:=await SceneWipe.cover(get_tree())
		if wipe==null:saving=false;return
		wipe.reveal_after_change()
		var error:int=get_tree().change_scene_to_file("res://battle/map/CampScene.tscn")
		if error!=OK:
			info.text="篝火场景打开失败";saving=false;wipe.reveal()
		return
	if MapSession.completed.has(current):
		MapSession.request_commit()
		await _save_here()
		if kind == "最终Boss": info.text = "第一章完成"
		return
	var encounter: Dictionary = MapSession.map_data.get("encounters", {}).get(current,{})
	if encounter.is_empty() and kind not in ["普通战", "最终Boss"]:
		MapSession.completed[current] = true
		MapSession.claimed[current] = RunProgress.run_id+":"+current
		MapSession.request_commit()
		_refresh_map()
		await _save_here()
		return
	var level: int = int(current.split(":")[0])
	# 临时难度占位；正式生成器尚未接入。
	var tier: int = 5 if kind == "最终Boss" else mini(4,1+int(level/4))
	MapSession.begin_encounter(int(encounter.get("tier",tier)))
	if MapSession.map_data.get("test_mode",false):
		MapSession.finish_encounter(MapSession.team_hp,true)
		_refresh_map()
		if kind == "最终Boss":
			saving = true
			MapSession.lock_result(true)
			var result_wipe := await SceneWipe.cover(get_tree())
			if result_wipe == null:
				saving = false
				return
			await result_wipe.save_checkpoint()
			get_tree().change_scene_to_file(MapSession.RESULT_SCENE)
			result_wipe.reveal_after_change()
			return
		await _save_here()
		return
	info.text = "正在准备遭遇……"
	if not await BattlePreparation.enter(self):
		MapSession.in_battle = false
		info.text = "战斗准备失败，请再次点击当前节点重试。"

var reachable: Array[String] = []
var pulse_time := 0.0

func _process(delta: float) -> void:
	BattlePreparation.collect_ready()
	pulse_time += delta
	reach_outline.border_color = Color(1.0,0.88,0.50,0.45 + 0.35 * sin(pulse_time * 3.0))

func _save_here() -> void:
	if saving: return
	saving=true
	var wipe := await SceneWipe.cover(get_tree())
	if wipe != null:
		await wipe.save_checkpoint()
		await wipe.reveal()
	saving=false


