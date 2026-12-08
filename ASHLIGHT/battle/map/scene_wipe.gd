class_name SceneWipe
extends CanvasLayer
@export var cover_duration: float = 0.3
@export var minimum_black: float = 0.15
@export var reveal_duration: float = 0.3
@export var feather: float = 0.12
static var running: bool = false
var phase: String = "cover"
var direction: int = 0
var screen: ColorRect
var material: ShaderMaterial
var black_started: int = 0

static func cover(tree: SceneTree) -> SceneWipe:
	if running: return null
	running = true
	var wipe := SceneWipe.new()
	tree.root.add_child(wipe)
	await wipe._cover()
	return wipe

func _ready() -> void:
	layer = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	direction = randi_range(0,3)
	screen = ColorRect.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	material = ShaderMaterial.new()
	material.shader = preload("res://battle/map/scene_wipe.gdshader")
	material.set_shader_parameter("direction",direction)
	material.set_shader_parameter("feather",feather)
	screen.material = material
	add_child(screen)

func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

func _cover() -> void:
	var tween := create_tween()
	tween.tween_method(_set_progress,0.0,1.0,cover_duration)
	await tween.finished
	_set_progress(1.0)
	# 保证全黑至少提交一帧之后，调用方才有权实例化/切换。
	await get_tree().process_frame
	phase = "black"
	black_started = Time.get_ticks_msec()

func _set_progress(value: float) -> void:
	material.set_shader_parameter("progress",value)

func reveal_after_change() -> void:
	await get_tree().scene_changed
	await get_tree().process_frame
	await get_tree().process_frame
	if MapSession.needs_commit: await save_checkpoint()
	await reveal()

func reveal() -> void:
	var wait: float = maxf(0.0,minimum_black-float(Time.get_ticks_msec()-black_started)/1000.0)
	if wait>0.0: await get_tree().create_timer(wait).timeout
	phase = "reveal"
	# 反转采样方向后降低覆盖量，使揭幕边缘继续沿原方向运动。
	material.set_shader_parameter("direction",direction ^ 1)
	var tween := create_tween()
	tween.tween_method(_set_progress,1.0,0.0,reveal_duration)
	await tween.finished
	running = false
	queue_free()

func save_checkpoint() -> void:
	assert(phase=="black")
	while not RunSave.write_current():
		set_process_input(false)
		var box := VBoxContainer.new()
		box.position=Vector2(440,340);box.size=Vector2(720,200)
		add_child(box)
		var message:=Label.new();message.text="保存失败："+RunSave.last_error+"\n上次有效进度仍保留，请重试。";message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(message)
		var retry:=Button.new();retry.text="重试保存";box.add_child(retry)
		await retry.pressed
		box.queue_free()
		set_process_input(true)

func return_to_map() -> void:
	assert(phase=="black")
	while true:
		var error: int = get_tree().change_scene_to_file("res://battle/map/MapPreview.tscn")
		if error == OK:
			reveal_after_change()
			return
		set_process_input(false)
		var box:=VBoxContainer.new();box.position=Vector2(440,340);box.size=Vector2(720,200);add_child(box)
		var message:=Label.new();message.text="地图切换失败，尚未保存本次进度。请重试。";box.add_child(message)
		var retry:=Button.new();retry.text="重试返回地图";box.add_child(retry)
		await retry.pressed
		box.queue_free();set_process_input(true)
