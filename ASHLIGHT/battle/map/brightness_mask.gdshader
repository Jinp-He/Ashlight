shader_type canvas_item;
// 使用常态黑条素材的透明轮廓，在同一局部坐标中裁切亮度格。
uniform sampler2D bar_mask : filter_nearest, repeat_disable;
uniform vec2 mask_size = vec2(74.0, 15.0);
uniform vec2 cell_origin;
void fragment() {
	vec4 color = texture(TEXTURE, UV) * COLOR;
	vec2 mask_uv = (cell_origin + UV * vec2(15.0)) / mask_size;
	float inside = step(0.0, mask_uv.x) * step(mask_uv.x, 1.0) * step(0.0, mask_uv.y) * step(mask_uv.y, 1.0);
	color.a *= texture(bar_mask, mask_uv).a * inside;
	COLOR = color;
}

