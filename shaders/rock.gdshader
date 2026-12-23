shader_type spatial;
// Rock without seams: textures are projected from three sides (triplanar).
// Which material shows where follows the same rules as Ground.material_at().

uniform sampler2D rock : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform sampler3D iron_veins : repeat_enable, filter_linear;
uniform sampler3D coal_veins : repeat_enable, filter_linear;
uniform float iron_threshold;
uniform float coal_threshold;
uniform float vein_size = 64.0;
uniform float dirt_height;
uniform vec3 stone_color : source_color;
uniform vec3 dirt_color : source_color;
uniform vec3 iron_color : source_color;
uniform vec3 coal_color : source_color;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float triplanar(sampler2D image, vec3 point, vec3 weight) {
	return texture(image, point.zy).r * weight.x
			+ texture(image, point.xz).r * weight.y
			+ texture(image, point.xy).r * weight.z;
}

void fragment() {
	vec3 normal = normalize(world_normal);
	vec3 weight = pow(abs(normal), vec3(6.0));
	weight /= weight.x + weight.y + weight.z;

	float large = triplanar(rock, world_position * 0.07, weight);
	float small = triplanar(rock, world_position * 0.31, weight);
	float shade = mix(0.35, 1.25, clamp(large * 0.45 + small * 0.7, 0.0, 1.0));

	float grain = (small - 0.5) * 0.04;
	float iron = smoothstep(-0.012, 0.012, texture(iron_veins, world_position / vein_size).r - iron_threshold + grain);
	float coal = smoothstep(-0.012, 0.012, texture(coal_veins, world_position / vein_size).r - coal_threshold + grain);
	float dirt = smoothstep(-0.4, 0.4, world_position.y - dirt_height + (large - 0.5));
	coal *= 1.0 - iron;
	iron *= 1.0 - dirt;
	coal *= 1.0 - dirt;

	vec3 color = mix(stone_color, dirt_color, dirt);
	color = mix(color, coal_color, coal);
	color = mix(color, iron_color, iron);
	ALBEDO = color * shade;
	ROUGHNESS = mix(0.95, 0.45, max(iron, coal));
	METALLIC = iron * 0.3;

	vec3 bump_x = texture(rock_normal, world_position.zy * 0.31).xyz * 2.0 - 1.0;
	vec3 bump_y = texture(rock_normal, world_position.xz * 0.31).xyz * 2.0 - 1.0;
	vec3 bump_z = texture(rock_normal, world_position.xy * 0.31).xyz * 2.0 - 1.0;
	vec3 bump = vec3(0.0, bump_x.y, bump_x.x) * weight.x
			+ vec3(bump_y.x, 0.0, bump_y.y) * weight.y
			+ vec3(bump_z.x, bump_z.y, 0.0) * weight.z;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normal + bump * 0.9), 0.0)).xyz);
}
