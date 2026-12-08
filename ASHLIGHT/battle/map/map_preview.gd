extends Control
## 可独立运行的地图美术排版预览，不宣称替代完整地图生成与战斗流程。
@export var panel_size := Vector2(1200, 500)
@export var layer_spacing: float = 110.0
@export var node_size := Vector2(86, 48)
@export var shade_opacity: float = 0.6
var canvas: Control
var info: Label
var scroll: ScrollContainer
var current := "0:2"
var points: Dictionary = {}
var links: Array = []

func _ready() -> void:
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
	heading.text = "坎特伯雷 → 古国遗迹　｜　地图界面预览"
	heading.position = Vector2(30,18)
	heading.add_theme_color_override("font_color",Color("30271c"))
	heading.add_theme_font_size_override("font_size",24)
	panel.add_child(heading)
	scroll = ScrollContainer.new()
	scroll.position = Vector2(30,65)
	scroll.size = Vector2(panel_size.x-340,panel_size.y-95)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	canvas = Control.new()
	canvas.custom_minimum_size = Vector2(820, 16*layer_spacing+80)
	scroll.add_child(canvas)
	info = Label.new()
	info.position = Vector2(panel_size.x-285,75)
	info.size = Vector2(255,350)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color",Color("30271c"))
	info.add_theme_font_size_override("font_size",19)
	panel.add_child(info)
	_build_layout()
	info.text = "当前位置：坎特伯雷\n\n疲劳：0\n每场战斗加入0张疲劳牌，仅能通过篝火休整清除。\n\n滚轮上下查看地图。点击节点查看说明。\n\n示意路网，仅用于排版；尚未接入战斗。\n青色竖虚线：捷径\n紫色横虚线：灰雾\n地点色仅表示归属。"
	call_deferred("_focus_start")

func _focus_start() -> void:
	scroll.scroll_vertical = int(canvas.custom_minimum_size.y)

func _build_layout() -> void:
	var places := ["坎特伯雷","强盗","哇哇村","荒野","石心城","修道院","塞壬镇","古国遗迹"]
	var previous: Array[String] = []
	for level in 16:
		var lanes: Array = [2] if level in [0,14,15] else ([1,2,3] if level%3!=0 else [0,1,3,4])
		var row: Array[String] = []
		for lane in lanes:
			var id := "%d:%d" % [level,lane]
			var p := Vector2(90+float(lane)*145,(15-level)*layer_spacing+35)
			points[id]=p
			row.append(id)
			var button := Button.new()
			button.position=p-node_size*0.5
			button.size=node_size
			var place: String = places[mini(7,int(level/2))]
			var kind: String = "普通战" if (level+int(lane))%3!=0 else "事件"
			if level==0: kind="起点"
			if level==14: kind="篝火"
			if level==15: kind="最终Boss"
			button.text=kind
			button.tooltip_text=place+" · "+id
			button.modulate=Color.from_hsv(float(places.find(place))/8.0,0.2,1.0)
			button.pressed.connect(func() -> void: info.text=place+"\n"+kind+"\n\n界面示意节点："+id+"\n\n此预览暂不进入战斗，不结算奖励、移动或疲劳。")
			canvas.add_child(button)
		for index in row.size():
			if not previous.is_empty(): links.append([previous[mini(index,previous.size()-1)],row[index]])
		for id in previous:
			if not links.any(func(e:Array)->bool:return e[0]==id):links.append([id,row.back()])
		previous=row
	var drawing := Control.new()
	drawing.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(drawing)
	canvas.move_child(drawing,0)
	drawing.draw.connect(func() -> void:
		for edge in links:drawing.draw_line(points[edge[0]],points[edge[1]],Color("68573e"),3,true)
		drawing.draw_dashed_line(Vector2(20,1660),Vector2(800,1660),Color("884a90"),3,10)
		drawing.draw_dashed_line(Vector2(790,1100),Vector2(790,880),Color("187a89"),4,8))
	drawing.queue_redraw()
