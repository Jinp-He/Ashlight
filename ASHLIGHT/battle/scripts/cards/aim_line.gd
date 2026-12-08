class_name AimLine
extends Node2D
@export var line_color := Color(0.6,0.6,0.6)
@export var line_width: float = 6.0
@export var outline_width: float = 10.0
@export var outline_color := Color(0.08,0.08,0.08)
@export var gap_len: float = 30.0
@export var curve_factor: float = 0.3
@export var arrow_size: float = 24.0
@export var arrow_spread: float = 0.5
@export var samples: int = 64
var _points: PackedVector2Array = []
func _draw() -> void:
	if _points.size()<2: return
	var distance: float = 0.0
	var next_dot: float = 0.0
	for i in range(_points.size()-1):
		var a: Vector2 = _points[i]
		var b: Vector2 = _points[i+1]
		var length: float = a.distance_to(b)
		while next_dot <= distance+length and length>0.001:
			var point: Vector2 = a.lerp(b,(next_dot-distance)/length)
			if point.distance_to(_points[-1])>arrow_size:
				draw_circle(point,line_width*0.5+outline_width,outline_color)
				draw_circle(point,line_width*0.5,line_color)
			next_dot+=gap_len
		distance+=length
	var tip: Vector2 = _points[-1]
	var back: float = (_points[-2]-tip).angle()
	var left: Vector2 = tip+Vector2.from_angle(back+arrow_spread)*arrow_size
	var right: Vector2 = tip+Vector2.from_angle(back-arrow_spread)*arrow_size
	var arrow := PackedVector2Array([left,tip,right])
	draw_polyline(arrow,outline_color,line_width+outline_width*2,true)
	for point in arrow:draw_circle(point,(line_width+outline_width*2)*0.5,outline_color)
	draw_polyline(arrow,line_color,line_width,true)
	for point in arrow:draw_circle(point,line_width*0.5,line_color)
func set_endpoints(p0: Vector2,p2: Vector2) -> void:
	var side: float = 1.0 if to_global(p2).x<get_viewport_rect().size.x*0.5 else -1.0
	var control: Vector2 = (p0+p2)*0.5+Vector2(side*maxf(80,p0.distance_to(p2)*curve_factor),-50)
	_points.resize(samples+1)
	for i in samples+1:
		var t: float = float(i)/float(samples)
		_points[i]=(1-t)*(1-t)*p0+2*(1-t)*t*control+t*t*p2
	queue_redraw()
func hide_line() -> void:
	if _points.is_empty():return
	_points.clear()
	queue_redraw()
