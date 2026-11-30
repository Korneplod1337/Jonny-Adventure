shader_type canvas_item;
render_mode unshaded;

uniform vec2 player_center;
uniform float clear_radius = 150.0;
uniform float edge_width = 140.0;
uniform vec4 fog_color : source_color = vec4(0.10, 0.11, 0.13, 0.97);

void fragment() {
	float distance_to_player = distance(FRAGCOORD.xy, player_center);
	float fog_amount = smoothstep(clear_radius, clear_radius + edge_width, distance_to_player);
	COLOR = vec4(fog_color.rgb, fog_color.a * fog_amount);
}
