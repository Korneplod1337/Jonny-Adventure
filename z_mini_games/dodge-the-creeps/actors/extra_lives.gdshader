shader_type canvas_item;

uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 sprite = COLOR;
	float hue = UV.y * 0.35 + TIME * 0.12;
	vec3 rainbow = clamp(abs(fract(hue + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	float brightness = max(sprite.r, max(sprite.g, sprite.b));
	COLOR = vec4(mix(sprite.rgb, rainbow * (0.4 + 0.6 * brightness), strength), sprite.a);
}
