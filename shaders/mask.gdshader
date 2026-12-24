shader_type canvas_item;
// The view through a gas mask: a dark rubber rim, and glass that fogs up
// when the cartridge is nearly used up.

uniform float mist = 0.0;

void fragment() {
	vec2 point = (UV - vec2(0.5, 0.47)) * vec2(1.0, 0.92);
	float rim = pow(pow(abs(point.x) * 2.0, 4.0) + pow(abs(point.y) * 2.0, 4.0), 0.25);
	// The nose piece at the bottom.
	rim += smoothstep(0.16, 0.0, abs(point.x)) * smoothstep(0.3, 0.5, point.y) * 0.25;
	float rubber = smoothstep(0.94, 1.0, rim);
	float haze = smoothstep(0.35, 1.0, rim) * mist * 0.75;
	COLOR = mix(vec4(0.75, 0.80, 0.72, haze), vec4(0.025, 0.028, 0.03, 1.0), rubber);
	COLOR.a = max(COLOR.a, smoothstep(0.7, 0.96, rim) * 0.35);
}
