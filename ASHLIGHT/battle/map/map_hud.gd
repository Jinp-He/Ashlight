extends Control
@export var screen_margin := Vector2(50,10)
@export var group_spacing: float = 20.0
@export_range(1,6,1) var pixel_scale: int = 1
@export var number_font_size: int = 18
var state: MapHudState
var gold_label: Label
var cells: Array[TextureRect] = []
var brightness_group: Control
var gold_group: Control
var fatigue_group: Control
var fatigue_label: Label
var _shown_fatigue: int = -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if state == null: state = MapSession.hud
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gold_group = Control.new()
	gold_group.name = "金币ui组"
	gold_group.position = Vector2.ZERO
	gold_group.scale = Vector2.ONE * pixel_scale
	gold_group.size = Vector2(130,64)
	add_child(gold_group)
	_art(gold_group,"gold_base",Vector2.ZERO)
	gold_label = Label.new()
	gold_label.position = Vector2(50,19)
	gold_label.size = Vector2(74,30)
	gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gold_label.add_theme_font_override("font",preload("res://assets/fonts/DouyinSansBold.otf"))
	gold_label.add_theme_font_size_override("font_size",number_font_size)
	gold_label.add_theme_color_override("font_color",Color.WHITE)
	gold_label.add_theme_color_override("font_outline_color",Color("302016"))
	gold_label.add_theme_constant_override("outline_size",2)
	gold_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	gold_group.add_child(gold_label)
	brightness_group = Control.new()
	brightness_group.name = "亮度ui组"
	brightness_group.position = Vector2.ZERO
	brightness_group.size = Vector2(115,55)
	brightness_group.scale = Vector2.ONE * pixel_scale
	add_child(brightness_group)
	_art(brightness_group,"brightness_base",Vector2.ZERO)
	_art(brightness_group,"thin_bar",Vector2(36,29))

	for i in 5:
		var cell := _art(brightness_group,"cell_"+str(i+1),Vector2(36+i*15,29))
		var mask_material := ShaderMaterial.new()
		mask_material.shader = preload("res://battle/map/brightness_mask.gdshader")
		mask_material.set_shader_parameter("bar_mask",preload("res://assets/map_hud/thin_bar.png"))
		mask_material.set_shader_parameter("cell_origin",Vector2(i*15,0))
		cell.material = mask_material
		cells.append(cell)
	fatigue_group = Control.new()
	fatigue_group.name = "疲劳ui组"
	fatigue_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fatigue_group.size = Vector2(90,64)
	fatigue_group.scale = Vector2.ONE * pixel_scale
	add_child(fatigue_group)
	var icon := Label.new()
	icon.text = "✦"
	icon.position = Vector2(0,19)
	icon.add_theme_font_size_override("font_size",24)
	icon.add_theme_color_override("font_color",Color("c8b5ed"))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fatigue_group.add_child(icon)
	fatigue_label = Label.new()
	fatigue_label.position = Vector2(32,19)
	fatigue_label.add_theme_font_override("font",preload("res://assets/fonts/DouyinSansBold.otf"))
	fatigue_label.add_theme_font_size_override("font_size",number_font_size)
	fatigue_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fatigue_group.add_child(fatigue_label)
	get_viewport().size_changed.connect(_layout_groups)
	_layout_groups()
	state.changed.connect(_refresh)
	_refresh()

func _art(parent: Control, key: String, at: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.texture=load("res://assets/map_hud/"+key+".png") as Texture2D
	art.position=at
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art

func _refresh() -> void:
	gold_label.text=str(state.gold)
	for i in 5: cells[i].visible=i<state.brightness
	brightness_group.tooltip_text="亮度：%d／5\n每次移动消耗1格。耗尽后灰雾推进一次，亮度恢复。" % state.brightness

func _process(_delta: float) -> void:
	if _shown_fatigue != MapSession.fatigue:
		_shown_fatigue = MapSession.fatigue
		fatigue_label.text = str(_shown_fatigue)
		fatigue_group.tooltip_text = "疲劳：%d。每场战斗加入对应数量的疲劳牌；打出疲劳牌不减少整局疲劳。" % _shown_fatigue

func preview_move(active: bool) -> void:
	for i in cells.size():
		cells[i].modulate=Color(1.4,1.4,1.4) if active and i==state.brightness-1 else Color.WHITE


func _layout_groups() -> void:
	var screen_width: float = get_viewport_rect().size.x
	gold_group.position = Vector2(screen_width - screen_margin.x - 130.0 * pixel_scale, screen_margin.y)
	brightness_group.position = Vector2(gold_group.position.x - group_spacing - 115.0 * pixel_scale, screen_margin.y)
	fatigue_group.position = Vector2(brightness_group.position.x - group_spacing - 90.0 * pixel_scale, screen_margin.y)





