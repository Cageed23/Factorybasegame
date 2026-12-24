shader_type spatial;
// The rubber of a conveyor belt with arrows that run along at its speed.

uniform float speed = 1.0;

void fragment() {
	float way = fract((UV.y - TIME * speed + abs(UV.x - 0.5) * 0.5) * 2.0);
	float arrow = smoothstep(0.0, 0.05, way) * smoothstep(0.22, 0.17, way)
			* smoothstep(0.32, 0.28, abs(UV.x - 0.5));
	ALBEDO = mix(vec3(0.05, 0.05, 0.055), vec3(0.75, 0.42, 0.08), arrow);
	ROUGHNESS = 0.8;
}
