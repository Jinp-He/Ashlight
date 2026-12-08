shader_type canvas_item;
uniform float progress = 0.0;
uniform int direction = 0;
uniform float feather = 0.12;
void fragment(){
	float coordinate = direction == 0 ? UV.x : direction == 1 ? 1.0-UV.x : direction == 2 ? UV.y : 1.0-UV.y;
	float edge = mix(-feather,1.0+feather,progress);
	float alpha = 1.0-smoothstep(edge-feather,edge,coordinate);
	COLOR = vec4(0.0,0.0,0.0,alpha);
}
