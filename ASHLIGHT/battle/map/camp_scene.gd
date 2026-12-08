extends Node2D
@export var lantern_fx_offset: Vector2 = Vector2(280,-195)
@export var lantern_fx_scale: float = 2.0
@export var camp_fx_offset: Vector2 = Vector2(-150,-25)
@export var camp_fx_scale: float = 4.0
@export var camp_fx_z: int = 2
@export var camp_slot_x: float = 1120.0
@export var camp_art_scale: float = 1.0
@export var night_color: Color = Color(0.133333,0.133333,0.133333,0.7)
var busy: bool = false
var buttons: Array[Button] = []
var status: Label
var team_hp: UnitHp
func _ready() -> void:
	for entry in [["Background","res://assets/battle/background/background_001.png",-20],["Midground","res://assets/battle/midground/midground_001.png",0],["Foreground","res://assets/battle/foreground/foreground_001.png",20]]:
		var layer:=Node2D.new();layer.name=entry[0];layer.z_index=int(entry[2]);add_child(layer)
		var sprite:=Sprite2D.new();sprite.texture=load(entry[1]);sprite.position=Vector2(800,450);layer.add_child(sprite)
	var night:=ColorRect.new();night.name="NightBackgroundShade";night.color=night_color;night.position=Vector2.ZERO;night.size=get_viewport_rect().size;night.mouse_filter=Control.MOUSE_FILTER_IGNORE;night.z_index=0;add_child(night)
	var team: UnitRoot = null
	for i in RunProgress.members.size():
		var unit:=UnitRoot.new();unit.unit_id=RunProgress.members[i];unit.unit_faction="player";unit.position=Vector2(310+i*170,510);unit.z_index=1
		add_child(unit)
		unit.set_reward_outline_blocked(true)
		unit._xp_component.hide()
		unit._countdown_component.hide()
		if team==null:
			team=unit
			team_hp=unit._hp_component
			team_hp.setup_stats(RunProgress.maximum_hp,MapSession.team_hp,0)
			var shared:=Node2D.new();shared.name="TeamHUD";shared.z_index=100;add_child(shared)
			shared.position=Vector2(480,unit.position.y+team_hp.position.y)
			team_hp.reparent(shared,false);team_hp.position=Vector2.ZERO;team_hp.set_width_multiplier(1.75)
			unit._buff_component.hide()
		else:
			unit.share_combat_state(team)
	if is_instance_valid(team):
		var anchor:=Marker2D.new();anchor.name="CampBottomCenterAnchor"
		# 与角色原尺寸立绘的脚底锚点齐平，不跟随呼吸效果晃动。
		var art: Sprite2D = team._art_sprite
		var foot: Vector2 = art.to_global(Vector2(0,team._breath_foot_y))
		anchor.position=Vector2(camp_slot_x,foot.y);anchor.z_index=1;add_child(anchor)
		var camp:=Sprite2D.new();camp.name="CampArtwork";camp.texture=load("res://assets/camp/camp.png");camp.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		camp.centered=false;camp.scale=Vector2.ONE*camp_art_scale
		camp.position=Vector2(-camp.texture.get_width()*camp_art_scale*0.5,-camp.texture.get_height()*camp_art_scale)
		anchor.add_child(camp)
		var fx:=preload("res://battle/vfx/campfire/CampfireSmokeEmbers.tscn").instantiate()
		fx.name="篝火特效组";fx.position=camp_fx_offset;fx.scale=Vector2.ONE*camp_fx_scale;fx.z_index=camp_fx_z
		anchor.add_child(fx)
		var glow:=preload("res://battle/vfx/lantern/CampfireLocalGlow.tscn").instantiate();glow.name="篝火局部辉光组";fx.add_child(glow)
		var lantern:=preload("res://battle/vfx/lantern/CandleGlowParticles.tscn").instantiate();lantern.name="提灯组";lantern.position=lantern_fx_offset;lantern.scale=Vector2.ONE*lantern_fx_scale;lantern.z_index=camp_fx_z;anchor.add_child(lantern)
	var hud:=preload("res://battle/map/MapHud.tscn").instantiate();hud.state=MapSession.hud;hud.z_index=100;add_child(hud)
	status=Label.new();status.z_index=100;status.position=Vector2(450,590);status.size=Vector2(700,80);status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;status.add_theme_font_size_override("font_size",24);add_child(status)
	for i in 3:
		var button:=Button.new();button.z_index=100;button.position=Vector2(280+i*360,730);button.size=Vector2(330,100);button.add_theme_font_size_override("font_size",22);add_child(button);buttons.append(button)
	buttons[0].pressed.connect(_use.bind("heal"));buttons[1].pressed.connect(_use.bind("fatigue"));buttons[2].pressed.connect(_leave)
	_refresh()
func _used() -> bool:
	return bool(MapSession.facilities.get(MapSession.current,{}).get("used",false))
func _healed_hp() -> float:
	return minf(RunProgress.maximum_hp,MapSession.team_hp+RunProgress.maximum_hp*0.5)
func _refresh() -> void:
	if is_instance_valid(team_hp):team_hp.setup_stats(RunProgress.maximum_hp,MapSession.team_hp,0)
	status.text="篝火　队伍生命：%s／%s　疲劳：%d" % [str(MapSession.team_hp),str(RunProgress.maximum_hp),MapSession.fatigue]
	buttons[0].text="恢复血量\n%s／%s → %s／%s" % [str(MapSession.team_hp),str(RunProgress.maximum_hp),str(_healed_hp()),str(RunProgress.maximum_hp)]
	buttons[1].text="清除疲劳\n%d → 0" % MapSession.fatigue
	buttons[2].text="离开"
	buttons[0].disabled=busy or _used() or MapSession.team_hp>=RunProgress.maximum_hp
	buttons[1].disabled=busy or _used() or MapSession.fatigue<=0
	buttons[2].disabled=busy
func _use(action: String) -> void:
	if busy or _used():return
	if action=="heal" and MapSession.team_hp>=RunProgress.maximum_hp:return
	if action=="fatigue" and MapSession.fatigue<=0:return
	busy=true
	if action=="heal":MapSession.team_hp=_healed_hp()
	elif action=="fatigue":MapSession.fatigue=0
	else:busy=false;return
	MapSession.facilities[MapSession.current]={"entered":true,"used":true,"settled":true,"usable":false,"choice":action}
	_refresh()
	var tween:=create_tween();status.modulate=Color(1.5,1.5,1.5);tween.tween_property(status,"modulate",Color.WHITE,0.3)
	await tween.finished
	await _return_map()
func _leave() -> void:
	if busy:return
	busy=true;_refresh()
	await _return_map()
func _return_map() -> void:
	var record: Dictionary=MapSession.facilities.get(MapSession.current,{"entered":true,"used":false,"settled":false,"usable":true})
	MapSession.finish_facility(record)
	var wipe:=await SceneWipe.cover(get_tree())
	if wipe==null:busy=false;_refresh();return
	wipe.return_to_map()



