shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One soft puff of the poison cloud. It always faces the camera.

uniform float strength = 1.0;
uniform vec3 color : source_color = vec3(0.44, 0.50, 0.26);

varying vec2 seed;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1, 0)), t.x),
			mix(hash(cell + vec2(0, 1)), hash(cell + vec2(1, 1)), t.x), t.y);
}

void vertex() {
	seed = INSTANCE_CUSTOM.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 point = UV * 4.0 + seed * 40.0 + vec2(TIME * 0.12, TIME * 0.05);
	float swirl = noise(point) * 0.6 + noise(point * 2.3) * 0.4;
	float round_edge = smoothstep(0.5, 0.1, length(UV - 0.5) + (swirl - 0.5) * 0.25);
	// Puffs right in front of the camera would look like a flat picture.
	float near = smoothstep(3.0, 14.0, -VERTEX.z);
	ALBEDO = color * (0.75 + swirl * 0.5);
	ALPHA = round_edge * (0.25 + swirl * 0.35) * near * strength;
}
