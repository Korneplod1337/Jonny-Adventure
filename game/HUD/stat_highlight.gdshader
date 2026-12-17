shader_type canvas_item;

uniform float highlight_amount = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0), highlight_amount);
}
