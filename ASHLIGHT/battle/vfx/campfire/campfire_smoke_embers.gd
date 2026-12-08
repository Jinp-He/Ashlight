@tool
extends Node2D
## 默认复现源粒子与3秒循环；只裁掉不需要的节点与动画轨道。
@export var smoke_enabled: bool = true
@export var sparks_enabled: bool = true
@export var embers_enabled: bool = true
@export var source_palette: PackedColorArray
@export var smoke_screen_offset := Vector2(0,30)
@export var spark_particle_scale: float = 0.5
@export_range(0.05,1.0) var spark_force: float = 0.35
@export_range(0.05,2.0) var ember_density: float = 0.5
@export_range(0.1,2.0) var ember_particle_scale: float = 0.5
var _particles: Array[GPUParticles2D] = []
var _playing: bool = true
var _animation: AnimationPlayer
var _source_animation: Animation
func _ready() -> void:
	var image:=Image.create(maxi(1,source_palette.size()),1,false,Image.FORMAT_RGBA8)
	for i in source_palette.size():image.set_pixel(i,0,source_palette[i])
	var palette:=ImageTexture.create_from_image(image)
	for child in get_children():
		if not child is GPUParticles2D:continue
		var particle: GPUParticles2D=child
		particle.process_material=particle.process_material.duplicate(true)
		if particle.material!=null:
			particle.material=particle.material.duplicate(true)
			if particle.material is ShaderMaterial:
				particle.material.set_shader_parameter("palette",palette)
				particle.material.set_shader_parameter("palette_size",source_palette.size())
				particle.material.set_shader_parameter("alpha_scale",1.0)
		particle.local_coords=true
		var process:=particle.process_material as ParticleProcessMaterial
		if str(particle.name).begins_with("Pop"):
			process.initial_velocity_min*=spark_force
			process.initial_velocity_max*=spark_force
		elif particle.name in ["Embers","BigEmbers"]:
			particle.amount=maxi(1,roundi(particle.amount*ember_density))
			process.scale_min*=ember_particle_scale
			process.scale_max*=ember_particle_scale
		if str(particle.name).begins_with("Pop"):
			(particle.process_material as ParticleProcessMaterial).scale_min=spark_particle_scale
			(particle.process_material as ParticleProcessMaterial).scale_max=spark_particle_scale
		_particles.append(particle)
	_animation=$AnimationPlayer
	_source_animation=_animation.get_animation("fx").duplicate(true)
	var animation:=_source_animation.duplicate(true) as Animation
	var offset:Vector2=to_local(global_position+smoke_screen_offset)-to_local(global_position)
	for track in animation.get_track_count():
		if str(animation.track_get_path(track))=="Smoke:position":
			for key in animation.track_get_key_count(track):
				animation.track_set_key_value(track,key,animation.track_get_key_value(track,key)+offset)
	var library:=AnimationLibrary.new();library.add_animation("fx",animation)
	_animation.remove_animation_library("");_animation.add_animation_library("",library)
	visibility_changed.connect(_visibility_changed)
	apply_settings()
func apply_settings() -> void:
	if not is_instance_valid(_animation):return
	var on:bool=_playing and is_visible_in_tree()
	for particle in _particles:
		particle.self_modulate=Color.WHITE
		particle.restart()
		particle.emitting=on and _enabled(particle) and not str(particle.name).begins_with("Pop")
	if on:_animation.play("fx");_animation.seek(0.0,true)
	else:_animation.stop()
func _enabled(particle:GPUParticles2D)->bool:
	return smoke_enabled if particle.name=="Smoke" else sparks_enabled if str(particle.name).begins_with("Pop") else embers_enabled
func _process(_delta:float)->void:
	for particle in _particles:
		if not _playing or not is_visible_in_tree() or not _enabled(particle):particle.emitting=false
func set_playing(value:bool)->void:
	_playing=value;apply_settings()
func _visibility_changed()->void:
	if is_node_ready():apply_settings()
func _exit_tree()->void:
	for particle in _particles:
		if is_instance_valid(particle):particle.emitting=false
	if is_instance_valid(_animation):_animation.stop()
