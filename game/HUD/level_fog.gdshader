shader_type canvas_item;
render_mode unshaded;

uniform vec2 player_center;
uniform bool in_boss_room = false;
uniform float clear_radius = 165.0;
uniform float edge_width = 154.0;
uniform vec4 fog_color : source_color = vec4(0.10, 0.11, 0.13, 0.97);

void fragment() {
	float distance_to_player = distance(FRAGCOORD.xy, player_center);
	float clear_limit = clear_radius * (in_boss_room ? 1.15 : 1.0);
	float dim_limit = (clear_radius + edge_width) * (in_boss_room ? 1.25 : 1.0);
	float fog_amount = smoothstep(clear_limit, dim_limit, distance_to_player);
	COLOR = vec4(fog_color.rgb, fog_color.a * fog_amount);
}
