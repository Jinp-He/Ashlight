@tool
extends Node2D
## 保留源动画和材质，参数默认不改变原效果。
@export var glow_enabled:bool=true
@export var halo_enabled:bool=true
@export var sparks_enabled:bool=true
@export var smoke_enabled:bool=true
@export var source_palette:PackedColorArray
@export var brightness:float=1.0
@export var light_color:Color=Color.WHITE
@export var halo_range:float=1.0
@export var flicker_amplitude:float=1.0
@export var playback_speed:float=1.0
@export var particle_count:float=1.0
@export var rise_speed:float=1.0
@export var spread_range:float=1.0
var playing:bool=true
var _items:Array[CanvasItem]=[]
var _particles:Array[GPUParticles2D]=[]
var _source_animation:Animation
func _ready()->void:
	var image:=Image.create(maxi(1,source_palette.size()),1,false,Image.FORMAT_RGBA8)
	for i in source_palette.size():image.set_pixel(i,0,source_palette[i])
	var palette:=ImageTexture.create_from_image(image)
	for item in $Content.get_children():
		if not item is CanvasItem:continue
		_items.append(item)
		if item.material!=null:
			item.material=item.material.duplicate(true)
			if item.material is ShaderMaterial:
				for uniform in item.material.shader.get_shader_uniform_list():
					if uniform.name=="strength":item.material.set_shader_parameter("strength",brightness)
					if uniform.name=="alpha_scale":item.material.set_shader_parameter("alpha_scale",1.0)
					if uniform.name=="palette":item.material.set_shader_parameter("palette",palette)
					if uniform.name=="palette_size":item.material.set_shader_parameter("palette_size",source_palette.size())
		if item is GPUParticles2D:
			item.process_material=item.process_material.duplicate(true)
			item.amount=maxi(1,roundi(item.amount*particle_count));item.speed_scale=rise_speed;item.local_coords=true
			(item.process_material as ParticleProcessMaterial).emission_box_extents*=spread_range
			_particles.append(item)
		if item.name in ["Halo","HaloRing"]:item.scale*=halo_range;item.position-=item.size*(halo_range-1.0)*0.5
	_source_animation=$AnimationPlayer.get_animation("fx").duplicate(true)
	var animation:=_source_animation.duplicate(true) as Animation
	# 只缩放源alpha轨道相对均值的振幅，默认1逐键保持原值。
	for track in animation.get_track_count():
		if not str(animation.track_get_path(track)).ends_with("/alpha") and not str(animation.track_get_path(track)).ends_with(":alpha"):continue
		var count:int=animation.track_get_key_count(track)
		var mean:float=0.0
		for key in count:mean+=float(animation.track_get_key_value(track,key))/maxi(1,count)
		for key in count:animation.track_set_key_value(track,key,maxf(0.0,mean+(float(animation.track_get_key_value(track,key))-mean)*flicker_amplitude))
	var library:=AnimationLibrary.new();library.add_animation("fx",animation);$AnimationPlayer.remove_animation_library("");$AnimationPlayer.add_animation_library("",library)
	visibility_changed.connect(_visibility_changed)
	set_playing(true)
func _enabled(item:CanvasItem)->bool:
	if item.name=="Smoke":return smoke_enabled
	if item.name=="Motes":return sparks_enabled
	if item.name in ["Halo","HaloRing"]:return halo_enabled
	return glow_enabled
func _process(_delta:float)->void:
	for item in _items:
		item.visible=playing and is_visible_in_tree() and _enabled(item)
		item.self_modulate=light_color
		if item is GPUParticles2D and not item.visible:item.emitting=false
func set_playing(value:bool)->void:
	playing=value
	var on:bool=value and is_visible_in_tree()
	for particle in _particles:
		if on:particle.restart()
		particle.emitting=on and _enabled(particle)
	if on:$AnimationPlayer.speed_scale=playback_speed;$AnimationPlayer.play("fx");$AnimationPlayer.seek(0,true)
	else:$AnimationPlayer.stop()
func _visibility_changed()->void:
	if is_node_ready():set_playing(playing)
func _exit_tree()->void:
	for particle in _particles:
		if is_instance_valid(particle):particle.emitting=false
